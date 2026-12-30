extends RefCounted

const TITLES=["Đặt tâm ngang đầu","Dừng và đảo hướng","Thăm dò và mở rộng","Chia góc","Giữ góc và phản xạ","Đọc tình huống","Đấu góc bắn trả"]
const WHY=[
	"Trước khi ló, đặt tâm sát mép ở độ cao đầu để giảm quãng rê.",
	"Khi ra khỏi góc, nhả phím hoặc đảo hướng để giảm vận tốc trước phát đầu.",
	"Thăm dò để lấy tin rồi rút. Nếu mở rộng, đi qua mép và kết thúc pha.",
	"Khi có nhiều hướng địch, mở từng lát để chỉ phải xử lý một hướng.",
	"Khi giữ cửa, chờ đúng mục tiêu để tránh bắn sớm hoặc bắn vào mồi.",
	"Trước khi giao tranh, cân nhắc máu, đạn, âm thanh và số địch.",
	"Khi đối thủ giữ hoặc ló từ chỗ nấp, tìm đường bắn trước khi bị hạ."]
const ACTIONS=["Ló ra","Giữ góc","Rút lui","Đổi góc"]
const MODES=["Có hướng dẫn","Ngẫu nhiên","Kiểm tra lên cấp"]
const TECH=["Ló nhanh","Nhử bằng vai","Mở rộng"]
const PROBES=[Vector3.ZERO,Vector3(-.3,-.34,0),Vector3(.3,-.34,0),Vector3.DOWN*.6]
var g
var level=0
var kind=0
var gun=2
var round_id=0
var results=[]
var walls=[]
var actors=[]
var goals=[]
var seen=[]
var brakes=[]
var r={}
var side=1
var style=0
var layout=0
var delay=0.
var decoy=false
var moving=false
var ready=false
var age=0.
var contact=-1.
var fired_at=-10.
var choice=0
var decision=""
var decision_reason=""
var cards=[]
var cover_time=0.

func _init(game):
	g=game

func title():
	return "Cấp %d   •   %s   /   Lượt %d"%[level+1,TITLES[level],round_id+1]

func tier():
	return clampi(int(g.cfg.get_value("peek_school","tier",1)),1,7)

func menu(i=0):
	budget=0.
	adjust=0
	if g.online() or g.room.grouped():
		g.show_hint("Học viện dành cho tập cá nhân. Hãy rời nhóm trước.")
		return
	level=i
	g.shell(6,"")
	g.label("HỌC VIỆN PEEK VÀ PHẢN XẠ",52,97,25,g.accent)
	for j in 7:
		g.btn("%d    %s"%[j+1,TITLES[j]],52,155+j*58,348,menu.bind(j),j==i,48)
	g.label(WHY[i],432,150,17)
	g.label("MẪU NHÌN TỪ TRÊN    •    Xanh là bạn, đỏ là địch, vàng là hướng ngắm",432,197,16,g.accent)
	diagram(true)
	g.label(["Ló sang bên và bắn trúng với sai lệch ban đầu ≤ 4°.","Di chuyển ngang rồi bắn trúng khi tốc độ dưới 0,5 m/s.","Ló nhanh, nhử vai hoặc mở rộng theo yêu cầu trên màn hình.","Hạ từng mục tiêu trước khi mở thêm hướng tiếp theo.","Dấu xanh là mồi. Không bắn mồi. Địch không có vòng.","Chọn một trong bốn cách xử lý theo dữ kiện của lượt.","Hạ đối thủ trước khi mất hết 100 máu."][i],432,458,17)
	var profile=g.GAMES[g.opt("Game")]
	g.label(profile+"   •   "+("Dừng bằng nhả phím. Không yêu cầu đảo hướng." if g.opt("Game") not in [0,1] else "Có thể đảo hướng để hãm."),432,494,16,g.DIM)
	g.btn("Súng    "+g.GUNS[gun]+"   ›",432,535,277,cycle_gun,false,44)
	g.label("Cấp đã mở %d/7    •    Đạt 4/5 để lên cấp"%tier(),727,545,17)
	for j in 3:
		g.btn(MODES[j],432+j*261,601,248,begin.bind(j),j==0).disabled=j==2 and level>=tier()
	g.btn("Huấn luyện viên",52,601,300,g.training.screen)

