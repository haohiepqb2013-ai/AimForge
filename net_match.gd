extends RefCounted
const Pawn=preload("res://net_pawn.gd")
const TEAM_BLUE=Color("38c8ff")
const TEAM_RED=Color("f03545")
var g
var units={}
var loaded={1:true}
var me
var waiting=true
var workshop=preload("res://armory.gd").new()
var elapsed=-3.
var waiting_time=0.
var ended=""
var delay=0.
var next_send=0.
var seq=0
var follow=0
var fly=false
var watching=false
var menu=false
var keys={}
var host_tick=0
var last_tick=-1
var status
var exit_panel=[]
var received=false

func _init(owner):
	g=owner

func spawns(n):
	var points=[g.base_pos]
	var area=g.course.nav.region
	var step=maxi(1,int(sqrt(area.get_area()/1400.)))
	var candidates=[]
	for x in range(area.position.x,area.end.x,step):
		for z in range(area.position.y,area.end.y,step):
			var cell=Vector2i(x,z)
			var pos=Vector3(x*.5,0,z*.5)
			if g.course.valid(cell) and (not g.custom or g.custom.bounds.grow(-.5).has_point(Vector2(pos.x,pos.z))):
				candidates.append(pos)
	var origin=Vector2i(roundi(g.base_pos.x*2),roundi(g.base_pos.z*2))
	# Flood the spawn component once. A distant point on another island is unusable.
	var queue=[origin]
	var connected={origin:true}
	while not queue.is_empty():
		var at=queue.pop_back()
		for offset in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
			var cell=at+offset
			if not connected.has(cell) and g.course.valid(cell):
				queue.append(cell)
				connected[cell]=true
	# Alternate banks, facing inward. Prefer real gates in the same walkable component.
	var forward=Vector3.FORWARD.rotated(Vector3.UP,g.cam.rotation.y)
	var across=Vector3.RIGHT.rotated(Vector3.UP,g.cam.rotation.y)
	var far_bank=[]
	var home_bank=[]
	for gate in g.course.doors:
		if gate.basis.z.dot(forward)>-.7:continue
		var spawn_point=gate.position+gate.basis.z*2.3
		var cell=Vector2i(roundi(spawn_point.x*2.),roundi(spawn_point.z*2.))
		if not connected.has(cell) or not g.course.player_safe(spawn_point,.48):continue
		if (spawn_point-g.base_pos).dot(forward)<6.:continue
		far_bank.append(spawn_point)
	for side in [-1.,1.]:
		for offset in [7.5,6.,4.5,3.]:
			var spawn_point=g.base_pos+across*offset*side
			var cell=Vector2i(roundi(spawn_point.x*2.),roundi(spawn_point.z*2.))
			if connected.has(cell) and g.course.player_safe(spawn_point,.48):
				home_bank.append(spawn_point)
				break
	for j in range(points.size(),n):
		var best=1.5
		var pick=null
		var bank=far_bank if j%2==1 else home_bank
		for v in bank:
			var spacing=INF
			for p in points:spacing=minf(spacing,v.distance_squared_to(p))
			if spacing>best:
				pick=v
				best=spacing
		if pick!=null:
			points.append(pick)
			bank.erase(pick)
			continue
		for v in candidates:
			if not connected.has(Vector2i(v.x*2,v.z*2)):continue
			if (v-g.base_pos).dot(forward)<-.01:continue
			var d=INF
			for p in points:d=minf(d,v.distance_squared_to(p))
			if d>best:
				pick=v
				best=d
		if pick==null:break
		points.append(pick)
	return points

