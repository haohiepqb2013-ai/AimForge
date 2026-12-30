extends RefCounted
# Ghi số liệu một trận Duel ngoại tuyến. Chỉ đọc trạng thái trận, không đổi aim hay sát thương.
const BANDS=["Gần (<8 m)","Trung (8–18 m)","Xa (>18 m)"]
const FLICK={"micro":"Vẩy gần (<20°)","medium":"Vẩy vừa (20–90°)","wide":"Góc rộng (≥90°)"}
const DRILL={"stop":"Dừng rồi bắn","peek":"Ló góc","hold":"Giữ góc","micro":"Vẩy gần","medium":"Vẩy vừa","wide":"Xoay rộng","peripheral":"Ngoại vi","smooth":"Bám mượt","reactive":"Bám đổi hướng"}
const NOISE=["Im","Khẽ","Ồn"]

var g
var active=false
var data={}
var time=0.
var states=[]
var contacts={}
var prev_yaw=0.
var speed=0.
var peak=0.
var turned=0.
var card
var card_left=0.

func _init(game):
	g=game

func begin():
	active=true
	time=0.
	states=[]
	contacts={}
	prev_yaw=g.cam.rotation.y
	speed=0.
	peak=0.
	turned=0.
	card=null
	card_left=0.
	data={"shots":0,"hits":0,"range":[[0,0],[0,0],[0,0]],"moving":[0,0],"still":[0,0],
		"target_moving":[0,0],"target_still":[0,0],"auto":[0,0],
		"flick":{"micro":[0,0,0],"medium":[0,0,0],"wide":[0,0,0]},
		"first":[],"kill":[],"deaths":[]}

func reset_life():
	states.clear()
	contacts.clear()
	prev_yaw=g.cam.rotation.y
	speed=0.
	peak=0.
	turned=0.

func living():
	var out=[]
	if not g.squad:return out
	for u in g.squad.units:
		if u and u.fight and is_instance_valid(u.actor) and u.phase!=u.Phase.DOWN:out.append(u)
	return out

# Góc lệch ngang từ tâm ngắm tới ngực địch. Dương: địch nằm bên trái tâm.
func yaw_error(u):
	var d=u.actor.to_global(Vector3(0,-.382,0))-g.cam.position
	return wrapf(atan2(-d.x,-d.z)-g.cam.rotation.y,-PI,PI)

func nearest_to_aim():
	var best=null
	var score=INF
	for u in living():
		var e=absf(yaw_error(u))
		if not u.visible_to_player():continue
		if e<score:
			score=e
			best=u
	return best

func contact(u):
	var id=u.get_instance_id()
	if not contacts.has(id) or contacts[id].wave!=u.wave:
		contacts[id]={"wave":u.wave,"seen":-1.,"last":-1.,"hit":-1.}
	return contacts[id]

func fade_card(dt):
	if card_left>0.:
		card_left-=dt
		if card_left<=0. and is_instance_valid(card):card.queue_free()

func tick(dt):
	if not active or dt<=0. or not g.squad or g.online():return
	if not g.course or not g.course.fight or g.course.fight.player.hp<=0:return
	time+=dt
	var seen=[]
	for u in living():
		var c=contact(u)
		if u.visible_to_player():
			seen.append(u.get_instance_id())
			if c.seen<0. or (c.hit<0. and time-c.last>2.):c.seen=time
			c.last=time
	var flat=Vector2(g.velocity.x,g.velocity.z).length()
	var pose="đứng yên"
	var level=g.radio.noise_level
	if g.travel.remaining>0.:
		pose="trượt"
	elif g.jump_y>0.:
		pose="đang nhảy"
	elif flat>3.:
		pose="chạy"
	elif flat>.3:
		pose="đi ngồi" if g.crouch>.3 else "đi bộ"
	elif g.crouch>.3:
		pose="ngồi yên"
	states.append({"t":time,"pose":pose,"noise":level,"seen":seen,"loading":g.gear.loading>0.})
	while not states.is_empty() and time-states[0].t>3.:states.pop_front()
	_flick(dt)

