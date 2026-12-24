extends RefCounted
# Bài di chuyển và bắn, lộ trình 10 phút, kèo bot. Ghi đè cài đặt chỉ trong bộ nhớ qua `over`.
const MOVES={"stop":"Dừng rồi bắn","slide":"Trượt rồi bắn","peek":"Peek góc Shotgun"}
const HOW={"stop":"Đi hoặc chạy, dừng hẳn rồi bắn trong 0,35 giây.","slide":"Giữ Shift chạy, bấm C để trượt, bắn khi đang trượt.","peek":"Nấp sau cột, ló sang bên và bắn trong 0,8 giây từ lúc thấy bia."}
const NEXT={"micro":"medium","medium":"wide","wide":"micro","smooth":"reactive","reactive":"smooth","peripheral":"wide"}
const CATS={"lab":"Bài aim (điểm)","move":"Di chuyển (% đúng)","duel":"Duel (% trúng)"}
const PRESETS=[
	{"name":"3 bot Shotgun áp sát","bots":3,"level":3,"gun":5},
	{"name":"2 bot S7 giữ góc xa","bots":2,"level":2,"gun":4},
	{"name":"1 đấu 1 với Ác mộng","bots":1,"level":4,"gun":-1}]

var g
var over={}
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
var block_t0=0
var lab_scores=[]
var lab_key=""
var lab_secs=0

func _init(game):
	g=game

# Gọi mỗi khi rời trận (main.shell).
func end_run():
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
	drill=key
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
	return pillar!=null and pillar.intersects_segment(g.cam.position,p)!=null

func shot(hit):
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
	return "%s      %02d s      %d đúng / %d phát"%[MOVES[drill],ceil(g.clock),g.hits,g.shots]

func tick(dt):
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
	var key=drill
	var good=g.hits
	var total=g.shots
	var from_plan=pending=="move"
	var score=100.*good/total if total>=5 else -1.
	if score>=0.:log_score("move",key,score)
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

func build_plan():
	var report=g.review.last_report() if g.review else {}
	var first=report.suggest[0] if not report.is_empty() else "medium"
	var move="stop"
	var worst=INF
	for key in MOVES:
		var sum=0.
		var n=0
		for row in g.cfg.get_value("coach","log",[]):
			if row.cat=="move" and row.key==key:
				sum+=row.score
				n+=1
		# Bài chưa tập được ưu tiên trước.
		var avg=sum/n if n>0 else -1.
		if avg<worst:
			worst=avg
			move=key
	return {"date":today(),"index":0,"steps":[
		{"type":"lab","key":first,"secs":180},
		{"type":"lab","key":NEXT[first],"secs":120},
		{"type":"move","key":move,"secs":120},
		{"type":"duel","key":"duel","secs":180}]}

func plan():
	var p=g.cfg.get_value("coach","plan",{})
	if p.is_empty() or p.date!=today():
		p=build_plan()
		g.cfg.set_value("coach","plan",p)
		g.save()
	return p

func rebuild():
	g.cfg.set_value("coach","plan",build_plan())
	g.save()
	screen()

func step_name(s):
	if s.type=="lab":return g.lab.LABELS[s.key]
	if s.type=="move":return MOVES[s.key]
	return "Đấu bot"

func run_step():
	var p=plan()
	if p.index>=p.steps.size():
		screen()
		return
	var s=p.steps[p.index]
	if s.type=="lab":
		run_lab(s.key,s.secs)
	elif s.type=="move":
		start_drill(s.key,s.secs)
		pending="move"
	elif run_duel({},s.secs):
		pending="duel"

func advance():
	var p=plan()
	p.index+=1
	g.cfg.set_value("coach","plan",p)
	g.save()
	pending=""

func practice_lab(key):
	run_lab(key,0)

func run_lab(key,seconds):
	end_run()
	lab_key=key
	lab_secs=seconds
	lab_scores=[]
	spent=0.
	g.lab.run_drill(key,1,lab_block)

# Lab gọi lại mỗi lần bắt đầu (kể cả khi tiếp tục sau tạm dừng).
func mark():
	block_t0=Time.get_ticks_msec()

func lab_block(samples,valid):
	spent+=(Time.get_ticks_msec()-block_t0)/1000.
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
		log_score("lab",lab_key,score)
	if lab_secs>0:advance()
	screen()

# ---------- Lịch sử và biểu đồ ----------
func log_score(cat,key,score):
	var rows=g.cfg.get_value("coach","log",[])
	rows.append({"date":today(),"cat":cat,"key":key,"score":score})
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

func chart(x,y):
	var data=weekly()
	g.label("TIẾN BỘ 8 TUẦN",x,y,14,g.accent)
	var row=0
	for cat in CATS:
		var top=y+30+row*118
		g.label(CATS[cat],x,top,14,g.DIM)
		for i in 8:
			var left=x+i*62
			g.panel(left,top+92,48,1,Color("344655"))
			var cell=data.get([cat,7-i])
			if cell:
				var value=cell[0]/cell[1]
				var h=maxf(2.,value*.5)
				g.panel(left+8,top+92-h,32,h,g.accent)
				g.label(str(roundi(value)),left+12,top+74-h,12)
		row+=1
	g.label("tuần này →",x+420,y+386,12,g.DIM)

func screen():
	g.shell(6,"")
	g.label("Huấn luyện viên",53,95,29)
	var p=plan()
	g.label("LỘ TRÌNH HÔM NAY   (khoảng 10 phút)",53,145,14,g.accent)
	for i in p.steps.size():
		var s=p.steps[i]
		var mark_text="✓" if i<p.index else ("▶" if i==p.index else "·")
		g.label("%s   %s   —   %d phút"%[mark_text,step_name(s),s.secs/60],53,172+i*28,17)
	if p.index<p.steps.size():
		g.btn("Bắt đầu" if p.index==0 else "Tiếp tục",53,292,200,run_step,true)
	else:
		g.label("Đã xong lộ trình hôm nay.",53,300,17,g.accent)
	g.btn("Tạo lại từ báo cáo mới",267,292,250,rebuild)
	g.label("DI CHUYỂN VÀ BẮN",53,354,14,g.accent)
	var i=0
	for key in MOVES:
		g.tip(g.btn(MOVES[key],53+i*186,380,176,start_drill.bind(key)),HOW[key])
		i+=1
	g.label("KÈO BOT",53,442,14,g.accent)
	var list=PRESETS.duplicate()
	var custom=g.cfg.get_value("coach","custom",{})
	if not custom.is_empty():list.append(custom)
	for j in list.size():
		g.btn(list[j].name,53+(j%2)*278,468+(j/2)*52,268,run_duel.bind(list[j]))
	g.tip(g.btn("Lưu cài đặt Duel thành kèo",331,572,268,save_preset),"Lưu số bot, cấp AI và súng đang chọn. Bot sẽ dùng súng đó.")
	chart(700,145)
	if g.review and not g.review.last_report().is_empty():g.btn("Báo cáo trận gần nhất",53,632,260,g.review.open_last)
	g.btn("Về Chơi",1062,632,166,g.home)