func mount():
	g.bot.visible=false
	var r=g.room
	var count=r.count_role(false)
	var spots=spawns(count) if r.host else [g.base_pos]
	if r.host and spots.size()<count:
		ended="Map không đủ chỗ xuất phát. Đổi map."
		return
	for id in r.members:
		if r.members[id].watch:continue
		var p=Pawn.new(g,id,spots[units.size()] if r.host else g.base_pos)
		units[id]=p
		if r.coop or count==2:
			add_armband(p.c,TEAM_BLUE if r.coop or id==1 else TEAM_RED)
		if id==r.uid:
			me=p
			g.course.fight.player=p.body
	watching=me==null
	g.cue.position=Vector2(120,140)
	g.cue.size=Vector2(1040,60)
	g.cue.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	g.cue.add_theme_constant_override("outline_size",5)
	g.cue.add_theme_color_override("font_outline_color",g.BG)
	g.hud_card(775,667,491,39)
	status=g.label("",786,676,13,g.accent)
	status.size.x=467
	status.clip_text=true
	status.z_index=3
	exit_panel=[g.panel(393,241,494,279,g.PANEL),g.label("Trận đấu vẫn tiếp tục",428,264,23),g.btn("Tiếp tục",429,315,422,resume,true),g.btn("Về menu" if r.solo else ("Đóng phòng" if r.host else "Rời trận"),429,379,422,g.home),g.btn("Bảng hiệu năng",429,443,422,g.performance_hud.show_options.bind(g.performance_hud.close_options))]
	for item in exit_panel:
		item.z_index=14
		item.visible=false
	g.weapon.visible=false
	g.reticle.visible=false
	if r.host:received=true

func add_armband(character,color: Color):
	var band=g.mesh(character.limbs[1][0],Vector3(0,-.08,0),Vector3(.22,.115,.23),color,false,true)
	band.name="TeamArmband"
	band.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The stripes wrap around the band so the sides remain distinguishable from any angle.
	var stripe_offsets=[0.] if color==TEAM_BLUE else [-.23,.23]
	for offset in stripe_offsets:
		var stripe=g.mesh(band,Vector3(0,offset,0),Vector3(1.02,.12,1.02),Color("f3f7fb"),false,true)
		stripe.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func depart(id):
	if not units.has(id):return
	units[id].c.actor.visible=false
	units.erase(id)

func blur():
	workshop.close()
	keys.clear()
	g.actions.clear()
	g.locked.clear()
	if g.gear.menu:g.gear.show_menu(false)
	menu=true
	for item in exit_panel:item.visible=true
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func resume():
	g.performance_hud.close_options()
	menu=false
	for item in exit_panel:item.visible=false
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func living():
	var ids=[]
	for id in units:
		if units[id].body.hp>0:ids.append(id)
	return ids

func cycle(offset):
	var ids=living()
	if ids.is_empty():
		fly=true
		return
	fly=false
	follow=ids[posmod(ids.find(follow)+offset,ids.size())] if follow in ids else ids[0]

func input(e,code):
	if menu:
		if code==KEY_ESCAPE and e.pressed:
			if is_instance_valid(g.performance_hud.options):g.performance_hud.close_options()
			else:resume()
		return
	if not watching and (waiting or elapsed<0) and code!=KEY_ESCAPE:return
	if not watching and g.room.coop and g.room.drill<0 and workshop.handle(g,e,code):return
	if not watching and g.gear.handle(e,code):return
	if code==KEY_ESCAPE and e.pressed:
		blur()
		return
	if code in [KEY_F7,KEY_F8] and e.pressed:
		if g.radio.shortcut(e):return
	var death_camera=g.death_view
	if death_camera.active and watching:
		var movement=code in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_SHIFT,KEY_C,KEY_SPACE,KEY_V,KEY_Q,KEY_E]
		if e is InputEventMouseMotion or (movement and e.pressed):
			if not is_instance_valid(death_camera.cover):g.cam.global_transform=death_camera.camera.global_transform
			death_camera.stop(g)
			fly=code not in [KEY_V,KEY_Q,KEY_E]
	if e is InputEventMouseMotion and (not watching or fly):
		if not watching and me and me.body.field_dressing and me.body.heal>0.:return
		var delta=e.screen_relative*deg_to_rad(g.mouse_ads_rate() if not watching else g.rate(g.opt("Game"),g.sens))
		g.cam.rotation.y=wrapf(g.cam.rotation.y-delta.x,-PI,PI)
		g.cam.rotation.x=clampf(g.cam.rotation.x+delta.y*(1 if g.opt("Invert Y") else -1),-1.4,1.4)
	if not code:return
	if watching:
		keys[code]=e.pressed
		if e.pressed:
			if code==KEY_V:fly=not fly
			if code in [KEY_Q,KEY_E]:cycle(1 if code==KEY_E else -1)
		return
	if code==g.key(g.PICKUP_KEY) and e.pressed and not e.is_echo():
		action("pickup")
		return
	for i in g.KEYS.size():
		if code!=g.key(i):continue
		if i==10 and me and me.twin and not me.c.blade.active():
			g.actions[i]=false
			g.locked[i]=false
			if e.pressed and not e.is_echo():action("fire_right")
			break
		g.actions[i]=e.pressed
		if e.pressed:
			g.press_action(i)
			if i==14 or (i==10 and g.held(14)):g.lower_scope()
			if i==4:action("jump")
			if i==9:action("fire")
			if i==13 and not e.is_echo():action("treat_press")
			if i==15:action("knife")
			if i==16:action("quick")
		else:
			if i==13:action("treat_release")
		break