# Vẩy chuột: tốc độ vượt 60°/s rồi giảm dưới 20% đỉnh thì xét vị trí dừng.
func _flick(dt):
	var delta=wrapf(g.cam.rotation.y-prev_yaw,-PI,PI)
	prev_yaw=g.cam.rotation.y
	speed=lerpf(speed,absf(delta)/dt,minf(1.,dt*35.))
	if speed>deg_to_rad(60.):
		peak=maxf(peak,speed)
		turned+=delta
		return
	if peak<=0.:return
	turned+=delta
	if speed>peak*.2:return
	var amount=rad_to_deg(absf(turned))
	var direction=signf(turned)
	peak=0.
	turned=0.
	if amount<5.:return
	var target=null
	var best=deg_to_rad(25.)
	for u in living():
		var e=absf(yaw_error(u))
		if e<best and u.visible_to_player():
			best=e
			target=u
	if not target:return
	var key="micro" if amount<20. else ("medium" if amount<90. else "wide")
	var error=yaw_error(target)*direction
	var room=atan2(.25,maxf(1.,g.cam.position.distance_to(target.actor.position)))
	var slot=0 if error< -room else (1 if error>room else 2)
	data.flick[key][slot]+=1

func shot(unit,zone,stop):
	if not active or not g.squad or g.online():return
	var target=unit if zone>=0 else nearest_to_aim()
	var hit=1 if zone>=0 else 0
	data.shots+=1
	data.hits+=hit
	add(data.moving if Vector2(g.velocity.x,g.velocity.z).length()>.5 else data.still,hit)
	if g.active_weapon in [1,2]:add(data.auto,hit)
	if not target:return
	var dist=stop if zone>=0 else g.cam.position.distance_to(target.actor.position)
	add(data.range[0 if dist<8. else (1 if dist<=18. else 2)],hit)
	add(data.target_moving if target.walking else data.target_still,hit)
	if not hit:return
	var c=contact(target)
	if c.hit<0.:
		c.hit=time
		if c.seen>=0.:data.first.append((time-c.seen)*1000.)

func projectile_kill(target):
	if not active or not g.squad or g.online():return
	var c=contact(target)
	if c.hit>=0.:data.kill.append((time-c.hit)*1000.)

func add(pair,hit):
	pair[0]+=hit
	pair[1]+=1

func death(killer,zone,knife):
	if not active or not g.squad or g.online() or not killer or not killer.fight:return
	var local=g.cam.to_local(killer.actor.position)
	var angle=rad_to_deg(atan2(local.x,-local.z))
	var side="trước mặt"
	if absf(angle)>135.:side="sau lưng"
	elif absf(angle)>45.:side="bên phải" if angle>0 else "bên trái"
	var id=killer.get_instance_id()
	var saw=false
	var loud=0
	var reloading=false
	var run=0
	var idle=0
	for s in states:
		if id in s.seen:saw=true
		loud=maxi(loud,s.noise)
		if s.pose in ["chạy","trượt"]:run+=1
		if s.pose in ["đứng yên","ngồi yên"]:idle+=1
		if s.loading:reloading=true
	var now=states[-1] if not states.is_empty() else {"pose":"đứng yên","noise":0}
	if g.gear.loading>0.:reloading=true
	now.noise=g.radio.noise_level
	loud=maxi(loud,now.noise)
	var total=maxi(1,states.size())
	var cause="Đã thấy địch nhưng chưa hạ kịp."
	if reloading:cause="Có nạp đạn trong 3 giây trước khi bị hạ."
	elif not saw and loud==2:cause="Gây ồn rồi bị đánh từ chỗ chưa nhìn thấy."
	elif not saw:cause="Chưa kiểm tra hướng "+side+"."
	elif run>total*.6:cause="Vừa chạy/trượt vừa đối đầu."
	elif idle>total*.8:cause="Đứng yên một chỗ quá lâu khi giao tranh."
	var entry={"side":side,"dist":g.cam.position.distance_to(killer.actor.position),
		"pose":now.pose,"noise":now.noise,"loud":loud,"cause":cause,
		"gun":"Dao" if knife else g.GUNS[killer.fight.active_id],"head":zone==0}
	data.deaths.append(entry)
	_show_card(entry)

