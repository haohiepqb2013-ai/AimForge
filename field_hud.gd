extends Control

var g
var expanded=false
var next=0
var objective=""
var results=[]
var ammo=""
var above=""
var below=""
var current=""
var hint=""
var watching=false
var roster=[]
var style
var display_body=false

func setup(owner):
	g=owner
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	size=Vector2(1280,720)
	g.ui.add_child(self)
	z_index=4

func mission():
	return g.online() and g.room.coop and g.room.drill<0 and g.room.stage_index>=g.mission.stages.size()

func handle(e):
	if not mission() or not e is InputEventKey or not e.pressed or e.keycode not in [KEY_PAGEDOWN,KEY_PAGEUP]:return false
	expanded=e.keycode==KEY_PAGEDOWN
	refresh()
	return true

func objectives():
	if not mission() or not g.squad:return ""
	var s=g.squad
	var forest=g.room.game.forest
	var count=str(s.progress)+"/"+str(s.quota)
	var text="NHIỆM VỤ    •    "+("Hồ sơ "+str((forest.progress&1)+((forest.progress>>1)&1))+"/2" if forest else "Mục tiêu "+count)
	if not expanded:return text+"    [PgDn]"
	text+="    [PgUp]\n"+("✓" if s.progress>=s.quota else "○")+"  Hạ đối thủ    "+count
	if forest:
		for i in 2:text+="\n"+("✓" if forest.progress&(1<<i) else "○")+"  Thu hồ sơ "+str(i+1)
		if forest.progress!=3:text+="\n"+forest.status()
	return text

func _process(_dt):
	if not g.playing or g.quick_open() or g.room.loading():return
	var now=Time.get_ticks_msec()
	if now<next:return
	next=now+50
	refresh()

func gun_name(id,u):
	if id==0 and u and u.wheel:return "R6"
	return g.GUNS[id].get_slice(" • ",1)

func refresh():
	style=g.interface_style
	objective=objectives()
	roster.clear()
	if g.room.wire:
		var ids=g.room.members.keys()
		ids.sort()
		for id in ids:
			if g.room.members[id].watch:continue
			roster.append([g.room.members[id].name,g.room.voice.indicator(id)])
			if roster.size()==5:break
	var game=g.room.game
	results.clear()
	if game and game.ended=="Hoàn thành bài tập" and g.room.coop:
		for key in game.units:
			if not g.room.members.has(key):continue
			var score=game.practice.score_text(key) if game.practice else ("%d hạ gục"%game.units[key].kills)
			results.append(g.room.members[key].name.left(18)+"   •   "+score)
	var u=game.me if game else null
	watching=game!=null and (game.watching or not u)
	display_body=not watching and is_instance_valid(g.body_status) and g.body_status.get_parent()==g.ui
	if is_instance_valid(g.body_status):g.body_status.visible=display_body
	if watching:
		hint="Q / E   Đổi người    •    V   Chuyển góc"
		queue_redraw()
		return
	var body=u.body if u else (g.course.fight.player if g.combat() else null)
	var gear=g.gear
	var id=u.gun if u else g.active_weapon
	var count=u.clip[id] if u else gear.ammo[id]
	var cap=u.capacity(id) if u else gear.CAP[id]
	var kit=u!=null and not u.kit.is_empty()
	above=""
	below=""
	if gear.enabled() and not (body and (body.backup or body.unarmed())):
		for dir in [-1,1]:
			var other=gear.neighbor(id,dir,u)
			if other==id:continue
			if dir<0:above=gun_name(other,u)
			else:below=gun_name(other,u)
	current=gun_name(id,u)
	ammo="%02d / %02d"%[count,cap]
	if u and u.twin:
		current+="   ×2"
		ammo="T %02d   P %02d"%[u.off_clip,count]
	hint="[%s] Soi súng"%g.key_label(g.key(g.INSPECT_KEY))
	if kit:hint+="    [%s] Phụ kiện"%g.key_label(g.key(g.MOD_KEY))
	if kit and u.parts.x in [2,3,4,5] and g.ads>.85:hint="Tâm chuẩn   %d m   •   %d×"%[g.Flight.ZERO[6 if u.wheel and u.gun==0 else u.gun],g.room.ARM.A.POWER[u.parts.x]]
	if gear.pulse():
		current="LASER"
		ammo="LOCK" if gear.lock else "—"
		hint="Giữ nút bắn để bám bia"
	elif gear.training:ammo="∞"
	elif g.blade.active():
		current="DAO"
		ammo="1,85 m"
		hint="[%s] Cất dao"%("V" if kit and g.key(15)==KEY_3 else g.key_label(g.key(15)))
	elif body and (body.unarmed() or body.lost_gun(id)):
		current="MẤT SÚNG"
		ammo="—"
		hint="[%s] Nhặt súng    [%s] Sơ cứu"%[g.key_label(g.key(g.PICKUP_KEY)),g.key_label(g.key(13))]
	elif gear.loading>0 or (u and u.reload_time>0):hint="Đang nạp đạn…"
	elif count==0 or (u and u.twin and u.off_clip==0):hint="[%s] Nạp đạn"%g.key_label(g.key(12))
	if game and game.context_hint!="":hint=game.context_hint
	elif body and body.heal>0:hint=("Băng bó" if body.field_dressing else "Tiêm")+"   %.1f s"%body.heal
	elif body and body.waiting_to_seat():hint="[%s] Ngồi để băng chân"%g.key_label(g.key(5))
	elif body and body.missing and not game and g.pickup_slot(0,g.base_pos,g.cam.position,body,g.course)>=0:hint="[%s] Nhặt súng"%g.key_label(g.key(g.PICKUP_KEY))
	if body and body.hp<=0:hint="Đã bị hạ"
	queue_redraw()