func action(cmd,arg=0):
	if not watching and not menu and not waiting and elapsed>=0 and ended=="":controls(cmd,arg)

func controls(cmd="",arg=0):
	var mask=0
	if not menu and not g.gear.menu and not workshop.opened() and not workshop.installing:
		for i in 15:
			if g.raw_held(i):mask|=1<<i
	if not menu and not g.gear.menu and not workshop.opened() and not workshop.installing and g.raw_held(g.PRONE_KEY):mask|=1<<15
	if not menu and not g.gear.menu and not workshop.opened() and not workshop.installing and g.peek_requested():mask|=1<<16
	seq+=1
	var p=["control",g.room.epoch,seq,mask,g.cam.rotation.y,g.cam.rotation.x,cmd,arg,bool(g.opt("Auto reload")),0,me.gun]
	if g.room.coop:
		var pose=int(me.crouch>.25) | int(me.jump>0)<<1 | int(me.travel.remaining>0)<<2
		p.append_array([me.base+Vector3.UP*me.jump,pose,me.noise])
	if g.room.host:receive_input(1,p)
	else:g.room.send(g.room.upstream,p,cmd=="")

func receive_input(id,p):
	if not units.has(id) or ended!="":return
	if p[0]=="loaded":
		loaded[id]=true
		return
	if p[0]!="control" or p.size()!=(14 if g.room.coop else 11) or waiting or elapsed<0:return
	if not p[2] is int or not p[3] is int or p[3]<0 or p[3]>131071:return
	if not p[4] is float or not p[5] is float or not is_finite(p[4]) or not is_finite(p[5]):return
	if not p[6] is String or not p[7] is int or not p[8] is bool:return
	if not p[9] is int or p[9]<0 or p[9]>=g.ZOOMS.size() or not p[10] is int:return
	var pawn=units[id]
	if pawn.body.hp<=0:return
	if g.room.coop:
		# These are reconciliation hints only. Never accept a transform or sound as truth.
		if not p[11] is Vector3 or not p[11].is_finite():return
		if not p[12] is int or p[12]<0 or p[12]>7 or not p[13] is int or p[13]<0 or p[13]>2:return
		if p[2]>pawn.seq:
			pawn.last_report=p[11]
			pawn.reported_pose=p[12]
			pawn.reported_noise=p[13]
	if p[2]>pawn.seq:
		pawn.seq=p[2]
		pawn.keys=p[3]
		pawn.yaw=wrapf(p[4],-PI,PI)
		pawn.pitch=clampf(p[5],-1.4,1.4)
		pawn.auto_load=p[8]
		pawn.stale=0.
	if p[6]!="" and p[2]>pawn.command_seq:
		pawn.command_seq=p[2]
		pawn.command(p[6],p[7])

func emit_sound(id,sound,gun=0,target=0,zone=-1):
	var p=["fx",g.room.epoch,id,sound,gun,target,zone]
	if sound=="shot":p.append(units[id].base)
	g.room.broadcast(p)
	receive_state(p)

func confirm_visual(id,c,zone,gun,points,force,hit):
	if not g.room.host:return
	var data=c.fight.confirmed(c,zone,gun,points,force,hit)
	if points>0:g.radio.combat_audio.hurt(g.cam if id==g.room.uid else c.actor,points,bool(data[6]&4),bool(data[6]&8))
	var packet=["visual_hit",g.room.epoch,id]+data
	if zone==1 and c.fight.enemy.chest_contact.is_finite():packet.append(c.fight.enemy.chest_contact)
	g.room.broadcast(packet)

