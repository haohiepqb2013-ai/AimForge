extends RefCounted
# Bài di chuyển và bắn, lộ trình cá nhân, kèo bot. Ghi đè cài đặt chỉ trong bộ nhớ qua `over`.
const MOVES={"stop":"Dừng rồi bắn","slide":"Trượt rồi bắn","peek":"Peek góc Shotgun"}
const HOW={"stop":"Đi hoặc chạy, dừng hẳn rồi bắn trong 0,35 giây.","slide":"Giữ Shift chạy, bấm C để trượt, bắn khi đang trượt.","peek":"Nấp sau cột, ló sang bên và bắn trong 0,8 giây từ lúc thấy bia."}
const CATS={"lab":"Bài aim (điểm)","move":"Di chuyển (% đúng)","duel":"Duel (% trúng)"}
const PRESETS=[
	{"name":"3 bot Shotgun áp sát","bots":3,"level":3,"gun":5},
	{"name":"2 bot S7 giữ góc xa","bots":2,"level":2,"gun":4},
	{"name":"1 đấu 1 với Ác mộng","bots":1,"level":4,"gun":-1}]

var g
var over={}
var academy
var drill=""
var pending=""
var bot_gun=-1
var prev_weapon=-1
var pillar
var clock=0.
var last_fast=-10.
var seen_at=-1.
var armed=false
var note=""
var note_left=0.
var spent=0.
var lab_scores=[]
var lab_key=""
var lab_secs=0

func _init(game):
	g=game
	academy=preload("res://peek_academy.gd").new(game)

# Gọi mỗi khi rời trận (main.shell).
func end_run():
	weekly_active=false
	drill=""
	pending=""
	bot_gun=-1
	over={}
	pillar=null
	if prev_weapon>=0 and g.gear:
		var w=prev_weapon
		prev_weapon=-1
		g.gear.equip(w)

# ---------- Bài di chuyển ----------
func start_drill(key,seconds=60):
	if key not in MOVES or not g.gear or g.online():return
	end_run()
	g.room.share_exercise("move",key,int(seconds))
	drill=key
	move_points=[]
	clock=0.
	last_fast=-10.
	seen_at=-1.
	armed=false
	note=HOW[key]
	note_left=4.
	over={"Zone":0,"Seconds":seconds,"Target":1,"Size":1.,"Speed":1.,"Adaptive":false,"Recoil":false,"WASD":true}
	var before=int(g.opt("Weapon"))
	g.start(0)
	g.cue.position=Vector2(110,140)
	g.cue.size=Vector2(1060,52)
	g.cue.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	g.cue.add_theme_font_size_override("font_size",22)
	if key=="peek":
		prev_weapon=before
		g.gear.equip(5)
		pillar=AABB(Vector3(-1.6,0,-.2),Vector3(3.2,3.2,.2))
		g.mesh(g.arena,pillar.get_center(),pillar.size,Color("3a4d60"))
		place()

func place():
	if drill=="academy":return
	g.bot.visible=true
	g.age=0.
	g.visible_age=0.
	var x=randf_range(-4.5,4.5)
	var z=randf_range(-14.,-7.)
	if drill=="peek":
		x=randf_range(-.6,.6)
		z=randf_range(-8.,-6.)
	g.bot.position=Vector3(x,1.6,z)
	g.bot.rotation.y=atan2(g.cam.position.x-x,g.cam.position.z-z)
	seen_at=-1.
	armed=false

func blocked(p):
	if drill=="academy":return academy.blocked(g.cam.position,p)
	return pillar!=null and pillar.intersects_segment(g.cam.position,p)!=null

