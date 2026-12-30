extends RefCounted
# One proxy per participant. Only the host runs simulate / command.
var g
var id
var c
var body
var death_clock=0.
var entry
var base=Vector3.ZERO
var dest=Vector3.ZERO
var render_motion=preload("res://net_motion.gd").new()
var camera_base=Vector3.ZERO
var camera_height=0.
var camera_ready=false
var remote_eye_offset=Vector3.ZERO
var remote_yaw=0.
var remote_roll=0.
var remote_pose_ready=false
var yaw=0.
var pitch=0.
var lean=Vector2.ZERO
var crouch=0.
var prone=preload("res://prone.gd").new()
var jump=0.
var climb
var climb_weight=0.
var climb_pose=PackedFloat32Array()
const Vault=preload("res://vault.gd")
var run_up=Vault.RunUp.new()
var pending_jump=0.
var vy=0.
var fall=preload("res://fall.gd").new()
const Travel=preload("res://stealth.gd")
var travel=Travel.new()
var velocity=Vector3.ZERO
var move_speed=0.
var quick=false
var fast=false
var ads=false
var gun=2
var scope=0
var clip
var kit=[]
var slot=1
var next_slot=1
var fittings=[0,0,0,0,0,0]
var parts=Vector3i.ZERO
var twin=false
var wheel=false
var off_clip=0
var off_cooldown=0.
var trigger_right=false
var pistol_reload_mask=0

func pistol_rounds(side: int) -> int:
	return clip[0] if side==0 else off_clip

func pistol_reload_phase(side: int) -> float:
	if reload_time<=0. or not (pistol_reload_mask&(1<<side)):return 0.
	var seconds=g.gear.SECS[0]
	var two=pistol_reload_mask==3
	var count=2 if two else 1
	return clampf(count-reload_time/seconds-(side if two else 0),0.,1.)

func cancel_reload():
	reload_time=0.
	pistol_reload_mask=0

func capacity(index):
	if index!=0 or kit.is_empty():return g.gear.CAP[index]
	return 6 if wheel else 15

func sync_parts():
	if kit.is_empty():return
	parts=g.room.ARM.decode(fittings[gun])
	twin=gun==0 and kit.count(kit[0])==2 and not body.backup and not body.unarmed() and not body.left
	scope=0

func slot_for(index):
	return 0 if index==0 else kit.find(index)

var reload_time=0.
var swap_time=0.
var target=2
var cooldown=0.
var keys=0
var stale=0.
var stride=0.
var steps=0.
var kills=0
var last_pos
var synced=false
var trigger=false
var auto_load=true
var seq=-1
var command_seq=-1
var noise=0
var noise_time=0.
var last_report=Vector3.ZERO
var reported_pose=0
var reported_noise=0

func _init(owner,number,pos):
	g=owner
	id=number
	c=g.DuelCourse.new(g,g.course,g.make_actor())
	c.phase=c.Phase.AIM
	body=c.fight.enemy
	body.dress(g.room.members.get(id,{}).get("skin",0))
	clip=g.gear.CAP.duplicate()
	if g.room.coop and g.room.drill<0:
		kit=g.room.members[number].get("kit",[0,2,5]).duplicate()
		fittings=g.room.members[number].get("parts",fittings).duplicate()
		wheel=kit[0]==6
		gun=kit[1]%6
		target=gun
		clip[0]=capacity(0)
		if kit.count(kit[0])==2:off_clip=capacity(0)
		sync_parts()
	base=pos
	last_pos=pos
	dest=pos
	var mid=g.custom.bounds.get_center() if g.custom else Vector2(0,-15)
	var d=Vector3(mid.x,0,mid.y)-pos
	yaw=g.cam.rotation.y if id==1 else atan2(-d.x,-d.z)
	var forward=Vector3.FORWARD.rotated(Vector3.UP,g.cam.rotation.y)
	if absf((pos-g.base_pos).dot(forward))<.5:yaw=g.cam.rotation.y
	for gate in g.course.doors:
		if pos.distance_to(gate.position+gate.basis.z*2.3)<.1:
			yaw=gate.rotation.y+PI
			break
	c.actor.visible=false

func eye():
	return eye_at(base,jump,crouch,yaw)