func cycle_gun():
	gun=(gun+1)%6
	menu(level)

func diagram(sample):
	var c=Control.new()
	c.position=Vector2(436,237)
	c.size=Vector2(744,203)
	c.mouse_filter=Control.MOUSE_FILTER_IGNORE
	g.ui.add_child(c)
	c.draw.connect(draw_map.bind(c,sample))

func xy(v):
	return Vector2(372+v.x*32,145+v.z*11)

func draw_map(c,sample):
	c.draw_rect(Rect2(0,0,744,203),Color("142431"))
	var p=Vector2(450,172) if sample else xy(r.feet)
	var targets=[Vector3(0,0,-9)] if sample else goals
	if sample:
		var hold=level in [4,6]
		c.draw_rect(Rect2(335,85 if hold else 125,74,10),Color.GRAY)
		if level==3:targets=[Vector3(3,0,-9),Vector3(0,0,-9),Vector3(-3,0,-9)]
		if hold:
			p=Vector2(372,172)
			targets=[Vector3(2.8,0,-9)]
		var path=[Vector2(372,172),p]
		if level==2:path.append(Vector2(372,172))
		if level==1:path.append(Vector2(437,172))
		for j in range(1,path.size()):c.draw_line(path[j-1],path[j],Color.CYAN,3)
	else:
		for w in walls:c.draw_rect(Rect2(xy(w.position),Vector2(w.size.x*32,w.size.z*11)),Color.GRAY)
	for t in targets:c.draw_circle(xy(t),6,Color.SALMON)
	c.draw_circle(p,7,Color.CYAN)
	c.draw_line(p,xy(targets[0]) if sample else xy(r.aim),Color.GOLD,2)
	if sample:
		c.draw_string(ThemeDB.fallback_font,Vector2(16,30),["Tâm sát mép","Đảo chiều rồi dừng","Ra rồi về","Phải → giữa → trái","Đợi địch qua mép","Ít máu → rút","Canh bên sườn"][level],HORIZONTAL_ALIGNMENT_LEFT,-1,17)

var budget=0.
var total_budget=0.
var adjust=0
var card_start=0
var old_gun=2

func timed(i,seconds,difficulty):
	level=i
	budget=seconds
	total_budget=seconds
	adjust=difficulty
	old_gun=gun
	gun=2
	begin(1)

func begin(mode):
	kind=mode
	bait_slots=[0,1,2,3,4]
	bait_slots.shuffle()
	bait_slots.resize(2)
	cards=[0,1,2,3,randi_range(0,3)]
	cards.shuffle()
	round_id=0
	results=[]
	next()

func next():
	side=[-1,1].pick_random() if kind else 1
	style=round_id%3 if kind!=1 else randi_range(0,2)
	layout=randi_range(0,3) if kind else 0
	delay=randf_range(.55,2.3) if kind else .8
	moving=level==4 or (level==6 and (round_id%2==1 if kind!=1 else randf()<.5))
	decoy=level==4 and (round_id==1 if kind==0 else (round_id in bait_slots if kind==2 else randf()<.35))
	ready=false
	age=0.
	contact=-1.
	fired_at=-10.
	walls=[]
	actors=[]
	goals=[]
	seen=[]
	brakes=[]
	r={"first":-1.,"mouse":-1.,"aimed":-1.,"shot":-1.,"error":-1.,"exposed":0.,"speed":-1.,"stop":-1.,"gap":-1.,"peak":0,"missed":0,"damage":0,"early":false,"bait":false,"ok":false,"reason":"","flank":side,"tech":style,"weapon":gun,"angle":layout,"reverse":false}
	if level==5:
		card()
		return
	var t=g.training
	t.end_run()
	t.drill="academy"
	t.over={"Zone":0,"Seconds":18,"Target":1,"Size":1.,"Speed":1.,"Adaptive":false,"WASD":true,"Head only":false}
	var before=int(g.opt("Weapon"))
	g.start(0)
	t.prev_weapon=before
	g.gear.equip(gun)
	g.cue.position=Vector2(60,117)
	g.cue.size=Vector2(1160,80)
	g.cue.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	g.cue.add_theme_font_size_override("font_size",18)
	var z=-randf_range(7.8,11.) if kind else -9.
	var h=randf_range(1.26,1.68) if kind else 1.6
	var w=[1.16,1.42,1.04,1.28][layout]
	var center=-4.6 if moving else -.75
	if level==3:w=1.26
	if level==6 and not moving:w=.98
	wall(0.,center,w*2.,[2.7,2.3,3.1,1.9][layout])
	if layout==1 or layout==2:
		var gap=1.55 if layout==1 else 3.
		wall(side*(w+gap+3.),center,6.,3.)
		if level!=3:wall(-side*(w+gap+3.),center,6.,3.)
	for j in (3 if level==3 else 1):
		var actor=g.bot if j==0 else g.make_actor()[0]
		var x=(1-j)*3.*side if level==3 else (randf_range(-.55,.55) if kind else 0.)
		if moving:x=0.
		actor.position=Vector3(x,h,z)
		actor.scale=Vector3.ONE*h/1.6
		actor.visible=false
		actors.append(actor)
		goals.append(actor.position)
	cover_time=0.
	if decoy:
		g.mesh(g.bot,Vector3(0,.35,0),Vector3(.42,.42,.42),Color.CYAN,true,true)
	ready=true