func fall_death(distance):
	var entry={"side":"","dist":distance,"cause":"Rơi từ độ cao"}
	data.deaths.append(entry)
	_show_card(entry)

func describe(e):
	if e.side=="":return "Độ cao rơi %.2f m"%e.dist
	return "Từ %s, %.1f m, %s%s  •  Bạn đang %s, mức %s (3 s cuối cao nhất: %s)"%[e.side,e.dist,e.gun," (đầu)" if e.head else "",e.pose,NOISE[e.noise],NOISE[e.loud]]

func _show_card(e):
	if g.mission.active or (g.online() and g.room.coop):return
	if is_instance_valid(card):card.queue_free()
	card=g.hud_card(404,534,472,62)
	card.z_index=6
	var details="Rơi %.1f m"%e.dist if e.side=="" else "%s   •   %.1f m   •   %s"%[e.side.capitalize(),e.dist,e.gun]
	for row in [[details,7,13],[e.cause,27,15]]:
		var line=g.label(row[0],418,534+row[1],row[2])
		line.reparent(card,true)
		line.size.x=444
		line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	card_left=3.2

func rate(pair):
	return float(pair[0])/pair[1] if pair[1]>0 else 0.

func text(pair):
	return "%d%%  (%d/%d)"%[roundi(rate(pair)*100.),pair[0],pair[1]] if pair[1]>0 else "—"

func mean(a):
	if a.is_empty():return -1.
	var sum=0.
	for v in a:sum+=v
	return sum/a.size()

# Trả về đúng một gợi ý [khóa bài lab, lý do].
func suggest(d):
	var best=["",.25,""]
	for key in d.flick:
		var f=d.flick[key]
		var n=f[0]+f[1]+f[2]
		if n<5:continue
		var bad=float(f[0]+f[1])/n
		if bad>best[1]:best=[key,bad,"Hay vẩy %s ở nhóm %s (%d/%d lần lệch)."%["quá đà" if f[0]>=f[1] else "thiếu",FLICK[key],f[0]+f[1],n]]
	var flank=0
	for e in d.deaths:
		if e.side not in ["","trước mặt"]:flank+=1
	if d.deaths.size()>=3 and float(flank)/d.deaths.size()*.8>best[1]:
		best=["peek",float(flank)/d.deaths.size()*.8,"%d/%d lần bị hạ đến từ hai bên hoặc sau lưng."%[flank,d.deaths.size()]]
	if d.target_moving[1]>=10 and d.target_still[1]>=5:
		var gap=rate(d.target_still)-rate(d.target_moving)
		if gap>.15 and gap+.2>best[1]:best=["reactive",gap+.2,"Bắn mục tiêu đang di chuyển kém hơn hẳn mục tiêu đứng."]
	if d.auto[1]>=20 and rate(d.auto)<.25 and .35>best[1]:
		best=["smooth",.35,"Độ chính xác khi dùng súng tự động còn thấp."]
	if d.first.size()>=3 and mean(d.first)>900. and .4>best[1]:
		best=["hold",.4,"Từ lúc thấy địch đến phát trúng đầu tiên mất trung bình %d ms."%mean(d.first)]
	if d.moving[1]>=10 and d.still[1]>=5:
		var loss=rate(d.still)-rate(d.moving)
		if loss>.2 and loss+.2>best[1]:best=["stop",loss+.2,"Khi di chuyển, tỷ lệ trúng giảm %.0f điểm phần trăm."%(100.*loss)]
	if best[0]=="":
		return ["medium","Chưa đủ số phát để kết luận." if d.shots<10 else "Không thấy điểm lệch nào rõ, giữ nhịp với bài cơ bản."]
	return [best[0],best[2]]