func eye_at(at: Vector3,lift: float,lower: float,heading: float):
	var shift=Vector3(lean.x*.67,1.65+lift-lower+g.Prone.EYE_LEAN_HEIGHT*lean.y,0).rotated(Vector3.UP,heading)
	if g.terrain:return g.terrain.eye_position(at,lift,lower,shift-Vector3.UP*(1.65+lift-lower))
	return c.slide(at,at+shift,.20)

func client_eye(dt: float):
	var heading: float=g.cam.rotation.y
	var height=jump-crouch
	if not camera_ready or camera_base.distance_squared_to(base)>4.:
		camera_base=base
		camera_height=height
		camera_ready=true
	else:
		camera_base=camera_base.lerp(base,1.-exp(-dt*28.))
		camera_height=lerpf(camera_height,height,1.-exp(-dt*26.))
	return eye_at(camera_base,maxf(0.,camera_height),maxf(0.,-camera_height),heading)

func view():
	return Vector3(pitch,yaw,-.078*climb_weight-lean.x*.19-.12*travel.remaining/travel.SLIDE-.16*body.fold())

func busy():
	return climb!=null or climb_weight>0. or body.busy() or swap_time>0. or reload_time>0.

func down(i):
	return (keys & (1<<i))!=0

func wants_low():
	return Travel.wants_low(down(5),down(14),g.terrain,base+Vector3.UP*jump)

func command(cmd,arg):
	if climb:return
	if body.hp<=0:return
	if cmd=="fit" and not kit.is_empty():
		if not busy() and body.can_attack() and not body.lost_gun(gun) and arg>=0 and (arg>>8)==gun and g.room.ARM.legal(arg&255):
			fittings[gun]=arg&255
			sync_parts()
		return
	if cmd=="slot" and not kit.is_empty():
		if arg<0 or arg>=3:return
		if kit[arg]%6==gun and not busy():slot=arg
		cmd="gun"
		arg=kit[arg]%6
	if cmd=="gun" and not kit.is_empty() and arg!=0 and arg not in kit:return
	if cmd=="fire":trigger=true
	if cmd=="fire_right" and twin:trigger_right=true
	if cmd=="jump" and can_jump():
		var direction=Vector3.FORWARD.rotated(Vector3.UP,yaw)
		if start_climb(direction):return
		if g.terrain and down(14) and down(0) and Vault.run_ledge_ahead(g.terrain,base,direction):
			pending_jump=Vault.INPUT_BUFFER
			return
		regular_jump()
	if cmd in ["knife","quick"] and body.can_attack() and c.blade.time<=0:
		if cmd=="quick" and cooldown>0:return
		cancel_reload()
		swap_time=0.
		if cmd=="knife":c.blade.drawn=not c.blade.drawn
		else:quick=true
		return
	if cmd=="gun" and arg>=0 and arg<g.GUNS.size():c.blade.drawn=false
	if c.blade.active() and cmd=="reload":return
	if cmd=="treat_press":
		if not climb and climb_weight<=0.:body.press_treatment()
		return
	if cmd=="treat_release":
		if drag_target:
			drag_target=null
			body.treatment_hold=-1.
			return
		if body.release_treatment() and not busy():
			if g.room.game.aid_teammate(self):return
			if body.start_treatment(false,false,true):g.room.game.emit_sound(id,"wrap")
		return
	if busy():return
	if cmd=="pickup":
		var dropped_slot=g.pickup_slot(id,base,eye(),body,c)
		if dropped_slot>=0:
			clip[dropped_slot]=g.loose_weapons[Vector2i(id,dropped_slot)].rounds
			g.room.game.collect_drop(id,dropped_slot)
			body.missing&=~(1<<dropped_slot)
			if body.saved==dropped_slot:body.saved=-1
			gun=dropped_slot
			if not kit.is_empty():self.slot=slot_for(gun)
			sync_parts()
			g.room.game.emit_sound(id,"switch")
		return
	if cmd=="heal" and body.start_treatment(false,false,true):
		g.room.game.emit_sound(id,"wrap")
	if not body.can_attack():return
	if cmd=="gun" and not body.backup and arg>=0 and arg<g.GUNS.size() and gun!=arg and not body.lost_gun(arg):
		target=arg
		if not kit.is_empty():next_slot=slot_for(arg)
		swap_time=g.gear.CHANGE[arg]
		g.room.game.emit_sound(id,"switch")
	if cmd=="reload" and not body.lost_gun(gun):
		if twin:
			pistol_reload_mask=int(clip[0]<capacity(0))|int(off_clip<capacity(0))<<1
			if not pistol_reload_mask:return
			reload_time=g.gear.SECS[0]*(2 if pistol_reload_mask==3 else 1)
		elif clip[gun]<capacity(gun):
			reload_time=g.gear.SECS[gun]
		else:return
		g.room.game.emit_sound(id,"out")