func shot(hit):
	if drill=="academy":
		academy.shot(hit)
		return
	var ok=false
	var why="Trượt"
	if hit:
		if drill=="stop":
			var flat=Vector2(g.velocity.x,g.velocity.z).length()
			ok=flat<.5 and g.jump_y<=0. and clock-last_fast<=.35
			why="Chưa dừng" if flat>=.5 else "Đứng quá lâu, di chuyển lại"
		elif drill=="slide":
			ok=g.travel.remaining>0.
			why="Phải bắn khi đang trượt"
		else:
			ok=seen_at>=0. and clock-seen_at<=.8
			why="Chậm, về sau cột rồi ló lại"
	move_points.append(100. if ok else 0.)
	if ok:
		g.hits+=1
		g.reaction+=g.age
		g.hit_mark=.105
		g.reticle.queue_redraw()
		g.radio.play("hit")
		note="Đúng nhịp"
		place()
	else:
		note="Trúng nhưng sai: "+why if hit else why
		if hit:g.radio.play("plate",.3)
	note_left=1.2

func hud_text():
	if drill=="academy":return academy.title()
	return "%s      %02d s      %d đúng / %d phát"%[MOVES[drill],ceil(g.clock),g.hits,g.shots]

func tick(dt):
	if drill=="academy":
		academy.step(dt)
		return
	if drill=="":return
	clock+=dt
	if Vector2(g.velocity.x,g.velocity.z).length()>1.5:last_fast=clock
	if drill=="peek":
		if blocked(g.bot.position):
			armed=true
			seen_at=-1.
		elif armed and seen_at<0.:
			seen_at=clock
			armed=false
	note_left=maxf(0.,note_left-dt)
	if note_left>0.:g.cue.text=note

func drill_done():
	if drill=="academy":
		academy.timeout()
		return
	var key=drill
	var good=g.hits
	var total=g.shots
	var from_plan=pending=="move"
	var score=100.*good/total if total>=5 else -1.
	if score>=0.:log_score("move",key,score,move_points)
	if from_plan:advance()
	g.shell(6,"")
	g.label(MOVES[key],53,100,29)
	g.label("%d phát đúng nhịp trên %d phát"%[good,total],53,160,22,g.accent)
	if score<0.:g.label("Cần ít nhất 5 phát để ghi vào tiến bộ.",53,200,16,g.DIM)
	g.btn("Tập lại",53,260,220,start_drill.bind(key))
	g.btn("Huấn luyện viên",287,260,240,screen,true)

# ---------- Kèo bot ----------
func run_duel(preset,seconds=0):
	end_run()
	if not g.maps or not g.gear or g.online():return false
	if g.maps.current and g.maps.current.opposing_gates().is_empty():
		g.show_hint("Map này chưa có cửa đối diện cho Duel.")
		return false
	if not preset.is_empty():
		over={"Bots":preset.bots,"Bot level":preset.level,"Waves":false}
		bot_gun=preset.gun
	if seconds>0:over["Seconds"]=seconds
	g.room.share_exercise("duel",Vector3i(g.opt("Bots"),g.opt("Bot level"),bot_gun),int(seconds))
	g.start(4)
	return true

func save_preset():
	g.cfg.set_value("coach","custom",{"name":"Kèo của tôi","bots":int(g.opt("Bots")),"level":int(g.opt("Bot level")),"gun":int(g.opt("Weapon"))})
	g.save()
	screen()

# ---------- Lộ trình ----------
func today():
	return Time.get_date_string_from_system()

func day_number(date):
	return int(Time.get_unix_time_from_datetime_string(date)/86400.)

const Planner=preload("res://coach_model.gd")
var rest_until=0
var lab_adjust=0
var move_points=[]
var weekly_active=false

func skills():
	return Planner.profile(g.cfg,g.opt("Game"),today())

func build_plan(minutes=10):
	return Planner.build(g.cfg,g.opt("Game"),today(),minutes)

func plan():
	var p=g.cfg.get_value("coach","plan",{})
	var previous=p
	var game=g.opt("Game")
	if p.get("game",game)!=game:
		g.cfg.set_value("coach","set_"+str(p.game),p)
		p=g.cfg.get_value("coach","set_"+str(game),{})
	if p.is_empty() or (p.date!=today() and (p.get("minutes",10)!=8 or p.index>=p.steps.size())):
		p=build_plan(g.cfg.get_value("coach","minutes",10))
	if previous!=p:
		g.cfg.set_value("coach","plan",p)
		g.save()
	return p