func receive_visual(p):
	if p.size() not in [11,12] or g.room.host:return
	var c=null
	if p[2]>0 and units.has(p[2]):c=units[p[2]].c
	elif p[2]<0 and g.room.coop:c=g.room.game.actor_for(p[2])
	if not c:return
	var b=c.fight.enemy
	var bits=int(p[10])
	if bits>>18<=c.last_visual:return
	c.last_visual=bits>>18
	b.unpack_visual(bits)
	b.mark_impact(p[3],p[6],c.fight.volumes(c,false),-c.actor.global_basis.x)
	g.show_contact(c,p[3],p[5],p[6],p[7],p[8],p[9])
	if p[3]==1 and p.size()==12 and p[11] is Vector3 and p[11].is_finite():b.chest_contact=p[11]
	g.radio.combat_audio.hurt(g.cam if p[2]==g.room.uid else c.actor,int(p[5]),bool(p[9]&4),bool(p[9]&8))

func record_drop(owner: int,id: int,origin: Vector3,direction: Vector3,rounds: int):
	var row=g.add_loose_weapon(owner,id,origin,direction,rounds)
	if not row.is_empty():g.room.broadcast(["loose",g.room.epoch,true,owner,id,row.point,direction,rounds,origin])

func collect_drop(owner: int,id: int):
	g.remove_loose_weapon(owner,id)
	g.room.broadcast(["loose",g.room.epoch,false,owner,id])

func sync_loose_weapons(peer):
	for key: Vector2i in g.loose_weapons:
		var row=g.loose_weapons[key]
		g.room.send(peer,["loose",g.room.epoch,true,key.x,key.y,row.point,row.direction,row.rounds,row.point])

func apply_loose(p):
	var pawn=units.get(p[3])
	if p[2]:
		g.show_loose_weapon(p[3],p[4],p[5],p[6],p[7],p[8])
		if pawn:pawn.body.missing|=1<<int(p[4])
	else:
		g.remove_loose_weapon(p[3],p[4])
		if pawn:pawn.body.missing&=~(1<<int(p[4]))

func aimed_teammate(medic):
	if not g.room.coop or medic.jump>0. or medic.busy() or medic.body.meds<=0:return null
	var forward=-Basis.from_euler(medic.view()).z
	var nearest=null
	var closest=1.65
	for ally in units.values():
		if ally==medic or ally.body.hp<=0 or (ally.body.hp>=100 and not ally.body.can_rehab_arm()):continue
		var offset=ally.eye()-medic.eye()
		var distance=medic.base.distance_to(ally.base)
		if distance>=closest or absf(medic.base.y-ally.base.y)>.55:continue
		if forward.dot(offset.normalized())<.50 or medic.c.blocked(medic.eye(),ally.eye()):continue
		nearest=ally
		closest=distance
	return nearest

func aid_teammate(medic):
	var nearest=aimed_teammate(medic)
	if not nearest or not medic.body.aid(nearest.body):return false
	emit_sound(nearest.id,"heal")
	return true

func death_visual(source,target,course,amount,contact,zone: int):
	var shooter=g.room.game.actor_for(source) if g.room.coop else (units[source].c if units.has(source) else null)
	if not shooter:return
	var here=units[target].eye() if target>0 and units.has(target) else course.actor.global_position
	var there=shooter.actor.global_position
	var direction: Vector3=contact[1] if contact.size()>1 else (here-there).normalized()
	var force=clampf(float(amount)/90.,.18,1.)
	var packet=["death_visual",g.room.epoch,target,there,here,direction,force,zone,contact[0] if contact.size() else here]
	g.room.broadcast(packet)
	receive_state(packet)