func can_jump() -> bool:
	return prone.weight<=.02 and jump<=0. and not body.busy() and vy<=0. and not body.limp() and travel.remaining<=0.

func regular_jump():
	pending_jump=0.
	travel.quiet_jump=wants_low()
	vy=5.6

func start_climb(direction: Vector3) -> bool:
	if not g.terrain or not g.custom or busy() or c.blade.time>0.:return false
	climb=g.terrain.try_climb(g.custom.bounds,base,direction,run_up.speed(direction) if down(14) else 0.)
	if climb and climb.style and (body.arm_disabled(2) or body.arm_disabled(3)):climb=null
	if not climb:return false
	pending_jump=0.
	keys&=~(1<<15)
	climb_pose=climb.pose_data()
	run_up.remaining=0.
	lean=Vector2.ZERO
	fast=false
	ads=false
	vy=0.
	quick=false
	trigger=false
	trigger_right=false
	g.room.game.emit_sound(id,"swing")
	return true

func step_jump_buffer(dt: float):
	if pending_jump<=0.:return
	if not can_jump():
		pending_jump=0.
		return
	var direction=Vector3.FORWARD.rotated(Vector3.UP,yaw)
	pending_jump=maxf(0.,pending_jump-dt)
	if down(14) and down(0):
		if start_climb(direction):return
		if pending_jump>0.:return
	regular_jump()

var drag_target
var dragged=false