func rebuild(minutes=10):
	if minutes not in [8,10,20,30]:return
	if minutes!=8:g.cfg.set_value("coach","minutes",minutes)
	g.cfg.set_value("coach","plan",build_plan(minutes))
	rest_until=0
	g.save()
	screen()

func step_name(s):
	if s.type=="school":return academy.TITLES[s.key]
	if s.type=="lab":return g.lab.LABELS[s.key]
	if s.type=="move":return MOVES[s.key]
	return "Đấu bot"

func run_step():
	var p=plan()
	if p.index>=p.steps.size():
		screen()
		return
	if g.room.grouped() or g.online():
		g.show_hint("Hãy rời nhóm để chạy lộ trình cá nhân.")
		return
	var s=p.steps[p.index]
	if s.type=="lab":
		run_lab(s.key,s.secs,s.get("difficulty",0))
	elif s.type=="school":
		academy.timed(s.key,s.secs,s.difficulty)
	elif s.type=="move":
		start_drill(s.key,s.secs)
		pending="move"
		over["Size"]=[1.18,1.,.82][1+s.get("difficulty",0)]
		g.bot.scale=Vector3.ONE*over.Size
	elif run_duel({},s.secs):
		pending="duel"

func advance():
	var p=plan()
	p.index=mini(p.index+1,p.steps.size())
	rest_until=Time.get_ticks_msec()+15000
	g.cfg.set_value("coach","plan",p)
	g.save()
	pending=""

func practice_lab(key):
	if key=="stop":start_drill(key)
	elif key in ["peek","hold"]:academy.menu(2 if key=="peek" else 4)
	else:run_lab(key,0)

func weekly_run():
	if g.maps.current or g.room.grouped() or g.online():
		g.show_hint("Chọn bản đồ có sẵn và rời nhóm để đo riêng.")
		return
	end_run()
	over={"Scene":0,"Zone":0,"Bots":1,"Bot level":2,"Weapon":2,"Waves":false,"Damage":true,"Seconds":120,"Adaptive":false,"Bot ms":350}
	bot_gun=2
	weekly_active=true
	g.start(4)

func record_week(d):
	if not weekly_active:return
	weekly_active=false
	if d.shots<5:return
	var rows=g.cfg.get_value("coach","transfer",[])
	var game=g.opt("Game")
	var week=week_of(today())
	for row in rows:
		if row.game==game and row.week==week:return
	var m=skills()
	var snapshot={}
	for k in m:
		if m[k].n:snapshot[k]=m[k].score
	rows.push_front({"date":today(),"week":week,"game":game,"scores":snapshot,"accuracy":100.*d.hits/d.shots,"kills":d.kill.size(),"deaths":d.deaths.size(),"shots":d.shots})
	g.cfg.set_value("coach","transfer",rows.slice(0,104))
	g.save()

func outline():
	var p=plan()
	g.shell(6,"")
	g.label("LỊCH TẬP   /   %d PHÚT"%p.get("minutes",10),53,105,23,g.accent)
	for i in p.steps.size():
		var s=p.steps[i]
		var y=160+i*54
		g.label("%d    %s"%[i+1,step_name(s)],53,y,17,g.accent if p.index==i else g.INK)
		g.label("%d giây"%s.secs,326,y,16)
		g.label(s.get("reason","Tiếp tục bài đã lưu."),440,y,16,g.DIM)
	g.btn("Trở về",53,618,215,screen)