var bait_slots=[]
func wall(x,z,w,h):
	var b=AABB(Vector3(x-w*.5,0,z-.18),Vector3(w,h,.36))
	walls.append(b)
	g.mesh(g.arena,b.get_center(),b.size,Color("435467"))

func blocked(a,b):
	for box in walls:
		if box.intersects_segment(a,b)!=null:return true
	return false

func visible(a,b,screen):
	for offset in PROBES:
		var pt=b+offset
		if not blocked(a,pt) and (not screen or g.cam.is_position_in_frustum(pt)):return true
	return false

func mouse():
	if ready and r.first>=0 and r.mouse<0:r.mouse=age

func observe():
	var count=0
	for j in actors.size():
		var a=actors[j]
		if not a.visible:continue
		if visible(g.cam.position,a.position,true):
			count+=1
			if j not in seen:seen.append(j)
			if r.first<0:
				r.first=age
				r.error=rad_to_deg((-g.cam.global_basis.z).angle_to(a.position-g.cam.position))
	r.peak=maxi(r.peak,count)
	if count>0 and r.aimed<0 and target_index()>=0:r.aimed=age

func target_index(spread=false):
	var old=g.bot
	var idx=-1
	for j in actors.size():
		g.bot=actors[j]
		if (g.practice_hit() if spread else g.on_target()):
			idx=j
			break
	g.bot=old
	return idx

func shot(hit):
	if not ready or r.reason!="":return
	r.weapon=g.active_weapon
	observe()
	if r.shot<0:
		r.shot=age
		r.speed=Vector2(g.velocity.x,g.velocity.z).length()
		if r.stop>=0:r.gap=age-r.stop
	if r.first<0:
		r.early=true
		resolve(false,"Bắn sớm, chờ thấy địch.")
		return
	if decoy:
		r.bait=true
		resolve(false,"Mồi xanh, đừng bóp cò.")
		return
	var idx=target_index(true) if level==3 else (0 if hit else -1)
	if idx<0:
		if level!=6:resolve(false,"Trượt mục tiêu, chỉnh tâm trước khi bắn.")
		return
	actors[idx].visible=false
	g.hits+=1
	g.radio.play("hit")
	match level:
		0:resolve(r.error<=4.-adjust,"Đặt tâm gần mép và ngang đầu hơn.")
		1:resolve(r.speed<.5 and r.stop>=0 and g.jump_y<=0.,"Hãy di chuyển ngang rồi dừng trước khi bắn.")
		2:resolve(style==2 and absf(g.base_pos.x)>=2.1 and r.damage==0,"Hãy làm đúng kiểu ló được giao.")
		3:
			if actors.all(func(a):return not a.visible):resolve(r.peak==1,"Đã mở nhiều hướng cùng lúc.")
		_:resolve(true,"")

func resolve(ok,why):
	if level!=5:
		r.feet=g.base_pos
		r.aim=g.cam.position-g.cam.global_basis.z*minf(12.,g.cam.position.distance_to(goals[0]))
	r.ok=ok
	r.reason="Đạt" if ok else why
	ready=false