func simulate(dt):
	fall.tick(dt)
	if body.hp<=0 or climb:move_speed=0.
	if body.hp<=0:
		climb=null
		climb_pose=PackedFloat32Array()
		climb_weight=0.
		return
	noise_time=maxf(0.,noise_time-dt)
	if noise_time<=0:noise=0
	c.blade.step(dt)
	stale+=dt
	if stale>.38:
		keys=0
		body.release_treatment()
	if body.drop>0:
		c.blade.drawn=false
		cancel_reload()
		swap_time=0.
		if body.saved<0:body.saved=gun
	if body.drop_pending:
		body.drop_pending=false
		body.missing|=1<<gun
		var direction=-Basis.from_euler(view()).z
		g.room.game.record_drop(id,gun,eye(),direction,clip[gun])
		g.room.game.emit_sound(id,"drop",gun)
	var grounded=not climb and climb_weight<=0. and jump<=0. and vy<=0. and travel.remaining<=0.
	var seated=grounded and not down(14) and ((down(5) and crouch>=.56 and prone.weight<=.08) or (prone.weight>=.80 and not down(5)))
	if not drag_target and body.update_treatment(dt,grounded,seated):
		cancel_reload()
		swap_time=0.
		c.blade.drawn=false
		g.room.game.emit_sound(id,"wrap")
	if body.step(dt):

		g.room.game.emit_sound(id,"heal")
	if body.backup and not body.lost_gun(0):gun=0
	cooldown=maxf(0.,cooldown-dt)
	off_cooldown=maxf(0.,off_cooldown-dt)
	if swap_time>0:
		swap_time=maxf(0.,swap_time-dt)
		if swap_time<=0:
			gun=target
			slot=next_slot
	if not kit.is_empty():
		if body.backup:slot=0
		sync_parts()
	if pistol_reload_mask and not twin:cancel_reload()
	if reload_time>0.:
		var previous=reload_time
		reload_time=maxf(0.,reload_time-dt)
		var seconds=g.gear.SECS[gun]
		var second=pistol_reload_mask==3
		for offset in [0.,seconds] if second else [0.]:
			for fraction in [.32,.15]:
				var mark=offset+seconds*fraction
				if previous>mark and reload_time<=mark:g.room.game.emit_sound(id,"seat" if fraction>.2 else "rack")
		if second and previous>seconds and reload_time<=seconds:
			clip[0]=capacity(0)
			g.room.game.emit_sound(id,"out")
		if reload_time<=0.:
			if not pistol_reload_mask or pistol_reload_mask&1:clip[gun]=capacity(gun)
			if pistol_reload_mask&2:off_clip=capacity(0)
			pistol_reload_mask=0
	step_jump_buffer(dt)
	if climb:
		fall.fall_peak_y=-INF
		var previous=climb.elapsed
		var feet=climb.advance(dt)
		var destination=climb.settle(g.terrain) if climb.progress()>=1. else feet
		if not g.actor_motion(base+Vector3.UP*jump,destination,1.20,c).is_equal_approx(destination):
			climb.elapsed=previous
			return
		base=climb.support(g.terrain,feet)
		jump=maxf(0.,feet.y-base.y)
		climb_weight=climb.weight()
		climb_pose=climb.pose_data()
		crouch=.44*climb_weight
		velocity=Vector3.ZERO
		if climb.progress()>=1.:
			base=climb.settle(g.terrain)
			jump=0.
			crouch=0.
			climb=null
			climb_pose=PackedFloat32Array()
			climb_weight=0.
			if not down(5):g.room.game.emit_sound(id,"land")
		return
	if clip[gun]==0 and (not twin or off_clip==0) and auto_load and cooldown<=0:command("reload",0)
	var axes=Vector2(int(down(3))-int(down(2)),int(down(0))-int(down(1))).normalized()
	var low=wants_low()
	var medical_seat=body.requests_treatment_seat() and down(5) and not down(14) and not dragged
	var staying_down=body.field_dressing and prone.weight>=.80 and not down(14)
	var forced=dragged or ((staying_down or body.disabled_legs()) and not medical_seat)
	var lying=down(15) and not medical_seat
	prone.update(dt,lying,false,down(14) or medical_seat,grounded,forced)
	if medical_seat:axes=Vector2.ZERO
	var crawling=prone.weight>.02
	var free_lean=down(8) and not down(14) and not crawling
	var tilt=axes if free_lean else Vector2(int(down(7))-int(down(6)),0)
	if low:tilt.y=g.Prone.peek_depth(float(down(16))) if not medical_seat else 0.
	if crawling:tilt=Vector2.ZERO
	if free_lean:axes=Vector2.ZERO
	lean=lean.move_toward(tilt,dt*6.)
	if travel.step(dt,down(5) and not crawling,velocity,jump<=0 and vy<=0,not body.limp() and not body.busy()):
		g.room.game.emit_sound(id,"skid")
	var sliding=not travel.slide_motion.is_zero_approx()
	crouch=move_toward(crouch,maxf(.86*body.fold(),.78 if sliding else (.62 if low else 0.)),dt*7.)
	if crawling:crouch=maxf(crouch,lerpf(.62,g.Prone.DEPTH,prone.weight))
	var airborne=jump>0 or vy>0
	if not g.terrain and airborne:
		var state=fall.step(jump,vy,0.,INF,dt)
		jump=state[0]
		vy=state[1]
		if state[2] and travel.landed(low):g.room.game.emit_sound(id,"land")
	fast=not sliding and not crawling and down(14) and axes!=Vector2.ZERO and not low and not body.busy()
	ads=not twin and not sliding and not c.blade.active() and down(10) and not down(14) and not busy()
	var limit=c.fight.walk_speed(body,fast)
	var speed=limit*(.5 if low else 1.)
	if Travel.integrated:
		if sliding:move_speed=travel.slide_speed
		elif axes==Vector2.ZERO or dragged:move_speed=0.
		else:
			speed=Travel.stride(move_speed,limit,dt)/maxf(dt,.000001)*(.5 if low else 1.)
			move_speed=c.fight.accelerate(move_speed,limit,dt)
	if crawling:speed=prone.crawl_stride(dt,axes!=Vector2.ZERO,body.speed_scale(),ads or body.field_dressing)
	if drag_target:speed=minf(speed,1.10)
	var goal=base+Vector3(axes.x,0,-axes.y).rotated(Vector3.UP,yaw)*speed*dt
	if dragged or (crawling and (ads or body.field_dressing)):goal=base
	if sliding:goal=base+travel.slide_motion
	goal=fall.steer(base,goal,velocity,airborne,dt)
	var bounds=g.custom.bounds.grow(-.46) if g.custom else Rect2(-19.4,-36.4,38.8,42.1)
	goal.x=clampf(goal.x,bounds.position.x,bounds.end.x)
	goal.z=clampf(goal.z,bounds.position.y,bounds.end.y)
	var before=base
	var feet=base+Vector3.UP*jump
	var height=1.65-crouch
	goal=g.actor_motion(feet,goal+Vector3.UP*jump,height,c)-Vector3.UP*jump
	if g.terrain:
		var peak=fall.fall_peak_y
		var state=g.terrain.advance(base,jump,vy,crouch,goal,dt,fall)
		var moved=state[0]+Vector3.UP*state[1]
		if not g.actor_motion(feet,moved,height,c).is_equal_approx(moved):
			fall.fall_peak_y=peak
			state=g.terrain.advance(base,jump,vy,crouch,base,dt,fall)
		base=state[0]
		jump=state[1]
		vy=state[2]
		crouch=state[3]
		if jump<=0 and g.terrain.forced_low(base):
			fast=false
			low=true
		if state[4]:
			if travel.landed(low) or fall.tier>0:g.room.game.emit_sound(id,"land",fall.tier)
			fall.apply(body,low,false)
			if body.hp<=0:
				keys=0
				trigger=false
				trigger_right=false
				quick=false
				return
	else:
		var safe=c.slide(base,goal,.40)
		if g.actor_motion(feet,safe+Vector3.UP*jump,height,c).is_equal_approx(safe+Vector3.UP*jump):base=safe
	if sliding:travel.stop_if_blocked(before,base)
	if g.casings.crossed(id,before,base,jump<=0 and (sliding or fast)):g.room.game.emit_sound(id,"casing")
	velocity=(base-before)/maxf(.0001,dt)
	run_up.tick(velocity,fast,dt)
	velocity.y=0.
	stride=fmod(stride+before.distance_to(base)*2.48,TAU)
	if g.room.coop and jump<=0 and not sliding:
		if fast and velocity.length_squared()>.0001:
			noise=2
			noise_time=.48
		steps+=velocity.length()*dt
		if steps>=(1.27 if fast else .92):
			steps=0.
			g.room.game.emit_sound(id,"sprint" if fast else ("sneak" if crouch>.25 else "step"))