func detail():
	g.shell(6,"")
	g.label("HỒ SƠ KỸ NĂNG    /    "+g.GAMES[g.opt("Game")],50,97,24,g.accent)
	var m=skills()
	for column in [[50,"Kỹ năng"],[240,"Điểm"],[333,"Mẫu"],[425,"Bất định*"],[548,"Gần nhất"],[719,"Độ khó"]]:
		g.label(column[1],column[0],152,16,g.accent)
	var i=0
	for k in m:
		var v=m[k]
		var y=192+i*41
		g.label(Planner.NAMES[k],50,y,18)
		g.label("%.1f"%v.score if v.n else "—",240,y,17)
		g.label(str(v.n),333,y,17)
		g.label("%.1f"%v.uncertainty if v.n else "—",425,y,17)
		g.label(v.date if v.n else "Chưa đo",548,y,17)
		g.label(["Giảm","Giữ","Tăng"][1+v.difficulty],719,y,17)
		i+=1
	g.label("* Chỉ số theo số mẫu, không phải khoảng tin cậy. Tối đa 30 mẫu gần nhất.",50,535,16,g.DIM)
	g.label("ĐỐI CHỨNG TUẦN",846,153,19,g.accent)
	g.label("120 giây · Băng nguyên · ARC · 1 bot cấp 3",846,194,15)
	g.label("Ghi lượt đầu từ 5 phát mỗi tuần.",846,222,15)
	var rows=g.cfg.get_value("coach","transfer",[]).filter(func(x):return x.game==g.opt("Game"))
	for j in mini(2,rows.size()):
		var a=rows[j]
		g.label("%s    %.1f%% trúng   %d hạ / %d chết"%[a.date,a.accuracy,a.kills,a.deaths],846,267+j*34,16)
	if rows.size()>=2:
		var change=0.
		var n=0
		for k in rows[0].scores:
			if rows[1].scores.has(k):
				n+=1
				change+=rows[0].scores[k]-rows[1].scores[k]
		g.label("Độ chính xác    %+.1f điểm %%"%(rows[0].accuracy-rows[1].accuracy),846,359,17)
		if n:g.label("Tập    %+.1f điểm trên %d kỹ năng chung"%[change/n,n],846,394,16)
	else:g.label("Chưa đủ hai tuần để so sánh.",846,364,16)
	g.btn("Đấu đối chứng",846,462,340,weekly_run,true)
	g.btn("Huấn luyện viên",50,614,305,screen)

func run_lab(key,seconds,adjust=0):
	lab_adjust=adjust
	g.room.share_exercise("aim",key,int(seconds))
	end_run()
	lab_key=key
	lab_secs=seconds
	lab_scores=[]
	spent=0.
	g.lab.run_drill(key,1,lab_block)


func lab_block(samples,valid):
	if valid:
		for s in samples:lab_scores.append(s.score)
	g.playing=false
	if spent<lab_secs:
		g.lab.run_drill.call_deferred(lab_key,1,lab_block)
	else:
		lab_done.call_deferred()

func lab_done():
	var score=-1.
	if not lab_scores.is_empty():
		var sum=0.
		for v in lab_scores:sum+=v
		score=sum/lab_scores.size()
		log_score("lab",lab_key,score,lab_scores)
	if lab_secs>0:advance()
	screen()

# ---------- Lịch sử và biểu đồ ----------
func log_score(cat,key,score,points=[]):
	var rows=g.cfg.get_value("coach","log",[])
	Planner.record(g.cfg,g.opt("Game"),today(),Planner.LAB.get(key,key),points if points.size() else [score])
	var row={"date":today(),"cat":cat,"key":key,"score":score,"game":g.opt("Game")}
	if points.size():row.points=points.slice(maxi(0,points.size()-30))
	rows.append(row)
	if rows.size()>600:rows=rows.slice(rows.size()-600)
	g.cfg.set_value("coach","log",rows)
	g.save()

# Tuần bắt đầu từ thứ Hai. Ngày 0 của Unix là thứ Năm.
func week_of(date):
	return int(floor((day_number(date)+3)/7.))

func weekly():
	var now=week_of(today())
	var out={}
	for row in g.cfg.get_value("coach","log",[]):
		var back=now-week_of(row.date)
		if back<0 or back>7:continue
		var key=[row.cat,back]
		if not out.has(key):out[key]=[0.,0]
		var cell=out[key]
		cell[0]+=row.score
		cell[1]+=1
	return out

var focus_skill="peek"
const Dashboard=preload("res://coach_dashboard.gd")

func pick_skill(key):
	focus_skill=key
	screen()

func screen():
	if academy.budget>0:
		academy.gun=academy.old_gun
		academy.budget=0.
		academy.adjust=0
	g.room.share_exercise("coach")
	g.shell(6,"")
	Dashboard.new().show(self)