func receive_state(p):
	if p[0]=="death_visual":
		if p.size()!=9:return
		var victim=g.room.game.actor_for(p[2]) if g.room.coop else (units[p[2]].c if units.has(p[2]) else null)
		if victim:victim.set_death_impulse(p[5],p[6],p[7],p[8])
		if p[2]==g.room.uid:g.death_view.begin(g,victim,p[3],p[4],p[5],p[6],false)
		return
	if p[0]=="ballistic_visual":
		if not g.room.host and p.size()==6 and p[3] is PackedVector3Array:
			for direction in p[3]:g.bullets.paint_shot(g,p[2],direction,p[4],p[5])
		return
	if p[0]=="surface_visual":
		if not g.room.host and p.size()==5:g.bullets.paint_impact(g,p[2],p[3],p[4])
		return
	if p[0]=="confirmed":
		if me and me.id==p[2]:
			g.hit_mark=.14
			g.reticle.queue_redraw()
		return
	if p[0]=="loose":
		apply_loose(p)
		return
	if p[0]=="visual_hit":
		receive_visual(p)
		return
	if p[0]=="state":
		if p[6]<=last_tick:return
		last_tick=p[6]
		waiting=p[2]
		elapsed=p[3]
		ended=p[4]
		for row in p[5]:
			if not row is PackedFloat32Array or row.size() not in [44,49] or not units.has(int(row[0])):continue
			var u=units[int(row[0])]
			u.apply(row)
			if not received and u==me:g.cam.rotation=me.view()
		received=true
		return
	if not units.has(p[2]):return
	var pawn=units[p[2]]
	if p[3]=="land":
		preload("res://fall.gd").sound(g.cam if me==pawn else pawn.c.actor,g.radio,clampi(p[4],0,2))
		return
	if p[3]!="shot":

		g.radio.foley(g.cam if me==pawn else pawn.c.actor,p[3],.89)
		return
	if p.size()==8 and p[7] is Vector3:g.casings.drop(p[7])
	pawn.c.actor_flash=.065
	if me==pawn:
		g.radio.note_noise("shot")
		g.shoot_fx()
		if p[4]==5 and g.opt("Recoil"):g.cam.rotation.x=minf(1.4,g.cam.rotation.x+.074)
		if p[5]:
			g.radio.play("head" if p[6]==0 else "hit")
			g.hit_mark=.14
			g.reticle.queue_redraw()
	else:g.radio.shot(p[4],pawn.eye())


func frame():
	var state=[]
	for u in units.values():state.append(u.snapshot())
	host_tick+=1
	return ["state",g.room.epoch,waiting,elapsed,ended,state,host_tick]

func server(dt):
	if ended!="":
		delay-=dt
		if delay<=0:g.room.finish(ended)
		return
	if waiting:
		waiting_time+=dt
		waiting=false
		for id in units:
			if not loaded.has(id):waiting=true
		if waiting_time>25.:ended="Có người chưa tải xong. Thử lại."
		if waiting:return
	elapsed+=dt
	if elapsed<0:return
	if g.room.coop:update_rescue()
	for u in units.values():u.simulate(dt)
	if g.room.coop:move_rescues(dt)
	for u in units.values():u.pose(dt)
	g.elapsed=elapsed
	g.bullets.tick(g,dt)
	resolve_combat(dt)

func update_rescue():
	for pawn in units.values():pawn.dragged=false
	for medic in units.values():
		var patient=medic.drag_target
		medic.drag_target=null
		if not medic.down(13) or not medic.down(1) or not medic.body.can_attack() or medic.body.disabled_legs() or medic.jump>0.:
			continue
		if not rescue_pair_valid(medic,patient):
			patient=null
			for ally in units.values():
				if rescue_pair_valid(medic,ally):
					patient=ally
					break
		if patient:
			medic.body.treatment_hold=-1.
			medic.drag_target=patient
			patient.dragged=true

func rescue_pair_valid(medic,patient):
	if not patient or medic==patient or patient.dragged or patient.body.hp<=0 or patient.jump>0.:return false
	if not (patient.body.disabled_legs() or patient.body.unarmed()):return false
	return absf(medic.base.y-patient.base.y)<.28 and medic.base.distance_to(patient.base)<1.52 and not medic.c.blocked(medic.eye(),patient.eye())

func move_rescues(dt):
	for medic in units.values():
		var patient=medic.drag_target
		if not patient:continue
		var towards=medic.base-patient.base
		if towards.length()<.75:continue
		var goal=patient.base.move_toward(medic.base,dt*1.1)
		if g.terrain:
			goal.y=g.ground_y(goal)
			if absf(goal.y-patient.base.y)>.22 or not g.terrain.clear_body(goal,.42):continue
		else:goal=patient.c.slide(patient.base,goal,.40)
		var safe=g.actor_motion(patient.base,goal,1.65-patient.crouch,patient.c)
		if safe.is_equal_approx(goal):patient.base=goal