func shoot(others):
	var melee=quick or c.blade.drawn
	var request=quick or trigger or (not melee and down(9) and gun in [1,2])
	var right=trigger_right
	trigger_right=false
	trigger=false
	quick=false
	if twin and not melee:
		if busy() or not body.can_attack() or body.lost_gun(gun):return
		if right:fire_pistol(0)
		if request:fire_pistol(1)
		return
	if not request or busy() or not body.can_attack() or cooldown>0:return
	if not melee and body.lost_gun(gun):return
	body.mark_combat()
	if melee:
		c.blade.attack()
		cooldown=.63
		g.room.game.emit_sound(id,"swing")
	else:
		if clip[gun]<=0:return
		clip[gun]-=1
		cooldown=(.37 if wheel else .23) if gun==0 else g.INTERVAL[gun]
	var o=eye()
	var angles=view()
	if fast and not melee:
		var err=c.fight.run_error(stride)
		angles+=Vector3(-err.y,-err.x,0)
	var dir=-Basis.from_euler(angles).z
	if g.room.coop:
		g.room.game.attack(id,gun,o,dir,melee)
		return
	if not melee:
		g.room.game.emit_sound(id,"shot",gun)
		g.bullets.fire(g,id,gun,o,dir,g.gear.pattern(dir) if gun==5 else [dir])
		return
	var best=INF
	var victim=null
	var zone=-1
	for unit in others:
		if unit==self or unit.body.hp<=0:continue
		var hit=unit.c.fight.ray(unit.c,false,o,dir) if melee else unit.c.fight.bullet(unit.c,false,o,dir,gun)
		if hit[1]<best:
			best=hit[1]
			victim=unit
			zone=hit[0]
	if victim:
		if melee and best>c.blade.REACH:return
		var back=dir.dot(victim.c.actor.global_basis.z)>.45
		var dealt=victim.body.hurt(zone,gun,c.blade.power(zone,best,back) if melee else 0)
		var hit=g.Flight.hit(o,dir,-1 if melee else gun,best)
		g.room.game.confirm_visual(victim.id,victim.c,zone,-1 if melee else gun,dealt,0,hit)
		if victim.body.hp<=0:g.room.game.death_visual(id,victim.id,victim.c,dealt,hit,zone)
		if melee:g.room.game.emit_sound(victim.id,"slash")
		if victim.body.hp==0:kills+=1
	if not melee:g.room.game.emit_sound(id,"shot",gun,victim.id if victim else 0,zone)