func step(dt):
	if not ready:
		if r.reason!="":report()
		return
	age+=dt
	var speed=Vector2(g.velocity.x,g.velocity.z).length()
	if speed>=.5:r.stop=-1.
	if absf(g.velocity.x)>1.:
		if brakes.is_empty():brakes.append(signf(g.velocity.x))
		elif brakes[0]*g.velocity.x<0:r.reverse=true
	if not brakes.is_empty() and speed<.5 and r.stop<0:r.stop=age
	if age>=delay and not r.has("spawn"):
		r.spawn=age
		for a in actors:a.visible=true
	if moving and age>=delay:
		g.bot.position.x=side*minf(5.2,(age-delay)*(3.75+.6*adjust))
		goals[0]=g.bot.position
	observe()
	var open=false
	for a in actors:
		if a.visible and visible(a.position,g.cam.position,false):open=true
	if open:
		cover_time=0.
		r.exposed+=dt
		if contact<0:contact=age
		if level in [2,6] and age-contact>=[.68,.59,.52,.46,.4,.36,.31][level] and age-fired_at>=.32 and not blocked(g.bot.position,g.cam.position):
			fired_at=age
			g.radio.shot(2,g.bot.position)
			r.damage+=34
			if level==2 or r.damage>=100:
				resolve(false,"Chưa bắn trả, rút về sau vật che." if r.shot<0 else "Bắn trượt và lộ quá lâu, hãy đổi góc.")
	else:
		contact=-1.
		cover_time+=dt
		if level==2 and cover_time>=.08 and style!=2 and r.exposed>0. and (style==1 or r.first>=0):
			resolve(r.damage==0 and r.exposed<=.7-.12*adjust and (style!=1 or r.first<0),"Lộ quá rộng hoặc quá lâu. Chỉ nhử vai rồi trở về." if style==1 else "Rút lại sớm hơn.")
	if decoy and r.first>=0 and age-r.first>=1.4:resolve(true,"")
	g.cue.text=title()+"     •     "+("Mở góc" if not moving else "Giữ góc")+"     •     "+str(maxi(0,100-r.damage))+" HP\n"
	if level==2:g.cue.text+=TECH[style]+"    "
	if level==4:g.cue.text+="Không bắn mồi xanh.    "
	if kind==0:g.cue.text+=WHY[level] if level!=2 else ["Thấy địch rồi về chỗ nấp.","Chỉ nhô vai rồi rút, không cần bắn.","Mở ngang ít nhất 2,1 m rồi bắn trúng."][style]
	if not ready:report()

func timeout():
	if r.reason=="":resolve(false,"Hết giờ, hãy quan sát các mép còn lại.")
	report()
func card():
	g.shell(6,"")
	choice=round_id%4 if not kind else cards[round_id%cards.size()]
	card_start=Time.get_ticks_msec()
	var healthy=randi_range(70,100)
	var ammo=randi_range(8,16)
	var sound=["Đang nạp đạn","Bước chân tiến lại","Bước chân gần","Hai hướng áp sát"][choice]
	var hp=randi_range(8,24) if choice==2 else healthy
	var rounds=randi_range(0,2) if choice==2 else ammo
	decision="%d máu   •   %d viên   •   %d địch   •   %s"%[hp,rounds,2 if choice==3 else 1,sound]
	decision_reason=["Đối thủ đang nạp, bạn còn đủ máu và đạn.","Giữ mép để đón đối thủ đang tiến lại.","Máu và đạn đều ít, cần về chỗ nấp.","Hai hướng áp sát, hãy đổi vị trí để tách hướng."][choice]
	r.context=decision
	g.label(title(),58,125,28,g.accent)
	g.label(decision,58,224,24)
	if not kind or adjust<0:g.label(decision_reason,58,282,19)
	if adjust>0:g.label("Mức nâng cao   •   Chọn trong 5 giây",58,282,19,g.accent)
	for j in 4:g.btn(ACTIONS[j],58+j*285,372,265,choose.bind(j))
	if budget>0:g.btn("Huấn luyện viên",58,590,230,g.training.screen)
	else:g.btn("Về học viện",58,590,230,menu.bind(level))