func resolve_combat(_dt):
	for u in units.values():u.shoot(units.values())
	var ids=living()
	if ids.size()<=1 or elapsed>=g.room.duration:
		ended="Hòa • Hết giờ" if ids.size()!=1 else g.room.members[ids[0]].name+" thắng"
		delay=4.
		g.room.broadcast(frame())

func fly_axis(positive,negative):
	return int(keys.get(positive,false))-int(keys.get(negative,false))

func spectator(dt):
	if is_instance_valid(g.climb_arms):g.climb_arms.hide()
	g.stop_dressing_view()
	if is_instance_valid(g.radio.noise_label):g.radio.noise_label.visible=false
	if g.blade.active() or g.travel.remaining>0:g.reset_motion()
	if not watching:
		watching=true
		g.actions.clear()
		g.locked.clear()
		if g.gear.menu:g.gear.show_menu(false)
		g.lower_scope()
	if follow not in living() and not fly:cycle(1)
	g.weapon.visible=false
	g.reticle.visible=false
	g.gear.tipline.text="Q / E   Đổi người     •     V   Chuyển góc nhìn"
	g.gear.bar.size.x=0
	if fly:
		g.cam.rotation.z=0
		g.cam.fov=g.hip_fov()
		var dir=g.cam.basis*Vector3(fly_axis(KEY_D,KEY_A),0,fly_axis(KEY_S,KEY_W))
		dir.y+=fly_axis(KEY_SPACE,KEY_C)
		g.cam.position+=dir.normalized()*dt*(17. if keys.get(KEY_SHIFT,false) else 6.)
		g.gear.title.text="QUAN SÁT    /    Bay tự do"
		status.text="WASD   Bay     •     Space / C   Lên / xuống     •     Shift   Tăng tốc"
	else:
		var u=units[follow]
		u.c.actor.visible=false
		g.cam.position=u.c.actor.position if elapsed<0 else u.eye()
		g.cam.rotation=u.view()
		g.cam.fov=rad_to_deg(2.*atan(tan(deg_to_rad(g.hip_fov())*.5)/g.ZOOMS[u.scope])) if u.ads else g.hip_fov()
		g.gear.title.text="THEO DÕI    /    "+g.room.members[follow].name
		status.text="%d HP    •    %s    •    %d viên    •    %d hạ gục"%[u.body.hp,g.GUNS[u.gun],u.clip[u.gun],u.kills]