func fire_pistol(side: int):
	if pistol_rounds(side)<=0 or (cooldown if side==0 else off_cooldown)>0.:return
	var delay=.37 if wheel else .23
	if side==0:
		clip[0]-=1
		cooldown=delay
	else:
		off_clip-=1
		off_cooldown=delay
	body.mark_combat()
	var angles=view()
	if fast:
		var err=c.fight.run_error(stride)
		angles+=Vector3(-err.y,-err.x,0)
	var aim=Basis.from_euler(angles)
	var origin=eye()
	var offset=origin+aim.x*(.105 if side==0 else -.105)
	g.room.game.attack(id,0,origin if c.blocked(origin,offset) else offset,-aim.z,false,side)

func rejoin_practice(point: Vector3):
	c.reset_death_pose()
	for node in c.actor.find_children("*","MeshInstance3D",true,false):
		if node.has_meta("combat_wound"):node.queue_free()
	var skin_id=body.skin
	var previous_version=body.version
	for weapon_id in g.gear.CAP.size():
		if body.lost_gun(weapon_id):g.room.game.collect_drop(id,weapon_id)
	body=c.fight.Fighter.new()
	body.dress(skin_id)
	body.version=previous_version
	c.fight.enemy=body
	if id==g.room.uid:g.course.fight.player=body
	c.last_visual=previous_version
	c.mask_classic_parts()
	base=point
	move_speed=0.
	dest=point
	last_pos=point
	jump=0.
	vy=0.
	crouch=0.
	lean=Vector2.ZERO
	velocity=Vector3.ZERO
	prone.reset()
	fall=preload("res://fall.gd").new()
	travel=Travel.new()
	c.blade.drawn=false
	c.blade.time=0.
	cooldown=0.
	keys=0
	reload_time=0.
	swap_time=0.
	climb=null
	climb_weight=0.
	death_clock=0.
	clip=g.gear.CAP.duplicate()

func entry_offset(t):
	if not entry:
		entry=g.Travel.Entry.new(g,g.room.game.home_gate if g.room.coop else base,yaw)
	if g.room.coop:
		var shift=base-entry.end
		return entry.sample(t)+shift*lerpf(.32,1.,smoothstep(.58,1.,t))-base
	return entry.sample(t)-base

func show_death(dt):
	if death_clock==0.:
		c.age=0.
		c.begin_fall()
	death_clock+=dt
	c.actor.visible=death_clock<[2.,4.,7.][g.visual("Debris")]
	if not c.settled:
		c.age=death_clock
		c.pose_fall()