func choose(j):
	age=(Time.get_ticks_msec()-card_start)/1000.
	r.answer=j
	r.expected=choice
	if adjust>0 and age>5.:resolve(false,"Quá 5 giây. Gợi ý    "+ACTIONS[choice])
	else:resolve(choice==j,"Gợi ý    "+ACTIONS[choice])
	report()

func ms(t):
	return "—" if t<0 else "%d ms"%roundi(t*1000.)

func report():
	if level!=5:
		r.missed=actors.size()-seen.size()
		r.targets=goals.duplicate()
		r.info=r.first>=0 and r.damage==0
	r.decoy=decoy
	results.append(r)
	var good=results.filter(func(row):return row.ok).size()
	var n=results.size()
	var scheduled=budget>0
	if scheduled:budget=maxf(0.,budget-maxf(.1,age))
	var done=budget<=0 if scheduled else n==5
	var passed=done and kind==2 and good>=4
	var section="peek_school"
	if passed:g.cfg.set_value(section,"tier",maxi(tier(),mini(7,level+2)))
	var model=preload("res://coach_model.gd")
	model.record(g.cfg,g.opt("Game"),Time.get_date_string_from_system(),model.SCHOOL[level],[100.*int(r.ok)])
	var history=g.cfg.get_value(section,"history",[])
	history.push_front({"date":Time.get_date_string_from_system(),"level":level+1,"mode":kind,"profile":g.opt("Game"),"data":r})
	if history.size()>140:history.resize(140)
	g.cfg.set_value(section,"history",history)
	g.save()
	g.shell(6,"")
	g.label(title()+"    •    "+MODES[kind],52,94,23)
	g.label(r.reason,52,141,23,g.accent)
	g.label("Đạt %d/%d"%[good,n],52,196,20)
	if level==5:
		g.label(decision,52,265,20)
		g.label(decision_reason,52,319,20)
	else:
		g.label("Từ đầu lượt",52,241,18,g.accent)
		for pair in [["Thấy địch",r.first],["Bắt đầu rê",r.mouse],["Tâm chạm",r.aimed],["Phát đầu",r.shot]]:
			g.label(pair[0]+"    "+ms(pair[1]),52,279+["Thấy địch","Bắt đầu rê","Tâm chạm","Phát đầu"].find(pair[0])*35,18)
		g.label("Xanh là bạn   •   Đỏ là vị trí địch   •   Vàng là hướng tâm",436,197,17)
		diagram(false)
		var line=""
		match level:
			0:line="Lệch đầu khi vừa thấy    "+("%.2f°"%r.error if r.first>=0 else "—")
			1:line="Tốc độ    %s    •    Dừng đến bắn    %s"%["%.2f m/s"%r.speed if r.speed>=0 else "—",ms(r.gap)]
			2:line=TECH[style]+"    •    Lộ "+ms(r.exposed)+"    •    Thấy địch an toàn    "+("Có" if r.info else "Không")
			3:line="Góc đồng thời    %d    •    Bỏ sót    %d"%[r.peak,r.missed]
			4:
				var bait_count=results.filter(func(row):return row.decoy).size()
				line="Phản xạ %s    •    Bắn sớm %.0f%%    •    Bắn nhầm %d/%d mồi"%[ms(r.shot-r.first if r.first>=0 else -1.),100.*results.filter(func(row):return row.early).size()/n,results.filter(func(row):return row.bait).size(),bait_count]
			6:line="Thắng pha đầu %.0f%%    •    Mất %d máu"%[100.*good/n,mini(100,r.damage)]
		g.label(line,52,465,20,g.accent)
		g.label(WHY[level],52,506,17,g.DIM)
	if done and kind==2:g.label("Đạt kiểm tra" if passed else "Chưa đạt 4/5, hãy thử lại.",52,555,19,g.accent)
	round_id+=1
	if scheduled:
		if done:
			g.training.advance()
			gun=old_gun
			adjust=0
		else:
			g.label("Còn khoảng %d giây tập"%ceili(budget),52,552,17)
			g.btn("Lượt tiếp theo",901,610,286,next,true)
		g.btn("Huấn luyện viên",52,610,235,g.training.screen)
		return
	g.btn("Về học viện",52,610,235,menu.bind(level))
	if not done:g.btn("Lượt tiếp theo",901,610,286,next,true)
	else:g.btn("Tập lại",901,610,286,begin.bind(kind),true)