func first_person(dt):
	if not me.climb_pose.is_empty() and int(me.climb_pose[0])==g.Vault.LADDER:
		g.cam.rotation.y=lerp_angle(g.cam.rotation.y,me.climb_pose[4],1.-exp(-dt*9.))
	g.cam.position=me.eye()
	g.cam.rotation.z=me.view().z+me.fall.shake()
	if me.fall.remaining>0.:g.cam.position.y=maxf(me.base.y+1.03,g.cam.position.y-me.fall.dip())
	g.base_pos=me.base
	g.jump_y=me.jump
	g.climb_weight=me.climb_weight
	if me.climb_weight>0:g.radio.last_walk=me.base
	g.crouch=me.crouch
	if g.terrain and g.held(14) and me.jump<=0 and g.terrain.forced_low(me.base):g.cue.text="Trần thấp"
	elif g.cue.text=="Trần thấp":g.cue.text=""
	g.travel.remaining=me.travel.remaining
	g.blade.drawn=me.c.blade.drawn
	g.blade.time=me.c.blade.time
	g.lean=me.lean
	g.sprinting=me.fast
	g.run_phase=me.stride
	var gear=g.gear
	if not me.kit.is_empty():workshop.sync(g,me)
	elif g.active_weapon!=me.gun:gear.equip(me.gun)
	gear.ammo=me.clip
	gear.loading=0. if me.twin else me.reload_time
	gear.changing=me.swap_time
	gear.target=me.target if me.swap_time>0 else -1
	gear.duration=gear.CHANGE[me.target]
	gear.refresh()
	g.zoomed=not workshop.opened() and not workshop.installing and not me.twin and not g.blade.active() and me.travel.remaining<=0 and g.held(10) and not me.busy() and not g.held(14) and not me.fast
	if g.held(14):g.lower_scope()
	g.pose_weapon(dt)
	me.c.fight.pose_player(me.body,dt)
	if not me.kit.is_empty():workshop.pose(g,me,dt)
	g.update_impact_view(dt,me.body)
	g.reticle.visible=not g.show_climb_arms(me.climb_pose,me.base+Vector3.UP*me.jump,me.body.hp>0)
	var offset=me.c.fight.run_sway(me.stride) if me.fast else Vector2.ZERO
	g.reticle.position=Vector2(640,360)+offset*(640./tan(deg_to_rad(g.cam.fov)*.5))
	var b=me.body
	var note=(("Băng bó" if b.field_dressing else "Tiêm nhanh")+"  %.1f s"%b.heal) if b.heal>0 else ("Hai tay bị thương" if b.unarmed() else ("Chỉ dùng P9" if b.backup else ("Chấn thương chân" if b.limp() else "")))
	if g.raw_held(13) and b.dressing_leg() and b.heal<=0. and (not g.raw_held(5) or me.crouch<.56 or g.Prone.from_depth(me.crouch)>.08):
		note="[%s] Ngồi xuống để băng chân"%g.key_label(g.key(5))
	elif b.missing and g.pickup_slot(me.id,me.base,me.eye(),b,me.c)>=0:note="[%s] Nhặt súng đã rơi"%g.key_label(g.key(g.PICKUP_KEY))
	elif aimed_teammate(me):note="[%s] Tiêm cho đồng đội"%g.key_label(g.key(13))
	elif b.disabled_legs() and b.heal<=0. and not b.unarmed():note="Chân bị liệt • Chỉ có thể bò"
	if note=="" and g.terrain and not g.terrain.ladders.is_empty() and not me.climb and me.jump<=.01:
		var access=g.terrain.ladder_at(me.base,-g.cam.global_basis.z)
		if not access.is_empty():note="[%s] %s thang"%[g.key_label(g.key(4)),"Leo" if access[1]>0 else "Xuống"]
	status.text="%d HP  •  %d ống [%s]  •  %d hạ gục  %s"%[b.hp,b.meds,g.key_label(g.key(13)),me.kills,note]

func send_snapshot():
	g.room.broadcast(frame(),true)

func tick(dt):
	dt=minf(dt,.1)
	next_send-=dt
	if me and not watching and not waiting and elapsed>=0 and ended=="" and (g.room.host or next_send<=0):controls()
	if g.room.host:
		server(dt)
		if not g.room.game:return
		if next_send<=0:send_snapshot()
	if next_send<=0:next_send=1./30.
	g.elapsed=elapsed
	g.clock=maxf(0.,g.room.duration-maxf(0.,elapsed))
	g.cue.text=ended if ended!="" else ("Đang tải sân…" if waiting or not received else (str(ceili(-elapsed)) if elapsed<0 else ""))
	if not received:return
	if not g.room.host:g.bullets.recorded_tick(g,dt)
	g.casings.tick(dt)
	var entering=elapsed<0
	var t=clampf(1.+elapsed/3.,0.,1.)
	for u in units.values():
		if not g.room.host or elapsed<0:u.pose(dt)
		u.c.actor.visible=u!=me and u.body.hp>0
		if u.body.hp<=0:u.show_death(dt)
		if entering:
			u.c.actor.position+=u.entry_offset(t)
		elif u.entry and not u.entry.done:u.entry.sample(1.)
	if not me or me.body.hp<=0:
		if g.death_view.active:g.death_view.seen_network_down=true
		workshop.close()
		spectator(dt)
		if me and me.body.fell:g.cue.text="Rơi từ độ cao"
	elif entering:
		g.cam.position=me.eye()+me.entry_offset(t)
		g.cam.rotation=me.view()
		g.weapon.visible=false
		g.reticle.visible=false
	else:
		if g.death_view.seen_network_down:g.death_view.stop(g)
		first_person(dt)
	if g.room.solo:return
	g.hud.text="ONLINE     /     %02d s      •      %d còn sống      •      Esc   Tùy chọn"%[ceili(g.clock),living().size()]