func finish():
	active=false
	var d=data.duplicate(true)
	d.date=Time.get_datetime_string_from_system(false,true)
	d.sens=float(g.opt("Sensitivity"))
	d.fov=int(g.opt("FOV"))
	d.game=int(g.opt("Game"))
	d.cm=g.cm()
	d.level=int(g.opt("Bot level"))
	d.suggest=suggest(d)
	if g.training:g.training.record_week(d)
	var all=g.cfg.get_value("coach","reports",[])
	all.push_front(d)
	all.resize(mini(60,all.size()))
	g.cfg.set_value("coach","reports",all)
	g.save()
	return d

# So độ chính xác giữa cấu hình chuột này và các cấu hình khác trong các trận đã lưu.
func sens_note(d):
	var same=[0,0]
	var other=[0,0]
	var n=[0,0]
	for r in g.cfg.get_value("coach","reports",[]):
		if r.game!=d.game:continue
		var match_now=is_equal_approx(r.sens,d.sens) and r.fov==d.fov
		var pair=same if match_now else other
		pair[0]+=r.hits
		pair[1]+=r.shots
		n[0 if match_now else 1]+=1
	var line="Sens %.3f  •  %.1f cm/360°  •  FOV %d°:  %s qua %d trận"%[d.sens,d.cm,d.fov,text(same),n[0]]
	if n[1]>0:line+="     |     Cấu hình khác: %s qua %d trận"%[text(other),n[1]]
	return line

func screen(d):
	g.shell(6,"")
	g.label("Báo cáo trận Duel",53,95,29)
	g.label("%s   •   Lv %d   •   %d phát, %d trúng"%[d.date,d.level+1,d.shots,d.hits],53,138,15,g.DIM)
	g.label("ĐỘ CHÍNH XÁC",53,178,14,g.accent)
	for i in 3:g.label(BANDS[i]+":   "+text(d.range[i]),53,204+i*27,17)
	g.label("Đang di chuyển:   "+text(d.moving),53,294,17)
	g.label("Đứng yên:   "+text(d.still),53,321,17)
	g.label("THỜI GIAN",460,178,14,g.accent)
	var first=mean(d.first)
	var kill=mean(d.kill)
	g.label("Thấy địch → trúng đầu tiên:   "+("%d ms"%first if first>=0 else "—"),460,204,17)
	g.label("Trúng đầu tiên → hạ:   "+("%d ms"%kill if kill>=0 else "—"),460,231,17)
	g.label("VẨY CHUỘT   (quá / thiếu / đúng)",850,178,14,g.accent)
	var y=204
	for key in FLICK:
		var f=d.flick[key]
		g.label("%s:   %d / %d / %d"%[FLICK[key],f[0],f[1],f[2]],850,y,17)
		y+=27
	g.panel(53,358,1174,70,g.PANEL)
	g.label("NÊN TẬP:   "+DRILL[d.suggest[0]],70,366,22,g.accent)
	g.label(d.suggest[1],70,398,16)
	g.label("BỊ HẠ  %d  LẦN   (3 lần gần nhất)"%d.deaths.size(),53,441,14,g.accent)
	var recent=d.deaths.slice(maxi(0,d.deaths.size()-3))
	for i in recent.size():
		g.label(describe(recent[i]),53,466+i*44,14,g.DIM)
		g.label(recent[i].cause,53,485+i*44,15)
	g.label(sens_note(d),53,604,14,g.DIM)
	if g.training:g.btn("Tập ngay: "+DRILL[d.suggest[0]],53,632,290,g.training.practice_lab.bind(d.suggest[0]),true)
	if g.training:g.btn("Huấn luyện viên",357,632,220,g.training.screen)
	g.btn("Lịch sử",591,632,160,g.stats)
	g.btn("Tập lại",765,632,150,g.start.bind(4))
	g.btn("Về Chơi",1062,632,166,g.home)

func last_report():
	var all=g.cfg.get_value("coach","reports",[])
	return all[0] if not all.is_empty() else {}

func open_last():
	var d=last_report()
	if not d.is_empty():screen(d)