func pose(dt):
	if body.hp<=0:
		c.actor.visible=false
		return
	if not g.room.host:
		if g.room.coop and not render_motion.times.is_empty():
			var local: bool=id==g.room.uid
			var running: bool=local and (g.raw_held(0) or g.raw_held(1) or g.raw_held(2) or g.raw_held(3))
			var predict: bool=running and jump<=.01 and climb_weight<=.01 and not busy() and travel.remaining<=0.
			var next=render_motion.sample(dt,.035,.055 if predict else 0.) if local else render_motion.sample_remote(dt,climb_weight<=.01 and jump<=.01 and travel.remaining<=0.,c,dest.y,maxf(.38,1.65-crouch),climb_weight>.01)
			if predict and render_motion.cursor>render_motion.times.back():
				next.y=dest.y
				next=c.slide(dest,next,.42)
				next=g.actor_motion(dest,next,1.65-crouch,c)
			base=next
		else:base=base.lerp(dest,1.-exp(-dt*38.))
	var motion=base-last_pos
	if g.room.game.elapsed<0.:
		var k=smoothstep(.29,1.,1.+g.room.game.elapsed/3.)
		motion=Vector3.FORWARD.rotated(Vector3.UP,yaw)*sin(k*PI)*dt*2.1
	last_pos=base
	if motion.length()>.00001:
		c.last_step=Vector2(motion.x,motion.z).normalized()
		c.gait+=motion.length()*4.3
		if not g.room.coop and g.room.game.elapsed>=0 and jump<=0 and travel.remaining<=0 and id!=g.room.uid:
			steps+=motion.length()
			if steps>=(1.27 if fast else .92):
				steps=0.
				g.radio.foley(c.actor,"sprint" if fast else ("sneak" if crouch>.25 else "step"),1.)
	c.moving_weight=move_toward(c.moving_weight,minf(1.,motion.length()/maxf(.0001,dt)*.32),dt*9.)
	c.fight.primary=gun
	c.fight.mirror_weapon(c,scope,parts,wheel and gun==0,twin)
	c.fight.bot_reload=0. if twin else reload_time
	if twin:c.fight.pose_twin_reload(pistol_reload_phase(0),pistol_reload_phase(1),wheel)
	c.actor_flash=maxf(0.,c.actor_flash-dt)
	c.muzzle.visible=c.actor_flash>.024 and g.opt("Flash")
	var shown_eye: Vector3=eye()
	var shown_yaw=yaw
	var shown_roll: float=-view().z
	var remote: bool=g.room.coop and not g.room.host and id!=g.room.uid
	var shown_depth=crouch
	var shown_jump=jump
	var shown_stride=stride
	var depth_alpha=1.
	var pose_alpha=1.
	if remote and render_motion.trial:
		shown_depth=render_motion.visual(8,crouch)
		shown_jump=render_motion.visual(9,jump)
		shown_stride=render_motion.visual(11,stride,true)
		shown_yaw=render_motion.visual(4,yaw,true)
		shown_eye=eye_at(base,shown_jump,shown_depth,shown_yaw)
	if remote:
		pose_alpha=1.-exp(-dt*12.) if remote_pose_ready else 1.
		depth_alpha=pose_alpha
		if remote_pose_ready and climb_pose.is_empty() and jump<=.01 and travel.remaining<=0. and crouch<=.621 and shown_depth<=.621 and c.crouched<=1.001:
			depth_alpha=1.
			shown_depth=.62*render_motion.seat_step(c.crouched,crouch/.62,dt)
			shown_eye=eye_at(base,shown_jump,shown_depth,shown_yaw)
			remote_eye_offset.y+=.62*c.crouched-shown_depth
		else:render_motion.seat_speed=0.
		remote_eye_offset=remote_eye_offset.lerp(shown_eye-base,pose_alpha)
		remote_yaw=lerp_angle(remote_yaw,shown_yaw,pose_alpha)
		remote_roll=lerpf(remote_roll,shown_roll,pose_alpha)
		shown_eye=c.slide(base,base+remote_eye_offset,.20)
		shown_yaw=remote_yaw
		shown_roll=remote_roll
		remote_pose_ready=true
	c.actor.position=shown_eye
	c.actor.rotation=Vector3(.38*body.fold(),shown_yaw+PI,shown_roll)
	c.prone_pose.weight=lerpf(c.prone_pose.weight,g.Prone.from_depth(shown_depth),pose_alpha)
	c.actor.rotation.x=lerpf(c.actor.rotation.x,1.42,c.prone_pose.weight)
	c.sprinting=fast
	c.stride_phase=lerp_angle(c.stride_phase,shown_stride,pose_alpha)
	c.crouched=lerpf(c.crouched,shown_depth/.62,depth_alpha if remote else pose_alpha)
	c.floor_y=base.y
	c.visual_jump=lerpf(c.visual_jump,shown_jump,pose_alpha)
	c.climb_pose=climb_pose
	if not climb_pose.is_empty():c.actor.rotation.y=climb_pose[4]+PI
	c.climb_weight=climb_weight
	c.glide.remaining=travel.remaining
	c.update_bot_slide_pose(dt)
	if climb:c.rig_mantle=climb.mantle
	c.actor.rotation.x+=.48*climb_weight
	c.load_pose=move_toward(c.load_pose,0. if swap_time>0 else (1. if ads else (.32 if fast else .78)),dt*8.)
	var r=c.actor.rotation.y
	c.frame_pose(c.actor.rotation,dt)
	c.articulate(c.actor,Vector2(base.x,base.z),Vector2(cos(r),-sin(r)),absf(lean.x),0.,-1.,-Basis.from_euler(view()).z*25.)