func caption(t,x,y,w,px,color,align=HORIZONTAL_ALIGNMENT_CENTER):
	draw_string_outline(style.font,Vector2(x,y),t,align,w,px,3,Color(0,0,0,.65))
	draw_string(style.font,Vector2(x,y),t,align,w,px,color)

func card(x,y,w,h):
	draw_rect(Rect2(x,y,w,h),Color(style.bg,.71))
	draw_rect(Rect2(x,y,2,h),Color(style.accent,.85))

func _draw():
	if not is_instance_valid(style):return
	if not results.is_empty():
		card(451,244,378,16+results.size()*28)
		for i in results.size():caption(results[i],462,269+i*28,356,16,style.ink)
	if objective!="":
		var lines=objective.split("\n")
		card(922,14,342,18+lines.size()*23)
		for i in lines.size():caption(lines[i],936,37+i*23,318,15 if i==0 else 13,style.accent if i==0 else style.ink,HORIZONTAL_ALIGNMENT_LEFT)
	if not roster.is_empty():
		for i in 5:
			var center=Vector2(58+i*90,655)
			draw_circle(center,22,Color(style.bg,.8))
			draw_arc(center,23,0,TAU,40,Color(style.muted,.4),1.5,true)
			if i>=roster.size():continue
			var state=roster[i][1]
			var color=style.accent if state.state=="talking" else style.ink
			if state.state=="talking":
				draw_arc(center,24+minf(6,state.level*14),0,TAU,48,color,2,true)
				for j in 5:
					var v=Vector2(0,3+minf(12,state.level*28)*(1.-abs(j-2)*.3))
					var p=center+Vector2((j-2)*5,0)
					draw_line(p-v,p+v,color,2,true)
			else:
				draw_rect(Rect2(center-Vector2(3,10),Vector2(6,12)),color)
				draw_arc(center,7,0,PI,18,color,2,true)
				draw_line(center+Vector2(0,7),center+Vector2(0,12),color,2)
				if state.state=="off":draw_line(center+Vector2(-11,11),center+Vector2(11,-11),Color("ff716c"),3,true)
			var nick=roster[i][0]
			caption(nick.left(4)+"…"+nick.right(3) if nick.length()>9 else nick,center.x-43,701,86,13,color)
	if watching:
		caption(hint,900,690,365,15,style.ink)
		return
	var x=968 if display_body else 1076
	card(x,559,182,139)
	caption("▲   "+above if above!="" else "",x,582,182,14,style.muted)
	caption(current,x,612,182,18,style.accent)
	caption(ammo,x,651,182,30,style.ink)
	caption("▼   "+below if below!="" else "",x,688,182,14,style.muted)
	caption(hint,906,520,358,15,style.ink,HORIZONTAL_ALIGNMENT_RIGHT)