# Snapshot layout is versioned with the room. No client sends these to the host.
func snapshot():
	# Keep a full five-player frame below 1200 bytes, including all five magazines.
	var flags=int(fast) | int(ads)<<1 | int(body.backup)<<2 | int(body.brace)<<3 | int(c.blade.drawn)<<4 | noise<<5 | roundi(climb_weight*255.)<<7
	# Bits 15..22 fit exactly in a float32, even for five peers.
	flags|=fall.tier<<15 | roundi(fall.remaining*80.)<<17 | int(body.fell)<<22
	flags|=int(body.field_dressing)<<23
	return PackedFloat32Array([id,base.x,base.y,base.z,yaw,pitch,lean.x,lean.y,crouch,jump,flags,stride,gun,g.room.ARM.encode(parts)+(int(twin)<<8)+(slot<<9)+(off_clip<<11)+(pistol_reload_mask<<15) if not kit.is_empty() else scope,
		reload_time,swap_time,target,kills,body.hp,body.meds,body.last,body.heal,body.drop,body.clutch,
		body.flinch,body.wrapped | body.treatment_zone<<3,body.wound,body.slow]+body.damage+clip+[body.buckle,travel.remaining,c.blade.time,body.pack_visual(c.rig_mantle)])+climb_pose

func apply(s,tick=-1):
	climb_pose=s.slice(44)
	dest=Vector3(s[1],s[2],s[3])
	var respawned=g.room.drill>=0 and body.hp<=0 and s[18]>0
	if respawned:
		c.reset_death_pose()
		death_clock=0.
		for node in c.actor.find_children("*","MeshInstance3D",true,false):
			if node.has_meta("combat_wound"):node.queue_free()
	if not synced or respawned:
		camera_ready=false
		remote_pose_ready=false
		render_motion.clear()
		base=dest
		last_pos=base
		synced=true
	if g.room.coop and tick>=0:
		# Local prediction consumes the raw authoritative destination.
		render_motion.smooth_clock=id!=g.room.uid
		# The support surface jumps at the lip while the feet move continuously.
		# Filter the combined height and remove only the baked-in jump channel.
		if id!=g.room.uid and not climb_pose.is_empty():
			var feet=dest+Vector3.UP*s[9]
			s=s.duplicate()
			s[9]=0.
			render_motion.push(tick,feet,Time.get_ticks_msec()*.001,s)
		else:
			render_motion.push(tick,dest,Time.get_ticks_msec()*.001,s)
	yaw=s[4]
	pitch=s[5]
	lean=Vector2(s[6],s[7])
	crouch=s[8]
	jump=s[9]
	var flags=int(s[10])
	noise=(flags>>5)&3
	fall.tier=mini(2,(flags>>15)&3)
	fall.remaining=minf(fall.RECOVERY[fall.tier],((flags>>17)&31)/80.)
	body.fell=bool(flags&(1<<22))
	climb_weight=((flags>>7)&255)/255.
	fast=bool(flags&1)
	ads=bool(flags&2)
	body.backup=bool(flags&4)
	body.left=body.backup
	body.brace=bool(flags&8)
	c.blade.drawn=bool(flags&16)
	body.buckle=s[40]
	body.field_dressing=bool(flags&(1<<23))
	travel.remaining=s[41]
	c.blade.time=s[42]
	body.unpack_visual(int(s[43]))
	c.rig_mantle=bool(int(s[43])&(1<<17))
	stride=s[11]
	gun=int(s[12])
	if kit.is_empty():scope=int(s[13])
	else:
		var packed=int(s[13])
		parts=g.room.ARM.decode(packed&255)
		twin=bool(packed&256)
		slot=(packed>>9)&3
		off_clip=(packed>>11)&15
		pistol_reload_mask=(packed>>15)&3
	reload_time=s[14]
	swap_time=s[15]
	target=int(s[16])
	kills=int(s[17])
	body.hp=int(s[18])
	body.meds=int(s[19])
	body.last=int(s[20])
	body.heal=s[21]
	body.drop=s[22]
	body.clutch=s[23]
	body.flinch=s[24]
	body.wrapped=int(s[25])&7
	body.treatment_zone=(int(s[25])>>3)&7
	body.wound=s[26]
	body.slow=s[27]
	for i in 6:
		var amount=int(s[28+i])
		if body.damage[i]>0 and amount==0:
			body.impacts=body.impacts.filter(func(hit):return int(hit.x)!=i)
		body.damage[i]=amount
	for i in clip.size():clip[i]=int(s[34+i])
