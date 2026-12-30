extends RefCounted
const Recorder=preload("res://frame_recorder.gd")
const SolidRayGrid=preload("res://solid_ray_grid.gd")
# Door, cover and pursuit controller. World XZ maps to a half-metre navigation grid.
enum Phase { OPEN, RUN, HIDE, SWING, AIM, CLOSE, DOWN, STRAFE, RETURN, HOLD_SILENT, SOUND_FAKE }
const NAMES=["Mở cửa","Di chuyển","Ẩn nấp","Ló góc","Đang ngắm","Áp sát","Trúng","Đảo vị trí","Thu người","Nín lặng","Nghi binh"]
const BOUNDS=Rect2i(-39,-73,79,85)
const LOCK_HEIGHT=1.60
var g
var post_down=preload("res://post_contact.gd").new()
var opponent # Host-selected NetPawn. No client camera drives AI.
var solids=[]
var solid_grid: RefCounted
var ordered_rays: bool
var doors=[]
var door=-1
var nav=AStarGrid2D.new()
var phase=Phase.OPEN
var age=0.0
var limit=0.0
var route=PackedVector2Array()
var pick=-1
var walking=false
var gait:=0.0
const Blade=preload("res://blade.gd")
var blade=Blade.new()
var glide=preload("res://stealth.gd").new()
var visual_jump:=0.
var gravity=preload("res://fall.gd").new()
var drift:=Vector3.ZERO
var floor_y:=0.
var posting=false
var load_pose=0.0
var crouched:=0.0
var prone_pose=preload("res://prone.gd").new()
var rescue_target
var rescue_replan=0.
var being_dragged=false

func rescue_step(dt):
	rescue_replan=maxf(0.,rescue_replan-dt)
	if not rescue_target:
		rescue_replan=0.
		return false
	var patient=rescue_target
	var gap=anchor().distance_to(patient.anchor())
	if not tracking and gap<1.42 and not blocked(actor.position,patient.actor.position):
		if fight.enemy.aid(patient.fight.enemy):
			route.clear()
			bot_sound("wrap",.7)
			g.squad.banter.enqueue(self,"aid",.17)
			return true
	if gap>1.05:
		if rescue_replan<=0.:
			plan(patient.anchor(),patient.floor_y)
			rescue_replan=.35
		follow(dt)
	else:
		route.clear()
		if tracking and clear_fire():lock_step(Time.get_ticks_usec())
	return true
var last_step:=Vector2.ZERO
var muzzle
var rifle:Node3D
var limbs=[]
var actor_flash=0.0
var alert=0.0
var feedback=""
var attempts=0
var locked_at=-1
var wave=0
var previous_gate=-1
var range_ms=200
var marker
var door_progress=0.0
var aim_dot
var repath=0.0
var impact_fx
var impact_age=1.0
var impact_velocities=[]

var fight
var momentum:=0.
var moving_weight:=0.
var foot_sound=0.
var enemy_shots=0
var skill=1
var psyche=preload("res://bot_psyche.gd").new()
var known=Vector3.ZERO
var memory=0.0
var voice_contacts={}
var pleaded=false
var mercy_pose=0.
var holding=0.0
var held_angle=false
var direction=Vector2.ZERO
var lean_out:=Vector2.ZERO
var corner_peeks=0
var shift:=Vector2.ZERO
var corner=false
var tuck=Vector2.ZERO
var trace
var trace_left=0.
var sight_point=Vector3.ZERO
var solution=Vector3.ZERO
var observed_at=-1
var observed_point=Vector3.ZERO
var observed_target
var observed_speed=Vector3.ZERO
var next_sample=0
var error=Vector3.ZERO
var tracking=false
var search_age=0.
var axis=Vector2.RIGHT
var sprinting=false
var stride_phase=0.
const Field=preload("res://fieldcraft.gd")
var field=Field.new()
var since_seen=0.
var ear_shock=0.
var prone_aim=false
var taunt_pose=0.
var taunt_peek=0.
var taunt_hand: Node3D

func show_taunt_hand(palm: Vector3,side: float):
	if not is_instance_valid(taunt_hand):
		taunt_hand=Node3D.new()
		actor.add_child(taunt_hand)
		var glove=Color("2a3644")
		g.mesh(taunt_hand,Vector3.ZERO,Vector3(.086,.083,.054),glove)
		for i in 4:
			var long=i==2
			g.mesh(taunt_hand,Vector3((i-1.5)*.019,.082 if long else .037,.008),Vector3(.018,.102 if long else .036,.034),glove)
		g.mesh(taunt_hand,Vector3(-.042,.023,.015),Vector3(.030,.057,.039),glove).rotation.z=-.36
	taunt_hand.position=palm
	taunt_hand.rotation.z=side*.17
	taunt_hand.show()
var bot_ground_velocity=Vector2.ZERO
var bot_slide_pose:=0.
var medical_exposure=0.
var medical_roll=0.
var base_pose_rotation=Vector3.ZERO

func frame_pose(rotation_before_roll: Vector3,dt: float):
	base_pose_rotation=rotation_before_roll
	var treating=fight.enemy.field_dressing and fight.enemy.heal>0. and prone_pose.weight>=.72
	medical_roll=move_toward(medical_roll,1. if treating else 0.,maxf(0.,dt)*(1.48 if treating else 1.85))
	var roll=smoothstep(0.,1.,medical_roll)*PI
	actor.basis=Basis.from_euler(base_pose_rotation)*Basis(Vector3.UP,roll)
var side_turn=1
var strafe_count=0
var keep_angle=0.0
var last_hit=false
var seen_at=-1
var sampled=false
var aim_set=false
var aim_high=false
const SAMPLE_US=[245000,157000,85000,50000,30000]
const TURN_GAIN=[15.,15.,18.,23.,29.]
const PRECISION=[1.,1.,.95,.84,.68]
const TACTICS_INTERVAL := .10
const IDLE_SIGHT_INTERVAL := 1.0/12.0
const TRACK_SIGHT_INTERVAL := 1.0/20.0
var brain_time := 0.0
var next_tactics := -1.0
var next_vision := -1.0
var vision_age := 0.0
var cached_contact: Variant
var cached_opponent: Variant
var scheduled_brain := false
var next_target_scan := -1.0
var scan_for_tick := false

func reset_brain():
	post_down.reset()
	brain_time=0.
	next_tactics=-1.
	next_vision=-1.
	vision_age=0.
	next_target_scan=-1.
	scan_for_tick=false
	cached_contact=null
	cached_opponent=null
	ear_shock=0.
	taunt_peek=0.
	taunt_pose=0.
	voice_contacts.clear()
	pleaded=false
	mercy_pose=0.
	if is_instance_valid(taunt_hand):taunt_hand.hide()
	prone_aim=false
	bot_ground_velocity=Vector2.ZERO
	bot_slide_pose=0.
	medical_exposure=0.
	medical_roll=0.
	tracking=false
	search_age=0.
	sprinting=false
	stride_phase=0.
	known=g.squad.director.patrol(self)
	shift=Vector2.ZERO
	direction=Vector2.ZERO
	corner=false
	lean_out=Vector2.ZERO
	corner_peeks=0
	memory=0
	holding=0
	since_seen=10.
	keep_angle=0
	strafe_count=0
	held_angle=false
	aim_set=false
	trace.visible=false
	trace_left=0.
	sampled=false
	seen_at=-1
func anchor() -> Vector2:
	return pos2(actor.position)-shift
func aim_from():
	return rifle.to_global(Vector3(0,.02,.03))
func target_eye():
	return opponent.eye() if opponent else g.cam.position

func target_forward():
	return -Basis.from_euler(opponent.view()).z if opponent else -g.cam.global_basis.z

func bot_sound(kind,gain):
	if g.online() and g.room.coop:g.room.game.emit_sound(-slot-1,kind)
	else:g.radio.foley(actor,kind,gain)

func torso():
	if opponent:return opponent.c.actor.to_global(Vector3(0,-.382,0))
	var center=g.base_pos.lerp(g.cam.position,.50)
	center.y=g.cam.position.y-(.36 if g.crouch>.26 else .43)
	return center
func zoom_power():
	if sprinting or fight.active_id<0:return 1.
	return g.ZOOMS[g.optic(fight.active_id)]

func sight_contact(fresh: bool=false):
	if scheduled_brain and not fresh:
		if phase in [Phase.DOWN,Phase.OPEN]:return null
		return cached_contact
	var sample_started=Recorder.clock()
	var result=recorded_sight_contact()
	Recorder.finish_part(2,sample_started)
	return result

func recorded_sight_contact():
	if phase in [Phase.DOWN,Phase.OPEN]:return null
	if g.online() and g.room.coop and (not opponent or opponent.body.hp<=0):return null
	if not g.online() and fight.player.hp<=0:return null
	var chest=torso()
	if not opponent and g.prone.weight>0.:
		var back=Vector3.BACK.rotated(Vector3.UP,g.cam.rotation.y)
		var prone_chest=g.base_pos+Vector3.UP*(g.jump_y+.23)+back*.29
		chest=chest.lerp(prone_chest,g.prone.weight)
	var forest=g.room.game.forest if g.online() and g.room.coop else null
	return contact_in_view(actor.position,view_forward(),view_cone(),target_eye(),chest,forest)

func view_forward()->Vector3:
	return Vector3.BACK.rotated(Vector3.UP,base_pose_rotation.y) if prone_pose.weight>.25 else actor.global_basis.z

func view_cone()->float:
	var zoom:float=zoom_power() if load_pose>.9 else 1.
	return .23+.53*(1.-1./zoom)

func contact_in_view(origin:Vector3,forward:Vector3,cone:float,head:Vector3,chest:Vector3,forest):
	for i in 2:
		var candidate:=head if i==0 else chest
		var ray:=candidate-origin
		if forward.dot(ray.normalized())<cone:continue
		if forest and not forest.visible_contact(self,candidate):continue
		if not blocked(origin,candidate):return candidate
	return null

func can_see(fresh: bool=false):
	var contact=sight_contact(fresh)
	if contact==null:return false
	sight_point=contact
	return true
func clear_fire(fresh: bool=false):
	if not can_see(fresh):return false
	var muzzle_point=aim_from()
	return not blocked(muzzle_point,sight_point) and not blocked(actor.position,muzzle_point)
func remember_voice_contact():
	var id=opponent.id if opponent else 0
	var body=opponent.body if opponent else fight.player
	var weight=opponent.prone.weight if opponent else g.prone.weight
	var contact: Dictionary=voice_contacts.get(id,{})
	contact.seen=Time.get_ticks_msec()
	contact.pose="prone" if weight>.65 else ("limping" if body.limp() else "")
	voice_contacts[id]=contact

func voice_perception(id: int) -> Dictionary:
	var contact: Dictionary=voice_contacts.get(id,{})
	var now=Time.get_ticks_msec()
	var elapsed=now-int(contact.get("seen",-10000))
	var seen="visible" if elapsed<220 else ("recent" if elapsed<3600 else "unknown")
	return {
		"seen":seen,
		"pose":contact.get("pose","") if seen!="unknown" else "",

	}

func wants_mercy() -> bool:
	var body=fight.enemy
	var no_weapon=body.unarmed() or body.lost_gun(fight.active_id)
	return body.hp>0 and body.hp<=24 and body.disabled_legs() and no_weapon and body.heal<=0. and not being_dragged and (body.meds==0 or not body.can_rehab_arm() or body.drop>0.)

func observe(dt):
	since_seen+=dt
	keep_angle=maxf(0.,keep_angle-dt)
	if can_see():
		var steady=known.distance_to(sight_point)<.018
		var facing=target_forward().dot((actor.position-target_eye()).normalized())>.965
		holding=holding+dt if facing and steady else 0.
		if holding>.27:keep_angle=2.1
		if not tracking and skill>=2:g.squad.cancel_taunt(self)
		field.seen(self,dt)
		remember_voice_contact()
		known=sight_point
		since_seen=0
		tracking=true
		memory=3.6
		search_age=0.
	else:
		holding=0
		if tracking and skill>=2:
			locked_at=-1
			aim_set=false
			fight.burst_count=0
			field.strafe_time=0.
		tracking=false
		memory=maxf(0.,memory-dt)
		search_age+=dt
		if phase not in [Phase.OPEN,Phase.DOWN,Phase.HOLD_SILENT,Phase.SOUND_FAKE] and memory<=0 and not fight.recovering:
			if not posting and (search_age>6. or (search_age>1. and anchor().distance_to(pos2(known))<3.8)):
				known=g.squad.director.patrol(self)
				search_age=.01
				if phase in [Phase.CLOSE,Phase.STRAFE,Phase.AIM]:close_in()
func sample_aim(now):
	# Track the last visible point at a finite rate. More lateral movement can dodge a shot.
	if now<next_sample:return
	next_sample=now+SAMPLE_US[skill]
	var point=sight_point
	var mid=torso()+Vector3.UP*(.075 if skill==4 else .028)
	var chest_clear=not blocked(actor.position,mid) and not blocked(aim_from(),mid)
	if chest_clear and not (aim_high and point==target_eye()):point=mid
	field.aim_leg=false
	if not chest_clear and point!=target_eye():
		var leg=field.leg_point(self)
		if leg!=null:
			point=leg
			field.aim_leg=true
	solution=point+error
	if tracking and fight and fight.active_id>=0:
		var age=(now-observed_at)*.000001
		if observed_target==opponent and observed_at>=0 and age>.001 and age<.42:
			var motion=(point-observed_point)/age
			motion.y=0.
			observed_speed=observed_speed.lerp(motion.limit_length(7.),.65)
		else:observed_speed=Vector3.ZERO
		observed_at=now
		observed_point=point
		observed_target=opponent
		var muzzle=aim_from()
		var distance=muzzle.distance_to(point)
		var lead=[.12,.32,.57,.81,.96][skill]
		var axis=(point-muzzle).normalized()
		var drift=g.Flight.point(muzzle,axis,fight.active_id,distance,g.bullets.wind(g.elapsed))-point
		solution+=(observed_speed*g.Flight.seconds(fight.active_id,distance)-drift)*lead
	if fight and fight.burst_count>0 and (skill<2 or field.follow_up):
		solution+=Vector3(randfn(0.,.048),randfn(.013,.055),randfn(0.,.048))*PRECISION[skill]
	aim_set=true
func engage(now):
	locked_at=now
	var distance=actor.position.distance_to(sight_point)
	var zoom=zoom_power()
	var sigma=([.225,.137,.101,.078,.059][skill]+distance*[.018,.010,.008,.006,.004][skill])/sqrt(zoom)
	sigma*= [1.17,1.12,1.,.94,.87,1.15][fight.active_id]
	if walking:sigma+=(.024 if g.fair() else .054+.021*momentum)
	sigma*=PRECISION[skill]
	aim_high=skill==4 and fight.active_id!=5 and randf()<.35
	field.follow_up=false
	if fight.enemy.backup:sigma+=.047
	error=Vector3(randfn(0.,sigma),randfn(0.,sigma*.91),randfn(0.,sigma))
	if fight:
		fight.burst_count=randi_range(2,4) if fight.active_id in [1,2] else 1
		error.y-=.033*PRECISION[skill]
	next_sample=0
	sample_aim(now)
func discharge(line_checked=false):
	if post_down.state!=post_down.State.IDLE or fight.player.hp<=0:return
	if psyche.frozen>0.:return
	if vault_left>0:return
	if locked_at<0 or (not line_checked and not clear_fire(true)):
		locked_at=-1
		return
	if fight and not fight.ready_to_fire():return
	if g.mission.active and fight.active_id==5 and actor.position.distance_to(sight_point)>14.:
		if skill<2 and phase==Phase.AIM:close_in()
		return
	var origin=aim_from()
	var dir=(solution-origin).normalized()
	if sprinting:
		var offset=fight.run_error(stride_phase)*g.gear.Attachments.RECOIL[fight.bot_parts.y]
		dir=(dir+actor.global_basis.x*offset.x-Vector3.UP*offset.y).normalized()
	var entry=fight.bullet(self,true,origin,dir,fight.active_id)
	var struck=entry[1]
	# The pre-shot (zero wind) arc lies in a vertical plane. Only reject
	# distant lateral allies outside the full Classic rig envelope.
	var side_plane=Vector3(dir.z,0.,-dir.x)
	var lateral_limit=3.0*side_plane.length()+.001
	for ally in g.squad.units:
		if ally==self or ally.psyche.team!=psyche.team:continue
		if not ally.visual_rig and absf(side_plane.dot(ally.actor.position-origin))>lateral_limit:continue
		var ahead=ally.fight.bullet(ally,false,origin,dir,fight.active_id)[1]
		if ahead<minf(struck,origin.distance_to(solution)):
			# Hold fire when a teammate crosses the shot.
			locked_at=-1
			aim_set=false
			fight.burst_count=0
			return
	if knife_range():
		var line=(solution-actor.position).normalized()
		var contact=fight.ray(self,true,actor.position,line)
		for ally in g.squad.units:
			if ally!=self and ally.psyche.team==psyche.team and ally.fight.ray(ally,false,actor.position,line)[1]<contact[1]:return
		blade.attack()
		bot_sound("swing",.86)
		fight.bot_lockout=.63
		fight.burst_count=0
		locked_at=-1
		if contact[1]<=Blade.REACH:
			var back=line.dot(target_forward())>.45
			if opponent:g.room.game.attack(-slot-1,fight.active_id,actor.position,line,true)
			else:
				g.radio.foley(g.cam,"slash",.95)
				feedback=fight.strike(self,true,contact[0],Blade.power(contact[0],contact[1],back))
			alert=.7
		return
	blade.drawn=false
	if opponent:
		entry=g.room.game.attack(-slot-1,fight.active_id,origin,dir,false)
		struck=entry[1]
	else:
		fight.shell(actor,floor_y)
		g.radio.shot(fight.active_id,origin)
		g.near_bullet(origin,dir,struck)
	if fight:
		fight.enemy.mark_combat()
		fight.bot_ammo[fight.active_id]-=1
		fight.bot_lockout=g.INTERVAL[fight.active_id]
		fight.burst_count-=1
		field.follow_up=true
	enemy_shots+=1
	if not opponent:
		var rays=g.gear.pattern(dir,-1,g.gear.Attachments.SPREAD[fight.bot_parts.y]) if fight.active_id==5 else [dir]
		g.bullets.fire(g,-slot-1,fight.active_id,origin,dir,rays)
	last_hit=false
	actor_flash=.067
	muzzle.visible=g.opt("Flash")
	if phase==Phase.DOWN or (field.finish>0 and locked_at<0):return
	if fight and fight.burst_count>0 and fight.bot_ammo[fight.active_id]>0:
		next_sample=0
		return
	if phase==Phase.AIM:set_phase(Phase.AIM,.23)
	else:
		locked_at=-1
		aim_set=false
		fight.bot_lockout=maxf(fight.bot_lockout,.31-.05*skill)
func flank():
	if skill==0:
		close_in()
		return
	# Reposition at fighting distance, occasionally breaking contact to reacquire an angle.
	var p=anchor()
	var enemy=field.predicted(self)
	var range_now=p.distance_to(enemy)
	if range_now>10.5 or (range_now>7. and strafe_count%3==0):
		approach()
		return
	if strafe_count%3!=2 and approach(true):
		strafe_count+=1
		side_turn*=-1
		return
	var axis=(p-enemy).normalized()
	if axis==Vector2.ZERO:axis=Vector2.UP
	side_turn*=-1
	var best=INF
	var goal=p
	var reset=strafe_count%3==1 and range_now<8. and skill>0
	strafe_count+=1
	for delta in [.78,-.89,1.26,-1.32,.37,-.44]:
		var dest=enemy+axis.rotated(delta*side_turn)*randf_range(3.8,7.9)
		if not g.free_zone():dest.y=minf(-1.5,dest.y)
		var safe=Vector2(snap(dest))*.5
		var travel=safe.distance_to(p)
		if travel<1.35 or travel>10. or safe.distance_to(enemy)<2.3:continue
		var sheltered=blocked(eye(safe),known)
		var cost=abs(travel-4.5)+(0. if reset==sheltered else 4.)+randf()+g.squad.director.cost(self,safe)
		if cost<best:
			best=cost
			goal=safe
	if best==INF:
		close_in()
		return
	corner=false
	plan(goal)
	repath=.6
	set_phase(Phase.STRAFE)
func take_cover():
	held_angle=keep_angle>0 and skill>0
	var wait=randf_range(.22,.49)*(1.36 if g.squad.director.order(slot).duel else .86)*(.6 if skill>=3 else 1.)
	if held_angle:wait+=randf_range(.36,.77)
	if not field.listen(self):set_phase(Phase.HIDE,maxf(.44,wait) if skill>=2 else wait)
func aim():
	set_phase(Phase.AIM)
	if corner:held_angle=keep_angle>0 and skill>0
func lock_step(now):
	if limit>0:
		if age>=limit:
			if corner:withdraw()
			else:flank()
		return
	if fight and not fight.ready_to_fire():
		if fight.bot_reload>0 or fight.enemy.busy():
			locked_at=-1
			aim_set=false
		return
	if corner:
		if not at_cover_edge():
			corner=false
		elif can_see(true) and not protects(solids[pick],anchor(),lean_out,sight_point):
			# An opponent in the open has a firing angle on the tucked position too.
			corner=false
		elif shift.dot(lean_out)<LEAN*.73:
			if age>.78:withdraw()
			return
	if clear_fire(true):
		if load_pose>=.9:
			if locked_at<0:engage(now)
			if now-locked_at>=range_ms*1000:
				if fight:sample_aim(now)
				discharge(true)
			else:sample_aim(now)
	else:
		# Hold the angle briefly if the opponent ducked back into cover.
		if locked_at>=0:
			held_angle=true
			age=0.
		locked_at=-1
		aim_set=false
		if age>(1.3 if held_angle else .51):
			if corner:withdraw()
			else:flank()

var actor:Node3D
var joints
var slot=0
var last_visual=0
var visual_rig
var accessory
var rig_mantle=false
var checked_rig=false
var classic_body: MeshInstance3D
var classic_full_mesh: ArrayMesh
var detached_mask=0

func classic_part_nodes(zone: int) -> Array:
	if zone==0:
		if not g.classic_head_cache.has(classic_full_mesh):
			g.classic_head_cache[classic_full_mesh]=preload("res://classic_head.gd").split(classic_full_mesh)
		return [classic_body]
	if zone in [2,3]:return limbs[zone-2]
	if zone in [4,5]:return [joints[zone-4][1],joints[zone-4][2]]
	return []

func detached_head_mesh() -> ArrayMesh:
	return g.classic_head_cache[classic_full_mesh][0]

func mask_classic_parts():
	if visual_rig:return
	var level=g.visual("Parts")
	var body=fight.enemy
	var bits=body.severed if level==2 else (body.fatal_parts if level==1 else 0)
	if detached_mask==bits:return
	if (bits^detached_mask)&1:
		if bits&1:
			classic_part_nodes(0)
			classic_body.mesh=g.classic_head_cache[classic_full_mesh][1]
		else:classic_body.mesh=classic_full_mesh
	for zone in [2,3,4,5]:
		if (bits^detached_mask)&(1<<zone):
			for node in classic_part_nodes(zone):node.visible=not bool(bits&(1<<zone))
	detached_mask=bits

func drive_rig():
	mask_classic_parts()
	if not checked_rig:
		checked_rig=true
		if g.visual("Models"):
			var node=preload("res://character_rig.gd").new()
			actor.add_child(node)
			if node.setup(self):visual_rig=node
			else:node.free()
	if visual_rig:visual_rig.drive(self)
	elif g.visual("Weapons") and fight.active_id>=0:
		if not is_instance_valid(accessory) and not fight.gun_holder.has_meta("checked"):
			fight.gun_holder.set_meta("checked",true)
			accessory=preload("res://weapon_rig.gd").mount(fight.gun_holder,fight.active_id)
			if accessory:
				for n in fight.gun_holder.get_children():
					if n!=accessory:n.visible=false
				muzzle.position=rifle.to_local(accessory.muzzle.global_position)
		if is_instance_valid(accessory):accessory.pose(.065-actor_flash if actor_flash>0 else 1.,fight.bot_reload,g.opt("Flash"))

var dodge=0.
var dodge_delay=0.
var tilt=0.
var duck=false
var decision=0.
var pursuing=false
const Vault=preload("res://vault.gd")
const AI_VAULT_REACH=[.94,1.30,1.66,Vault.RUN_REACH,Vault.RUN_REACH]
const AI_LADDER_COST=[3.6,2.8,2.25,1.90,1.65]
var climb
var crouch_peek=0.
var climb_weight:=0.
var climb_pose=PackedFloat32Array()
var climb_run_up=Vault.RunUp.new()
var route_ladder
var route_ladder_side=0
var route_ladder_goal=Vector3.ZERO
var vault_goal_deck=null
var vault_left=0.
var vault_from=Vector2.ZERO
var vault_to=Vector2.ZERO
var vault_goal=Vector2.ZERO
var vault_check=0.
var ladder_wait=0.
var ladder_retreat=false
var ladder_retry=0.
static var recover_ladder=not OS.get_cmdline_user_args().has("--legacy-ladder")

# Test the entire arc against expanded cover, not just the landing cell.
func try_climb(dest):
	if climb or not g.custom or vault_check>0 or glide.remaining>0 or visual_jump>0 or field.jump_speed>0:return false
	if phase not in [Phase.CLOSE,Phase.RUN,Phase.STRAFE,Phase.SWING] or shift.length()>.02:return false
	if fight.enemy.limp() or fight.enemy.busy() or fight.bot_reload>0 or blade.time>0:return false
	var start=anchor()
	var feet=Vector3(start.x,floor_y,start.y)
	if route_ladder:
		var entry=route_ladder.access_point(route_ladder_side)
		if feet.distance_to(entry)<.44:
			var arc=route_ladder.start(g.terrain,g.custom.bounds,feet,route_ladder_side)
			if arc and recover_ladder:
				var prev=feet
				for point in [arc.low,arc.high,arc.finish] if arc.ascending else [arc.high,arc.low,arc.finish]:
					if g.actor_motion(prev,point,1.20,self).distance_to(point)>.001:
						ladder_retry=3.
						plan(pos2(route_ladder_goal),route_ladder_goal.y)
						return false
					prev=point
			if arc:return begin_traverse(arc,pos2(route_ladder_goal),route_ladder_goal.y)
		return false
	if start.distance_to(dest)<.9:return false
	vault_check=.15
	var delta=(dest-start).normalized()
	var dir=Vector3(delta.x,0,delta.y)
	var approach=climb_run_up.speed(dir) if skill>=3 else 0.
	var arc=Vault.try_vault(g.terrain,g.custom.bounds,feet,dir,approach)
	if not arc and floor_y>g.terrain.soil(feet)+.44 and not g.terrain.slope_at(feet):
		arc=Vault.drop_from(g.terrain,g.custom.bounds,feet,dir)
	if not arc or pos2(arc.finish).distance_to(dest)>=start.distance_to(dest):return false
	if arc.grip.y-feet.y>AI_VAULT_REACH[skill]+.001:return false
	return begin_traverse(arc,dest)

func begin_traverse(arc,dest,deck=null):
	ladder_wait=0.
	ladder_retreat=false
	if arc.style and (fight.enemy.arm_disabled(2) or fight.enemy.arm_disabled(3)):return false
	rig_mantle=arc.mantle
	climb_run_up.remaining=0.
	crouch_peek=0.
	climb=arc
	climb_pose=arc.pose_data()
	vault_goal_deck=deck
	route_ladder=null
	gravity=preload("res://fall.gd").new()
	drift=Vector3.ZERO
	vault_goal=dest
	vault_left=arc.duration
	shift=Vector2.ZERO
	var heading=arc.facing if arc.style else arc.finish-arc.start
	last_step=Vector2(heading.x,heading.z).normalized()
	field.jump_speed=0.
	field.jump_cd=1.
	dodge=0.
	momentum=0.
	sprinting=false
	locked_at=-1
	aim_set=false
	fight.burst_count=0
	blade.drawn=false
	bot_sound("swing",.48)
	return true

func try_vault(dest):
	if g.terrain:return try_climb(dest)
	if not g.free_zone() or fight.enemy.limp() or fight.enemy.busy():return false
	if vault_check>0 or field.jump_cd>0 or glide.remaining>0 or visual_jump>0 or shift.length()>.02:return false
	if phase not in [Phase.RUN,Phase.CLOSE,Phase.STRAFE] or field.silent(self):return false
	vault_check=.24
	var p=anchor()
	if p.distance_to(dest)<3.8:return false
	var goal=p.move_toward(dest,3.8)
	if not valid(Vector2i((goal*2.).round())) or not player_safe(eye(goal),.48):return false
	var crossed=false
	for box in solids:
		var padded=box.grow(.24)
		var a=eye(p)
		var b=eye(goal)
		a.y=.08
		b.y=.08
		if padded.intersects_segment(a,b)==null:continue
		if box.end.y>1.35:return false
		for i in 32:
			var t=i/32.
			var height=6.8*t*(1.-t)
			var next=6.8*(t+1./32.)*(1.-t-1./32.)
			if minf(height,next)>box.end.y+.035:continue
			if padded.intersects_segment(a.lerp(b,t),a.lerp(b,t+1./32.))!=null:return false
		crossed=true
	if not crossed:return false
	vault_left=.84
	vault_goal=dest
	vault_from=p
	vault_to=goal
	field.jump_cd=4.
	field.jump_speed=0.
	glide.quiet_jump=skill>=3
	locked_at=-1
	aim_set=false
	return true

func ladder_return_clear(origin:Vector3) -> bool:
	# Follow the actual corners of the ladder, never a diagonal through the deck.
	var t=climb.progress()
	var turns=[.13,.82] if climb.ascending else [.18,.87]
	var checks=[turns[0],turns[1],1.] if ladder_retreat else [turns[1],turns[0],0.]
	for mark in checks:
		if (mark<=t if ladder_retreat else mark>=t):continue
		var point:Vector3=climb.point(mark)
		if g.actor_motion(origin,point,1.20,self).distance_to(point)>.001:return false
		origin=point
	return true

func vault_step(dt):
	var current=anchor()
	var origin=Vector3(current.x,floor_y+visual_jump,current.y)
	if climb:
		var previous=climb.elapsed
		var feet:Vector3
		if ladder_retreat:
			climb.elapsed=maxf(0.,previous-dt)
			feet=climb.point(climb.progress())
		else:feet=climb.advance(dt)
		if climb.progress()>=1.:feet=climb.settle(g.terrain)
		if not g.actor_motion(origin,feet,1.20,self).is_equal_approx(feet):
			climb.elapsed=previous
			if recover_ladder and climb.style==preload("res://vault.gd").LADDER:
				ladder_wait+=dt
				if ladder_wait>=.45:
					if ladder_return_clear(origin):ladder_retreat=not ladder_retreat
					ladder_wait=0.
			return
		ladder_wait=0.
		vault_left=climb.elapsed if ladder_retreat else maxf(0.,climb.duration-climb.elapsed)
		climb_weight=climb.weight()
		climb_pose=climb.pose_data()
		floor_y=g.terrain.ground_y(feet)
		visual_jump=maxf(0.,feet.y-floor_y)
		actor.position=feet+Vector3.UP*(LOCK_HEIGHT-.54*climb_weight)
		walking=false
		if vault_left<=0.:
			if ladder_retreat:
				ladder_retry=3.
				ladder_retreat=false
			climb=null
			climb_weight=0.
			rig_mantle=false
			visual_jump=0.
			vault_check=0.
			bot_sound("land",.84)
			g.squad.banter.enqueue(self,"vault",.30)
			climb_pose=PackedFloat32Array()
			plan(vault_goal,vault_goal_deck)
		return
	var remaining=maxf(0.,vault_left-dt)
	var t=1.-remaining/.84
	var lift=6.8*t*(1.-t)
	var at=vault_from.lerp(vault_to,t)
	var feet=Vector3(at.x,floor_y+lift,at.y)
	if not g.actor_motion(origin,feet,1.20,self).is_equal_approx(feet):return
	vault_left=remaining
	visual_jump=lift
	actor.position=eye(at)+Vector3.UP*visual_jump
	last_step=(vault_to-vault_from).normalized()
	walking=true
	sprinting=false
	if vault_left<=0.:
		if glide.landed(skill>=3):bot_sound("land",.94)
		g.squad.banter.enqueue(self,"vault",.30)
		plan(vault_goal)


func _init(game,lead=null,model=[]):
	g=game
	actor=g.bot if not lead else model[0]
	joints=g.actor_joints if not lead else model[1]
	classic_body=actor.get_child(0)
	classic_full_mesh=classic_body.mesh
	if lead and g.squad:slot=g.squad.units.size()
	skill=clampi(int(g.opt("Bot level")),0,4)
	trace=g.mesh(g.arena,Vector3.ZERO,Vector3.ONE,Color("ffad55"),false,true)
	trace.visible=false
	range_ms=adjusted_ms(g.opt("Bot ms"),skill)
	if lead:
		doors=lead.doors
		nav=lead.nav
		solids=lead.solids
	elif g.custom:
		solids=g.custom.solids
		nav=g.custom.nav
		for item in g.custom.gates:
			var leaf=g.art(g.arena,"gate")
			leaf.position=Vector3(item.point.x,item.y,item.point.y)
			leaf.rotation.y=item.angle
			doors.append(leaf)
	else:
		var index=g.current_map
		var layout=JSON.parse_string(FileAccess.get_file_as_string("res://art/routes.json"))[index]
		for item in layout:
			var span=Vector3(item[2],item[3],item[4])
			var start=Vector3(item[0],0,item[1])-span*Vector3(0.5,0,0.5)
			solids.append(AABB(start,span))
		for end in 2:
			for k in 5:
				var leaf=g.art(g.arena,"gate")
				leaf.position=Vector3((k-2)*7.5,0,-38 if not end else 7)
				leaf.rotation.y=PI*end
				doors.append(leaf)
		nav.region=BOUNDS
		nav.cell_size=Vector2.ONE*.5
		nav.default_compute_heuristic=AStarGrid2D.HEURISTIC_OCTILE
		nav.default_estimate_heuristic=AStarGrid2D.HEURISTIC_OCTILE
		nav.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		nav.update()
		for box in solids:
			var lo=Vector2i(ceil((box.position.x-.54)*2),ceil((box.position.z-.54)*2))
			var hi=Vector2i(floor((box.end.x+.54)*2),floor((box.end.z+.54)*2))
			nav.fill_solid_region(Rect2i(lo,hi-lo+Vector2i.ONE),true)
	ordered_rays=g.shared_combat_path()
	if ordered_rays and solids.size()>=SolidRayGrid.MIN_SOLIDS:
		solid_grid=lead.solid_grid if lead else SolidRayGrid.new(solids)
	# Door light is a visual cue only. All player and AI rays use the same blockers.
	marker=g.mesh(g.arena,Vector3.ZERO,Vector3(2.3,0.11,0.15),Color("ff6637"),false,true)
	marker.visible=false
	fight=preload("res://combat.gd").new(g)
	rifle=Node3D.new()
	actor.add_child(rifle)
	muzzle=g.art(rifle,"flash")
	muzzle.rotation.y=PI
	muzzle.position=Vector3(0,.02,.89)
	muzzle.visible=false
	aim_dot=g.mesh(rifle,Vector3(0,.112,.235),Vector3.ONE*.066,Color("ff5522"),true,true)
	aim_dot.visible=false
	for j in 2:
		limbs.append([g.art(actor,"upper"),g.art(actor,"lower")])
	if fight:fight.init_body(self)
	if g.opt("Quality")>0 and g.opt("Flash"):
		impact_fx=MultiMeshInstance3D.new()
		var sparks=MultiMesh.new()
		sparks.transform_format=MultiMesh.TRANSFORM_3D
		sparks.mesh=BoxMesh.new()
		sparks.instance_count=9
		var metal=StandardMaterial3D.new()
		metal.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		metal.albedo_color=Color("ffd37b")
		impact_fx.material_override=metal
		impact_fx.multimesh=sparks
		impact_fx.visible=false
		impact_fx.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.arena.add_child(impact_fx)

func surface_contact(a: Vector3,b: Vector3):
	var nearest=g.terrain.surface_hit(a,b,ordered_rays) if g.terrain else []
	var stop=b if nearest.is_empty() else nearest[0]
	var candidates=segment_solids(a,stop)
	if not g.free_zone():candidates=candidates+[g.range_wall]
	for box in candidates:
		var hit=box.intersects_segment(a,stop)
		if hit==null:continue
		var axis=((hit-box.get_center())/box.size).abs().max_axis_index()
		var normal=Vector3.ZERO
		normal[axis]=signf(hit[axis]-box.get_center()[axis])
		nearest=[hit,normal,"metal" if box.size.y>1.7 and axis!=1 else "concrete"]
		stop=hit
	if not g.terrain or not g.terrain.heightfield:
		if a.y>=-.001 and stop.y<0.:
			nearest=[a.lerp(stop,a.y/(a.y-stop.y)),Vector3.UP,"ground"]
	return nearest

func segment_solids(a:Vector3,b:Vector3)->Array:
	if solid_grid and solid_grid.matches(solids):return solid_grid.segment_boxes(a,b)
	return solids

var shot_stop=INF
var hit_surface=false
func impact(origin=g.cam.position,ray=g.fire_dir,gun=g.active_weapon,air=Vector3.ZERO,from_depth=0.,to_depth=INF):
	var limit=g.custom.bounds.size.length()+5. if g.custom else 80.
	var surfaces=solids.duplicate()
	if not g.free_zone():surfaces.append(g.range_wall)
	if not g.terrain or not g.terrain.heightfield:
		surfaces.append(g.custom.floor_box() if g.custom else AABB(Vector3(-21,-.4,-39),Vector3(42,.4,47)))
	var nearest=INF
	var normal=Vector3.ZERO
	limit=minf(limit,to_depth)
	var start=g.Flight.point(origin,ray,gun,from_depth,air)
	var depth=from_depth
	while depth<limit and nearest==INF:
		var end_depth=minf(limit,depth+g.Flight.STEP)
		var stop=g.Flight.point(origin,ray,gun,end_depth,air)
		for b in surfaces:
			var pt=b.intersects_segment(start,stop)
			if pt==null:continue
			var d=(pt-origin).dot(ray)
			if d>=nearest or d<.18:continue
			nearest=d
			var plane=((pt-b.get_center())/b.size).abs().max_axis_index()
			normal=Vector3.ZERO
			normal[plane]=-sign(stop[plane]-start[plane])
		if g.terrain:
			var hit=g.terrain.surface_hit(start,stop,ordered_rays)
			if not hit.is_empty() and (hit[0]-origin).dot(ray)<nearest:
				nearest=(hit[0]-origin).dot(ray)
				normal=hit[1]
		depth=end_depth
		start=stop
	if nearest==INF:
		return
	shot_stop=nearest
	hit_surface=true
	if not impact_fx:return
	impact_age=0.0
	impact_fx.position=g.Flight.point(origin,ray,gun,nearest,air)+normal*.045
	impact_fx.visible=true
	impact_velocities.clear()
	var ortho=normal.cross(Vector3.UP if normal.y==0 else Vector3.RIGHT)
	for i in 9:
		var theta=2.4*i+g.shots
		impact_velocities.append(ortho.rotated(normal,theta)*(1.4+.63*(i%4))+normal*(.73+.28*(i%5)))
	sparks_step(.006)

func sparks_step(dt):
	if not impact_fx or not impact_fx.visible:
		return
	impact_age+=dt
	if impact_age>=.17:
		impact_fx.visible=false
		return
	var fade=1.0-impact_age/.17
	for j in impact_velocities.size():
		var vel=impact_velocities[j]
		var n=vel+Vector3.DOWN*(impact_age*9.8)
		var pos=vel*impact_age+Vector3.DOWN*(4.9*impact_age*impact_age)
		var axis=Basis(Quaternion(Vector3.UP,n.normalized())) * Basis.from_scale(Vector3(.014,.097,.014)*fade)
		impact_fx.multimesh.set_instance_transform(j,Transform3D(axis,pos))

func pos2(p:Vector3) -> Vector2:
	return Vector2(p.x,p.z)
func eye(v:Vector2) -> Vector3:
	return Vector3(v.x,LOCK_HEIGHT+floor_y,v.y)
func blocked(a:Vector3,b:Vector3) -> bool:
	if Recorder.active:Recorder.scan_count+=1
	var sample_started=Recorder.clock()
	var result=recorded_blocked(a, b)
	Recorder.finish_part(9,sample_started)
	return result

func recorded_blocked(a:Vector3,b:Vector3) -> bool:
	if g.terrain and g.terrain.blocks_segment(a,b,ordered_rays):return true
	if solid_grid and solid_grid.matches(solids):
		if solid_grid.blocked(a,b):return true
	else:
		for box in solids:
			if Recorder.active:Recorder.solid_checks+=1
			if box.intersects_segment(a,b)!=null:return true
	return not g.free_zone() and g.range_wall.intersects_segment(a,b)!=null
func valid(id):
	if g.terrain:return g.terrain.nodes.has(id)
	return nav.region.has_point(id) and not nav.is_point_solid(id)
func snap(v):
	var id=Vector2i((v*2.0).round()).clamp(nav.region.position,nav.region.end-Vector2i.ONE)
	if valid(id):
		return id
	for radius in range(1,9):
		for x in range(-radius,radius+1):
			for z in range(-radius,radius+1):
				var cell=id+Vector2i(x,z)
				if valid(cell):
					return cell
	if g.custom:
		var nearest=g.custom.gates[0].entry
		for gate in g.custom.gates:
			if gate.entry.distance_to(v)<nearest.distance_to(v):nearest=gate.entry
		return g.custom.cell(nearest)
	return Vector2i.ZERO
func player_safe(p,pad):
	if g.terrain:
		var y=g.terrain.soil(p) if g.terrain.heightfield else floor_y
		return g.terrain.clear_body(Vector3(p.x,y,p.z),g.terrain.HEIGHT,pad)
	for box in solids:
		if p.x>box.position.x-pad and p.x<box.end.x+pad and p.z>box.position.z-pad and p.z<box.end.z+pad:
			return false
	return true
func slide(p,goal,pad):
	# Axis separation and substeps prevent tunneling while sprinting or leaning.
	var steps=maxi(1,ceili(p.distance_to(goal)/.18))
	var inc=(goal-p)/steps
	for j in steps:
		var n=p+Vector3(inc.x,0,0)
		if player_safe(n,pad):p.x=n.x
		n=p+Vector3(0,0,inc.z)
		if player_safe(n,pad):p.z=n.z
	p.y=goal.y
	return p

func set_phase(next,t=0.0):
	if Recorder.active and next!=phase:Recorder.event(5)
	phase=next
	age=0
	limit=t
	locked_at=-1
	aim_set=false
func route_length(path: PackedVector3Array) -> float:
	var total=0.
	for i in range(1,path.size()):total+=path[i-1].distance_to(path[i])
	return total

func ladder_route(from: Vector3,goal: Vector3,path: PackedVector3Array) -> PackedVector3Array:
	if ladder_retry>0.:return path
	if absf(goal.y-from.y)<1.2 or g.terrain.ladders.is_empty() or fight.enemy.limp():return path
	if fight.enemy.arm_disabled(2) or fight.enemy.arm_disabled(3):return path
	var best=INF if path.is_empty() else route_length(path)
	var result=path
	var side=1 if goal.y>from.y else -1
	for ladder in g.terrain.ladders:
		var entry=ladder.access_point(side)
		var exit=ladder.access_point(-side)
		if absf(from.y-entry.y)>.22 or absf(goal.y-exit.y)>.22:continue
		var climb_cost=ladder.height*AI_LADDER_COST[skill]+1.9
		if from.distance_to(entry)+goal.distance_to(exit)+climb_cost>=best:continue
		var before=g.terrain.path(from,entry)
		var after=g.terrain.path(exit,goal)
		if before.is_empty() or after.is_empty() or before[-1].distance_to(entry)>.74 or after[0].distance_to(exit)>.74:continue
		var cost=route_length(before)+route_length(after)+climb_cost
		if cost>=best:continue
		best=cost
		result=before
		result.append(entry)
		route_ladder=ladder
		route_ladder_side=side
		route_ladder_goal=goal
	return result

func plan(dest,deck=null):
	route_ladder=null
	posting=deck!=null
	var p=anchor()
	if g.terrain:
		# Height comes from the last observation or sound, never a hidden player.
		var start3=Vector3(p.x,floor_y,p.y)
		var goal=Vector3(dest.x,floor_y,dest.y)
		var target_floor=g.ground_y(known)
		if deck!=null:goal.y=deck
		elif absf(target_floor-floor_y)>.45 and (memory>0 or tracking or dest.distance_to(pos2(known))<1.):
			goal=Vector3(known.x,target_floor,known.z)
		var path=g.terrain.path(start3,goal)
		path=ladder_route(start3,goal,path)
		# A mantle can end on an isolated top that the walking graph pruned.
		if (path.is_empty() or absf(path[0].y-floor_y)>.44) and floor_y>g.terrain.soil(start3)+.44:
			route=PackedVector2Array([dest])
			return
		route.clear()
		for pt in path:
			if route.is_empty() and p.distance_to(pos2(pt))<.025:continue
			route.append(pos2(pt))
		return
	var start=snap(p)
	var stop=snap(dest)
	var grid=nav
	if g.squad and g.squad.soft_nav and field.role!=field.DECOY and field.urgent<=0:
		grid=g.squad.soft_nav
	route=grid.get_point_path(start,stop,g.custom!=null)
	# Keep the initial grid waypoint if the bot is between cells.
	if route.size()>0 and p.distance_to(route[0])<.025:
		route.remove_at(0)
func gate_y():
	return g.custom.gates[door].y if g.custom else 0.

func enter():
	reset_death_pose()
	psyche.reset(skill)
	prone_pose.reset()
	for node in actor.find_children("*","MeshInstance3D",true,false):
		if node.has_meta("combat_wound"):node.queue_free()
	gravity=preload("res://fall.gd").new()
	drift=Vector3.ZERO
	posting=false
	floor_y=0.
	vault_left=0.
	ladder_retry=0.
	ladder_wait=0.
	ladder_retreat=false
	climb_pose=PackedFloat32Array()
	climb=null
	climb_weight=0.
	rig_mantle=false
	vault_check=0.
	field=Field.new()
	rifle.visible=true
	visual_jump=0.
	foot_sound=0.
	glide=preload("res://stealth.gd").new()
	blade.time=0.
	blade.drawn=false
	reset_brain()
	dodge=0.
	dodge_delay=0.
	pursuing=false
	decision=[1.65,1.65,1.2,.82,.62][skill]+slot*.13
	if door>=0:
		doors[door].position.y=gate_y()
	door=g.squad.gate(self)
	previous_gate=door
	wave+=1
	momentum=0.
	moving_weight=0.
	if wave>1 or slot>0:fight.primary=posmod(int(g.opt("Weapon"))+slot+wave-1,g.GUNS.size())
	if fight and g.training and g.training.bot_gun>=0:fight.primary=g.training.bot_gun
	if g.mission.active:fight.primary=g.mission.weapon(slot)
	if fight:fight.reset_wave(self)
	pick=-1
	floor_y=gate_y()
	var entry=doors[door].position
	entry.y=floor_y
	# Keep the entire lowered rifle behind the moving door until it opens.
	var inward=doors[door].basis.z
	actor.position=entry+Vector3.UP*LOCK_HEIGHT-inward*1.22
	actor.rotation=Vector3(0,doors[door].rotation.y,0)
	actor.visible=true
	seen_at=-1
	marker.position=entry+Vector3.UP*3.96+inward*.66
	marker.rotation.y=doors[door].rotation.y
	marker.visible=true
	route.clear()
	crouched=0
	load_pose=0
	door_progress=0
	actor_flash=0
	muzzle.visible=false
	alert=0
	set_phase(Phase.OPEN,.87)
	age=-g.squad.gate_wait(self)
	if age<0.:
		actor.hide()
		marker.hide()

const LEAN=.64
# Project both front and back corners into the observer's view. Offset the feet
# toward the shadow of the obstacle, not past its geometric end.
func firing_slot(b,normal,side):
	if b.size.y<1.80:return []
	var center=pos2(b.get_center())
	var half=pos2(b.size)*.5
	var depth=abs(half.dot(normal))
	var width=abs(half.dot(side))
	var watcher=pos2(known)
	var observer=watcher-center
	var front=observer.dot(normal)
	if front<=depth+.45:return []
	var along=observer.dot(side)
	var line=-depth-1.0
	var lateral=-INF
	for wall in [-depth,depth]:
		lateral=maxf(lateral,along+(width-along)*(front-line)/(front-wall))
	var rim=center+normal*line+side*lateral
	var out=(rim-watcher).normalized().orthogonal()
	if out.dot(side)<0:out=-out
	var feet=rim-out*.485
	var head=feet+out*LEAN
	if g.custom:
		if not g.custom.bounds.grow(-.56).has_point(feet) or not g.custom.bounds.grow(-.2).has_point(head):return []
	elif abs(feet.x)>19.15 or feet.y< -36.1 or feet.y>5.0:return []
	if not g.free_zone() and feet.y> -1.25:return []
	if not player_safe(eye(feet),.48) or not player_safe(eye(head),.25):return []
	if Vector2(snap(feet)).distance_to(feet*2.)>1.12:return []
	if blocked(known,eye(head)-Vector3.UP*.22):return []
	if not protects(b,feet,out,known):return []
	return [feet,out]
func protects(b,feet,out,observer):
	for q in [feet+out*.29,feet-out*.18]:
		if b.intersects_segment(observer,Vector3(q.x,floor_y+.69,q.y))==null:return false
	return b.intersects_segment(observer,Vector3(feet.x+out.x*.23,floor_y+1.01,feet.y+out.y*.23))!=null
func at_cover_edge() -> bool:
	return corner and pick>=0 and pick<solids.size() and anchor().distance_squared_to(tuck)<.25

func withdraw():
	locked_at=-1
	aim_set=false
	fight.burst_count=0
	corner_peeks+=1
	set_phase(Phase.RETURN,[.26,.47,.40,.31,.25][skill])

func retry_cover_peek() -> bool:
	if not at_cover_edge() or memory<=0. or corner_peeks>=[1,1,2,3,4][skill]:return false
	if shift.length_squared()>.015:return false
	var feet=anchor()
	var peek=eye(feet+lean_out*LEAN)-Vector3.UP*.19
	if not protects(solids[pick],feet,lean_out,known) or blocked(peek,known):return false
	aim()
	return true
func approach(short_move=false):
	if skill==0:
		if not short_move:close_in()
		return false
	corner=false
	var p=anchor()
	var target=field.predicted(self)
	var distance=p.distance_to(target)
	var score=INF
	var best=-1
	var best_cell
	for i in solids.size():
		if i==pick:continue
		var b=solids[i]
		if b.size.y<1.80:continue
		if g.custom and solids.size()>64 and pos2(b.get_center()).distance_to(p)>maxf(b.size.x,b.size.z)+25.:continue
		var middle=pos2(b.get_center())
		var to_cam=target-middle
		var half=pos2(b.size)*.5
		var normal=Vector2(sign(to_cam.x),0) if abs(to_cam.x/half.x)>abs(to_cam.y/half.y) else Vector2(0,sign(to_cam.y))
		var r=abs(half.dot(normal))
		var shelter=Vector2(snap(middle-normal*(r+.95)))*.5
		var remaining=shelter.distance_to(target)
		var gain=distance-remaining
		var travel=p.distance_to(shelter)
		if travel<1.25 or remaining<2.8:continue
		if short_move:
			if remaining>10.8 or travel>12.:continue
		elif gain<1.5 or travel>distance+3:continue
		if b.intersects_segment(known,eye(shelter)-Vector3.UP*.32)==null:continue
		for side in [-1,1]:
			var slot=firing_slot(b,normal,normal.orthogonal()*side)
			if slot.is_empty():continue
			var rating=(abs(remaining-6.2) if short_move else abs(gain-7.6)*.74)+travel*.4+randf_range(0.,1.5)
			if g.mission.active and fight.active_id==5:
				# Approach a compact corner instead of exposing the SG8 in a long lane.
				rating+=absf(remaining-4.)*.8+absf(half.dot(normal.orthogonal()))*.4
			for ally in g.squad.units:
				if ally!=self and ally.pick==i and ally.corner:rating+=12.
			rating+=g.squad.director.cost(self,shelter)
			if side*side_turn>0:rating-=.37
			if rating<score:
				score=rating
				best=i
				best_cell=shelter
				tuck=slot[0]
				lean_out=slot[1]
	if best!=-1:
		pick=best
		corner=true
		corner_peeks=0
		plan(best_cell)
		if route.is_empty():
			close_in()
			return false
		set_phase(Phase.RUN)
		return true
	if not short_move:close_in()
	return false
func close_in():
	var p=anchor()
	corner=false
	var t=field.predicted(self)
	var diff=(p-t).normalized()
	if diff.length_squared()<0.1:
		diff=Vector2.UP
	var role=g.squad.director.order(slot)
	var near=t+diff*3.8
	if not role.duel:
		near+=axis*role.lane*4.5
		if absf(role.lane)<.9:near+=diff*2.25
	if p.distance_to(t)<3.2:
		near=t+diff.rotated([-1.15,1.15].pick_random())*2.1
	if not g.free_zone():
		near.y=minf(-1.4,near.y)
	if blocked(known,eye(near)):
		near=t+diff*1.14
		if not g.free_zone():
			near.y=minf(-1.35,near.y)
	if field.role==field.FLANK and field.urgent<=0 and p.distance_to(t)>4.:
		near=t+diff.rotated(1.3*signf(role.lane if role.lane!=0 else side_turn))*4.5
	if skill>=2 and fight.active_id==5:near=t+diff*2.6
	if skill==0 or field.finish>0:near=t
	if not g.free_zone():near.y=minf(-1.35,near.y)
	plan(near)
	repath=.52
	set_phase(Phase.CLOSE)
func evade():
	if skill==0 or phase in [Phase.DOWN,Phase.OPEN,Phase.HOLD_SILENT,Phase.SOUND_FAKE] or dodge_delay>0 or fight.enemy.busy():return
	if randf()>[0.,.42,.58,.73,.85][skill]:return
	dodge_delay=randf_range(1.4,2.1)-skill*.24
	dodge=randf_range(.26,.57)
	duck=skill>=2 and randf()<.48
	tilt=[-1.,1.].pick_random()
	if corner and phase==Phase.AIM and skill>=2 and randf()<.35:withdraw()

func tactics(dt,think: bool=true):
	dodge=maxf(0.,dodge-dt)
	dodge_delay=maxf(0.,dodge_delay-dt)
	decision-=dt
	if not think:return
	if skill>=2 and tracking:
		# Finish the current burst. Don't spend a clear opening swapping guns.
		if decision>0 or fight.enemy.busy() or fight.recovering or fight.enemy.backup:return
		if fight.bot_reload>0 or fight.burst_count>0 or locked_at>=0:return
		var meters=anchor().distance_to(pos2(known))
		var gun=fight.active_id
		if meters<=2.35 or (field.punish>0 and fight.bot_ammo[gun]>0 and not (gun==5 and meters>=12.)):return
		if (gun==5 and meters<12.) or (gun==2 and meters>5. and meters<21.) or (gun>=3 and gun<=4 and meters>=12.):return
		decision=1.35
		switch_for(meters)
		return
	if field.stalk or field.finish>0 or field.urgent>0 or decision>0 or phase in [Phase.OPEN,Phase.DOWN,Phase.HOLD_SILENT,Phase.SOUND_FAKE] or fight.enemy.busy() or fight.recovering:return
	decision=randf_range(1.5,2.25)-skill*.31
	if not tracking:return
	var dist=anchor().distance_to(pos2(known))
	var me=fight.enemy
	pursuing=false
	if skill>0 and me.hp<=48 and fight.backoff<=0:
		fight.retreat(self)
		return
	if holding>.33:evade()
	if me.backup or fight.bot_reload>0 or fight.bot_lockout>0 or fight.burst_count>0:return
	switch_for(dist)

func switch_for(dist):
	if g.mission.active:return
	if g.training and g.training.bot_gun>=0:return
	var desired=weapon_for_range(dist)
	if desired==fight.primary or randf()>[.0,.37,.58,.81,1.][skill]:return
	if fight.bot_ammo[desired]==0:return
	fight.primary=desired
	fight.mirror_weapon(self)
	fight.bot_lockout=maxf(fight.bot_lockout,g.gear.CHANGE[desired]*[1.,1.,.95,.8,.7][skill])
	g.radio.play("switch",.62,actor.position)
	locked_at=-1
	aim_set=false

func moving_fire(now):
	if medical_roll>.07 or fight.enemy.busy() or fight.bot_reload>0 or not clear_fire(true):
		locked_at=-1
		aim_set=false
		fight.burst_count=0
		return
	if skill<2 and not fight.ready_to_fire():return
	if fight.bot_ammo[fight.active_id]<=0 and not knife_range():return
	if locked_at<0:engage(now)
	sample_aim(now)
	if (sprinting or load_pose>=.81) and now-locked_at>=reaction_ms()*1000*([1.28,1.16,1.08,1.,.94][skill] if prone_aim else 1.):discharge(true)

func reaction_ms():
	var time=range_ms*g.gear.Attachments.ADS_TIME[fight.bot_parts.y]
	if skill<2 or field.punish<=0:return roundi(time)
	return maxi(80,roundi(time*[1.,1.,.92,.78,.68][skill]))

func gravity_step(dt):
	gravity.tick(dt)
	var center9=anchor()
	var p=Vector3(center9.x,floor_y,center9.y)
	var y=floor_y+visual_jump
	var floor_at=floor_y
	var limit=INF
	if g.terrain:
		var feet=p+Vector3.UP*visual_jump
		floor_at=g.terrain.landing_y(feet,p)
	if visual_jump<=0. and field.jump_speed<=0. and y<=floor_at+.001:
		gravity.fall_peak_y=-INF
		return
	if g.terrain:limit=maxf(y,g.terrain.ceiling(p+Vector3.UP*visual_jump)-g.terrain.HEIGHT)
	var state=gravity.step(y,field.jump_speed,floor_at,limit,dt)
	floor_y=floor_at
	visual_jump=maxf(0.,state[0]-floor_y)
	field.jump_speed=state[1]
	actor.position.y+=state[0]-y
	if not state[2]:return
	if glide.landed(field.low) or gravity.tier>0:
		if g.online():g.room.game.emit_sound(-slot-1,"land",gravity.tier)
		else:gravity.sound(actor,g.radio,gravity.tier)
	gravity.apply(fight.enemy,field.low,false)
	if fight.enemy.hp<=0:
		if g.online():
			set_phase(Phase.DOWN,1.68)
			begin_fall()
			marker.visible=false
			g.squad.progress+=1
		else:fight.fall_death(self,false,gravity.distance)

var last_move_support=0.
func safe_move(feet:Vector3,goal:Vector3,dt:float) -> Vector3:
	var world=g.terrain
	var air=visual_jump>0. or field.jump_speed>0.
	goal=gravity.steer(feet,goal,drift,air,dt)
	var bounds=g.custom.bounds.grow(-.46)
	goal.x=clampf(goal.x,bounds.position.x,bounds.end.x)
	goal.z=clampf(goal.z,bounds.position.y,bounds.end.y)
	var height=world.HEIGHT-g.Prone.DEPTH*prone_pose.weight
	var next=world.move_feet(feet,goal,height,not air)
	var support=world.landing_y(next,feet)
	last_move_support=support
	# Refuse a route that would turn a jump or a slide into a damaging fall.
	var peak=maxf(gravity.fall_peak_y,feet.y)+pow(maxf(0.,field.jump_speed),2.)/(2.*gravity.UP_G)
	if peak-support>gravity.HIGH and support<floor_y-.001:
		drift=Vector3.ZERO
		last_move_support=world.landing_y(feet,feet)
		return feet
	drift=(next-feet)/maxf(dt,.0001)
	drift.y=0.
	return next

var yield_delay=0.
func detour_actor(start,feet,height):
	if yield_delay>0. or route.size()<4 or glide.remaining>0.:return
	yield_delay=.55
	# Splice a short arc around a stationary body. Every segment still goes through normal physics.
	var idx=mini(4,route.size()-1)
	var forward=(route[idx]-start).normalized()
	if forward.is_zero_approx() or start.distance_to(route[idx])<1.65:return
	for sign_x in [1.,-1.]:
		var side=forward.orthogonal()*sign_x
		var way=[start+side*.94,start+side*.94+forward*1.42,route[idx]]
		var prev=feet
		var ok=true
		for p in way:
			var end=Vector3(p.x,prev.y,p.y)
			if not g.custom.bounds.grow(-.46).has_point(p) or not g.actor_motion(prev,end,height,self).is_equal_approx(end):
				ok=false
				break
			var next=g.terrain.move_feet(prev,end,height,true)
			if pos2(next).distance_to(p)>.08:
				ok=false
				break
			prev=next
		if ok:
			var tail=route.slice(idx+1)
			route=PackedVector2Array(way)
			route.append_array(tail)
			return

func try_bot_slide() -> bool:
	if glide.remaining>0. or glide.delay>0. or route.is_empty():return false
	if fight.enemy.limp() or fight.enemy.busy() or prone_pose.weight>.02 or visual_jump>0. or field.jump_speed>0. or climb:return false
	var speed=bot_ground_velocity.length()
	if speed<glide.SLIDE_MIN_SPEED:return false
	var start=anchor()
	var next=route[0]
	for point in route:
		next=point
		if point.distance_to(start)>.28:break
	var direction=bot_ground_velocity/speed
	if direction.dot((next-start).normalized())<.87:return false
	var feet=Vector3(start.x,floor_y,start.y)
	var tangent=Vector3(direction.x,0.,direction.y)
	var probe=feet+tangent*minf(.85,speed*.18)
	if g.terrain:
		if g.terrain.forced_low(feet) or g.terrain.forced_low(probe):return false
		var checked=g.terrain.move_feet(feet,probe,1.10,true)
		if pos2(checked).distance_to(pos2(probe))>.04:return false
	elif slide(feet,probe,.44).distance_to(probe)>.04:return false
	if not g.actor_motion(feet,probe,1.10,self).is_equal_approx(probe):return false
	if not glide.begin_slide(tangent*speed):return false
	bot_sound("skid",.92)
	return true

func update_bot_slide_pose(dt: float):
	var progress=1.-glide.remaining/glide.SLIDE
	var target=smoothstep(0.,.22,progress)*(1.-smoothstep(.70,1.,progress)) if glide.remaining>0. else 0.
	bot_slide_pose=move_toward(bot_slide_pose,target,dt*(10. if target>bot_slide_pose else 6.))

func follow(dt:float):
	glide.delay=maxf(0.,glide.delay-dt)
	yield_delay=maxf(0.,yield_delay-dt)
	if glide.remaining<=0. and prone_pose.weight<=.02 and (route_ladder or not route.is_empty()) and (g.terrain or not (tracking and skill>=2)) and try_vault(route[-1] if not route.is_empty() else anchor()):
		vault_step(dt)
		return
	var p=anchor()
	var initial=p
	var fast=true if glide.remaining>0. else field.posture(self,dt)
	var was_sliding=glide.remaining>0.
	var deliberate=phase!=Phase.SOUND_FAKE and not field.reverse and not fight.recovering and not being_dragged and field.sidestep<=0. and not corner
	if deliberate and psyche.cautious():fast=false
	var low=field.low
	if g.terrain and g.terrain.forced_low(Vector3(p.x,floor_y,p.y)):
		low=true
		fast=false
	var vmax=fight.walk_speed(fight.enemy,fast and not low)*(psyche.pace() if deliberate else 1.)
	if low:vmax*=.5
	if prone_pose.weight>.02:
		fast=false
		low=true
		vmax=minf(vmax,g.Prone.SPEED*fight.enemy.speed_scale())
	if prone_aim:momentum=0.
	if being_dragged:vmax=maxf(vmax,1.10)
	var budget=g.Travel.stride(momentum,vmax,dt)
	momentum=fight.accelerate(momentum,vmax,dt)
	if was_sliding:
		glide.advance_slide(dt)
		var start=eye(p)
		var end=start+glide.slide_motion
		p=pos2(end if g.terrain else slide(start,end,.44))
		if not g.free_zone() and p.y>-1.35:p=initial
		glide.stop_if_blocked(start,Vector3(p.x,start.y,p.y))
		momentum=glide.slide_speed
		budget=0.
	while not route.is_empty() and budget>0:
		var dest=route[0]
		var gap=p.distance_to(dest)
		p=p.move_toward(dest,budget)
		budget-=gap
		if p.distance_squared_to(dest)<.00001:
			route.remove_at(0)
	var feet=Vector3(initial.x,floor_y+visual_jump,initial.y)
	var height=1.65-lerpf(.62*crouched,1.18,prone_pose.weight)
	var desired=Vector3(p.x,feet.y,p.y)
	var goal=g.actor_motion(feet,desired,height,self)
	if not goal.is_equal_approx(desired):
		if g.terrain:detour_actor(initial,feet,height)
		glide.stop_slide()
		if route.is_empty():plan(p)
	p=pos2(goal)
	if g.terrain:
		var next=safe_move(feet,goal,dt)
		# The first sweep already cleared this exact endpoint. Recheck any
		# slide, height change or terrain correction, even on a short step.
		if (next!=desired or goal!=desired) and not g.actor_motion(feet,next,height,self).is_equal_approx(next):
			next=feet
			last_move_support=g.terrain.landing_y(feet,feet)
		if (was_sliding and pos2(next).distance_to(p)>.025) or (next.distance_squared_to(feet)<.0000001 and initial.distance_to(p)>.0001):
			glide.stop_slide()
			if not route.is_empty():plan(route[-1])
		p=pos2(next)
		actor.position.y+=next.y-feet.y
		floor_y=last_move_support
		visual_jump=maxf(0.,next.y-floor_y)
		if visual_jump<.0001:visual_jump=0.
	if g.terrain:
		var travel_velocity=Vector3(p.x-initial.x,0.,p.y-initial.y)/maxf(dt,.0001)
		climb_run_up.tick(travel_velocity,fast and not low,dt)
	if g.casings and g.casings.crossed(-slot-1 if g.online() else slot+1,Vector3(initial.x,floor_y,initial.y),Vector3(p.x,floor_y,p.y),visual_jump<=0 and (was_sliding or glide.remaining>0 or (fast and not low))):
		actor.position.x=p.x
		actor.position.z=p.y
		bot_sound("casing",1.)
	var displacement=p-initial
	bot_ground_velocity=displacement/maxf(dt,.0001) if visual_jump<=0. and field.jump_speed<=0. else Vector2.ZERO
	if displacement.length_squared()>.0000001:
		last_step=displacement.normalized()
		sprinting=g.fair() and fast and not low and glide.remaining<=0
		stride_phase=fmod(stride_phase+displacement.length()*2.48,TAU)
		walking=true
		gait+=displacement.length()*(4.25 if fight.enemy.limp() else (5.4 if low else 3.65))
		if glide.remaining<=0 and visual_jump<=0 and field.jump_speed<=0:foot_sound+=displacement.length()
		var spacing=1.27 if momentum>3.5 else .92
		if foot_sound>=spacing and glide.remaining<=0 and visual_jump<=0 and field.jump_speed<=0:
			actor.position.x=p.x+shift.x
			actor.position.z=p.y+shift.y
			if phase==Phase.SOUND_FAKE and not field.fake_step:
				field.fake_step=true
				g.squad.banter.enqueue(self,"decoy",.55)
			bot_sound("sneak" if low else ("sprint" if fast else "step"),1.)
			foot_sound-=spacing
	actor.position=Vector3(p.x+shift.x,actor.position.y,p.y+shift.y)
func visible_to_player():
	if phase==Phase.DOWN or (phase==Phase.OPEN and door_progress<=.62) or not actor.visible:return false
	var p=actor.position
	if g.cam.is_position_in_frustum(p) and not blocked(g.cam.position,p):return true
	var chest=actor.to_global(Vector3(0,-.46,0))
	return g.cam.is_position_in_frustum(chest) and not blocked(g.cam.position,chest)
func screen_contact(now):
	if visible_to_player():
		if seen_at<0 and not sampled:seen_at=now
	else:
		seen_at=-1
		sampled=false
func trigger():
	if g.climb:return
	if phase==Phase.DOWN:return
	var now=Time.get_ticks_usec()
	screen_contact(now)
	if phase==Phase.AIM and locked_at>=0 and now-locked_at>=range_ms*1000:discharge()
	if phase==Phase.DOWN or not g.gear.consume():return
	g.shots+=1
	g.cooldown=g.INTERVAL[g.active_weapon]
	fight.shell(g.cam)
	g.shoot_fx()
	var rays=g.gear.pattern(g.fire_dir,-1,g.gear.Attachments.SPREAD[g.gear.parts.y]) if g.active_weapon==5 else [g.fire_dir]
	g.bullets.fire(g,0,g.active_weapon,g.cam.position,g.fire_dir,rays)
	var group=g.bullets.rounds.back().group
	group.seen=seen_at
	group.fired=now
	group.owner=self
	if g.opt("Recoil"):
		g.cam.rotation.x=minf(1.4,g.cam.rotation.x+[.018,.008,.012,.023,.042,.074][g.active_weapon]*g.gear.Attachments.RECOIL[g.gear.parts.y])

func projectile_hit(human,zone,distance,amount,contact,r):
	if human:
		last_hit=true
		g.late+=1
		if skill==4 and g.fair() and zone>=4 and phase!=Phase.DOWN:
			field.finish=2.4
			field.next_plan=0.
			field.urgent=2.4
			field.quiet=0.
			fight.burst_count=0
			locked_at=-1
	elif not r.group.has("credited"):
		r.group.credited=true
		g.hits+=1
		if r.group.seen>=0 and r.group.fired>r.group.seen:
			g.reaction+=(r.group.fired-r.group.seen)*.000001
			attempts+=1
		g.hit_mark=.105
		g.reticle.queue_redraw()
		sampled=true
		seen_at=-1
		if g.review and g.review.active:g.review.shot(self,zone,distance)
	var alive_before=not human and fight.enemy.hp>0
	feedback=fight.strike(self,human,zone,amount,r.gun==5,contact,r.gun)
	if alive_before and fight.enemy.hp<=0 and g.review and g.review.active:
		g.review.projectile_kill(self)
	alert=.68

func needs_medical_seat():
	var body=fight.enemy
	if being_dragged or not body.dressing_leg():return false
	if body.field_dressing:return true
	return not tracking and body.quiet_time>=fight.FIELD_DRESS_DELAY and blocked(known,actor.position)

func update_prone_tactics(dt: float):
	var body=fight.enemy
	var grounded=visual_jump<=0. and field.jump_speed<=0. and not climb
	var medical_seat=needs_medical_seat()
	var staying_down=body.field_dressing and prone_pose.weight>.50
	var down=being_dragged or (not medical_seat and (staying_down or body.disabled_legs()))
	if down or body.limp():glide.stop_slide()
	prone_pose.update(dt,down,false,not down,grounded)
	prone_aim=prone_pose.weight>.25 and medical_roll<.07 and tracking and body.can_attack() and not body.lost_gun(fight.active_id) and not being_dragged and clear_fire()

func tick(dt,simulated_usec=-1):
	var sample_started=Recorder.clock()
	recorded_tick(dt, simulated_usec)
	Recorder.finish_part(1,sample_started)

func tick_scheduled(dt):
	# Move, animate and run combat timers at the existing simulation cadence.
	# Only perception and discretionary tactics have their own schedules.
	if next_tactics<0.:
		next_tactics=slot%5*TACTICS_INTERVAL/5.
		next_vision=slot%5*IDLE_SIGHT_INTERVAL/5.
	brain_time+=dt
	var think:=brain_time>=next_tactics
	if think:next_tactics=maxf(next_tactics+TACTICS_INTERVAL,brain_time+.001)
	var started=Recorder.clock()
	scheduled_brain=true
	recorded_tick(dt,-1,think)
	scheduled_brain=false
	Recorder.finish_part(1,started)

func observe_offline(dt: float):
	vision_age+=dt
	if brain_time<next_vision and cached_opponent==opponent:return
	var sight_interval:=TRACK_SIGHT_INTERVAL if tracking else IDLE_SIGHT_INTERVAL
	next_vision=maxf(next_vision+sight_interval,brain_time+.001)
	cached_opponent=opponent
	# choose_target just verified this contact before the same bot's tick.
	cached_contact=sight_point if scan_for_tick and opponent and opponent.body.hp>0 else sight_contact(true)
	observe(vision_age)
	vision_age=0.

func clear_shot_visual():
	actor_flash=0.
	trace_left=0.
	muzzle.hide()
	aim_dot.hide()
	trace.hide()

func recorded_tick(dt,simulated_usec=-1,think: bool=true):
	taunt_pose=maxf(0.,taunt_pose-dt)
	mercy_pose=maxf(0.,mercy_pose-dt)
	taunt_peek=maxf(0.,taunt_peek-dt)
	ear_shock=maxf(0.,ear_shock-dt)
	var now=Time.get_ticks_usec() if simulated_usec<0 else simulated_usec
	blade.step(dt)
	sparks_step(dt)
	trace_left=maxf(0.,trace_left-dt)
	if trace_left<=0:trace.visible=false
	actor_flash=maxf(0.,actor_flash-dt)
	muzzle.visible=actor_flash>0 and g.opt("Flash")
	vault_check=maxf(0.,vault_check-dt)
	ladder_retry=maxf(0.,ladder_retry-dt)
	if vault_left>0.:
		fight.tick(self,dt)
		vault_step(dt)
		return
	if phase==Phase.DOWN:post_down.reset()
	elif post_down.step(self,dt):return
	if scheduled_brain:observe_offline(dt)
	else:observe(dt)
	psyche.step(self,dt)
	g.squad.banter.ambient(self)
	update_prone_tactics(dt)
	if glide.remaining>0.:
		age+=dt
		walking=false
		sprinting=false
		locked_at=-1
		fight.burst_count=0
		if not fight.tick(self,dt):follow(dt)
		else:glide.stop_slide()
		return
	if tracking or memory>0 or phase!=Phase.CLOSE or route.is_empty():posting=false
	field.handle(self,dt)
	tactics(dt,think)
	age+=dt
	walking=false
	sprinting=false
	var treating=fight!=null and fight.tick(self,dt)
	if phase!=Phase.DOWN and not pleaded and wants_mercy():
		pleaded=g.squad.banter.enqueue(self,"plead",.28)
	if not treating and psyche.frozen<=0. and rescue_step(dt):treating=true
	if phase not in [Phase.DOWN,Phase.OPEN] and not treating and psyche.frozen>0.:
		treating=true
		locked_at=-1
		aim_set=false
		momentum=0.
		glide.remaining=0.
	blade.drawn=psyche.frozen<=0. and skill>=3 and tracking and actor.position.distance_to(known)<2.35 and not fight.enemy.busy() and fight.bot_reload<=0 and phase!=Phase.DOWN
	alert=maxf(0,alert-dt)
	aim_dot.visible=phase==Phase.AIM and locked_at>=0
	if aim_dot.visible:
		aim_dot.scale=Vector3.ONE*(.058+.057*clampf((now-locked_at)/(reaction_ms()*1000.0),0,1))
	if treating:
		pass
	elif psyche.guard>0. and not at_cover_edge() and phase not in [Phase.OPEN,Phase.DOWN] and not fight.recovering:
		if tracking:moving_fire(now)
		else:locked_at=-1
	elif prone_aim:
		momentum=0.
		moving_fire(now)
	elif phase==Phase.OPEN:
		if age<0.:return
		actor.show()
		door_progress=smoothstep(.1,.8,age)
		doors[door].position.y=gate_y()+door_progress*2.98
		if g.custom and door_progress>.62:
			# Step through the gate before tactics can hold the actor outside the map.
			var step_in=smoothstep(.62,1.,door_progress)
			var gate=doors[door]
			var feet=gate.position+gate.basis.z*lerpf(-1.22,.58,step_in)
			actor.position.x=feet.x+shift.x
			actor.position.z=feet.z+shift.y
		if age>=limit and not g.squad.secure_deck(self):
			approach()
	elif phase==Phase.DOWN:
		if g.mission.active:return
		if age>=limit:
			enter()
	else:
		if pos2(doors[door].position).distance_to(anchor())>2.2:
			doors[door].position.y=move_toward(doors[door].position.y,gate_y(),dt*4.0)
			marker.visible=false
		if skill>=2 and tracking and psyche.push<=0. and not corner:
			field.duel_step(self,dt)
		match phase:
			Phase.HOLD_SILENT:
				var scouting=skill>=3 and corner and memory<=0 and age>=(.48 if skill==4 else .72)
				if age>=limit or scouting:field.resume(self)
			Phase.SOUND_FAKE:
				field.fake_tick(self,dt)
			Phase.RUN:
				follow(dt)
				if route.is_empty():take_cover()
			Phase.HIDE:
				if age>=limit:
					plan(tuck)
					var end=anchor() if route.is_empty() else route[-1]
					if end.distance_to(tuck)>.8:close_in()
					else:
						route.append(tuck)
						set_phase(Phase.SWING)
			Phase.RETURN:
				if age>=limit and shift.length_squared()<=.015 and not retry_cover_peek():
					corner=false
					flank()
			Phase.SWING:
				follow(dt)
				if route.is_empty() or at_cover_edge() or (not corner and age>.16 and can_see()):
					aim()
			Phase.CLOSE,Phase.STRAFE:
				follow(dt)
				repath-=dt
				var distance=anchor().distance_to(pos2(known))
				var stop_distance=1.45 if field.finish>0 or field.stalk else (3.2 if fight.active_id==5 else 6.3)
				if skill>=2 and tracking:
					pass # Continue firing even if a wall cuts this stride short.
				elif route.is_empty() and field.reverse and phase==Phase.STRAFE:
					field.round_corner(self)
				elif route.is_empty() or (phase==Phase.CLOSE and distance<stop_distance and age>.23 and clear_fire()):
					aim()
				elif phase==Phase.CLOSE and not posting and repath<=0 and route[-1].distance_to(pos2(known))>6.5 and distance>7.:
					close_in()
			Phase.AIM:
				lock_step(now)
	var moving_contact=phase in [Phase.RUN,Phase.SWING,Phase.CLOSE,Phase.STRAFE]
	var free_shot=moving_contact or (not corner and phase not in [Phase.OPEN,Phase.DOWN,Phase.AIM,Phase.RETURN])
	if psyche.guard<=0. and free_shot and not prone_aim and not treating and skill>=2 and tracking and vault_left<=0 and not fight.enemy.busy():
		moving_fire(now)
	elif not prone_aim and not treating and skill<2 and walking and vault_left<=0 and phase in [Phase.RUN,Phase.STRAFE,Phase.CLOSE,Phase.SWING] and not field.stalk:
		moving_fire(now)
	if not walking:
		if glide.remaining>0 and not route.is_empty():plan(route[-1])
		if glide.remaining>0.:glide.stop_slide()
		glide.delay=maxf(0.,glide.delay-dt)
		bot_ground_velocity=Vector2.ZERO
	if not walking:momentum=move_toward(momentum,0.,dt*28.)
	if g.online() and g.room.coop:return
	screen_contact(now)
	if g.course!=self:return
	g.seen=seen_at
	if alert>0:g.cue.text=feedback
	if fight:fight.render(self)

func limb(node:Node3D,a:Vector3,b:Vector3):
	var d:=b-a
	node.transform=Transform3D(Basis(Quaternion(Vector3.DOWN,d.normalized())) * Basis.from_scale(Vector3(1,d.length()/.295,1)),a)
func bone(node:Node3D,start:Vector3,stop:Vector3,rest:Basis,len0:float):
	var d:=stop-start
	var face:=Basis(Quaternion(Vector3.DOWN,d.normalized()))*rest
	node.global_transform=Transform3D(face * Basis.from_scale(Vector3(1.,clampf(d.length()/len0,.81,1.25),1.)),start)
func footwork(chain,root:Node3D,j:int,sign_x:int,feet:Vector2,lean_axis:Vector2,brace:float,fall:float,leg_rest:Basis):
	var hip:=root.to_global(Vector3(sign_x*.135,-.84,0))
	if brace>.005:
		var pivot:=Vector3(feet.x,root.position.y-.84+.184*brace*brace,feet.y)
		hip=hip.lerp(pivot+Vector3(lean_axis.x,0,lean_axis.y)*sign_x*.135,brace)
	var right:=Vector3(lean_axis.x,0,lean_axis.y)
	var forward:=Vector3(-lean_axis.y,0,lean_axis.x)
	var hurt=fight.enemy.limp()
	var bad=0 if fight.enemy.damage[4]>=fight.enemy.damage[5] else 1
	var limp=hurt and j==bad
	var stance=(.31 if limp else .69) if hurt else lerpf(.54,.64,crouched)
	var cycle:float=fposmod(gait/TAU+(0. if j==0 else (.69 if hurt and bad==0 else (.31 if hurt else .5))),1.)
	var airborne:=smoothstep(stance,1.,cycle)
	var reach=(.5-cycle/stance) if cycle<stance else (airborne-.5)
	var lift:=sin(PI*airborne)
	var stride_len:float=((.31 if limp else .56) if hurt else .68)*moving_weight
	var target:Vector3=Vector3(feet.x,floor_y+.062+visual_jump,feet.y)+right*sign_x*(.179+.062*crouched)
	target+=Vector3(last_step.x,0,last_step.y)*reach*stride_len
	target+=climb_weight*(Vector3.UP*(.27+.07*sign_x)+forward*.16*sign_x)
	target.y+=moving_weight*lift*(.115 if limp else lerpf(.187,.105,crouched))
	if bot_slide_pose>0. and fall<=0. and prone_pose.weight<.02:
		var slide_weight=bot_slide_pose
		var planted:=Vector3(feet.x,floor_y+.070,feet.y)+right*sign_x*.145+Vector3(last_step.x,0.,last_step.y)*(.44 if j==0 else -.17)
		target=target.lerp(planted,slide_weight)
	if not climb_pose.is_empty() and int(climb_pose[0])==Vault.WALL_STEP and j==0:
		var t=Vault.phase(climb_pose)
		var plant=smoothstep(.27,.43,t)*(1.-smoothstep(.62,.77,t))
		var mark=Vector3(climb_pose[1],climb_pose[2]-.97,climb_pose[3])-Vault.wall_forward(climb_pose)*.075
		target=target.lerp(mark,plant)
	if fall>0:
		target=target.lerp(root.to_global(Vector3(sign_x*.235,-1.52,.036)),fall)
		target.y=maxf(floor_y+.062,target.y)
	var d:=target-hip
	var axis:=d.normalized()
	var dir:=(forward-axis*forward.dot(axis)+right*.18*sign_x).normalized()
	var depth:=sqrt(maxf(.003,.368*.368-d.length_squared()*.25))
	var knee:=(target+hip)*.5+dir*depth
	if prone_pose.weight>0. and fall<=0.:
		var crawl_knee=root.to_global(Vector3(sign_x*.18,-1.13,-.075-.055*sin(gait+j*PI)*moving_weight))
		var crawl_foot=root.to_global(Vector3(sign_x*.19,-1.53,-.082))
		crawl_knee.y=maxf(floor_y+.12,crawl_knee.y)
		crawl_foot.y=maxf(floor_y+.075,crawl_foot.y)
		knee=knee.lerp(crawl_knee,prone_pose.weight)
		target=target.lerp(crawl_foot,prone_pose.weight)
	elif visual_jump>.025 and climb_weight<=0. and fall<=0.:
		var airborne_weight:=smoothstep(.025,.42,visual_jump)
		knee+=forward*(.11+sign_x*.055)*airborne_weight
		target+=Vector3.UP*(.09+sign_x*.036)*airborne_weight-forward*.065*airborne_weight
	bone(chain[1],hip,knee,leg_rest,.35)
	bone(chain[2],knee,target,leg_rest,.35)
var fall_direction=Vector3.ZERO
var fall_force=0.
var fall_wall=false
var fall_travel=Vector3.ZERO
var fall_start:Transform3D
var settled=false
var fall_axis=Vector3.ZERO
var fall_zone=1
var fall_point=Vector3.INF

func begin_fall():
	var simulated=false
	if is_instance_valid(g.afm_physics) and not fall_point.is_finite() and g.afm_physics.falls:
		# A network DOWN snapshot or fall damage may arrive without a hit packet.
		set_death_impulse(Vector3.DOWN,.22)
	if is_instance_valid(g.afm_physics) and fall_point.is_finite():
		simulated=g.afm_physics.die(self,fall_zone,fall_point,fall_axis,fall_force)
	taunt_pose=0.
	taunt_peek=0.
	if is_instance_valid(taunt_hand):taunt_hand.hide()
	medical_roll=0.
	prone_aim=false
	classic_body.rotation.x=0.
	fight.bot_kit.hide()
	fight.treatment_ribbon.hide()
	prone_pose.reset()
	vault_left=0.
	ladder_retry=0.
	ladder_wait=0.
	ladder_retreat=false
	climb_pose=PackedFloat32Array()
	climb=null
	climb_weight=0.
	glide=preload("res://stealth.gd").new()
	field=Field.new()
	momentum=0.
	moving_weight=0.
	walking=false
	sprinting=false
	visual_jump=0.
	dodge=0.
	duck=false
	crouched=0.
	shift=Vector2.ZERO
	route.clear()
	blade.time=0.
	blade.drawn=false
	rifle.visible=false
	actor_flash=0.
	load_pose=0.
	settled=false
	fall_start=actor.transform
	fall_travel=fall_direction*lerpf(.16,.92,fall_force)
	fall_wall=false
	if not fall_direction.is_zero_approx():
		var contact=surface_contact(actor.position-Vector3.UP*.53,actor.position-Vector3.UP*.53+fall_direction*(fall_travel.length()+.43))
		if not contact.is_empty():
			fall_wall=true
			fall_travel=fall_direction*maxf(0.,(contact[0]-actor.position).dot(fall_direction)-.36)
	settled=simulated
	pose_fall()

func reset_death_pose():
	if is_instance_valid(g.afm_physics):g.afm_physics.revive(self)
	fall_point=Vector3.INF
	fall_axis=Vector3.ZERO
	fall_direction=Vector3.ZERO

func set_death_impulse(direction: Vector3,force: float,zone: int=1,point: Vector3=Vector3.INF):
	fall_axis=direction.normalized()
	fall_direction=Vector3(direction.x,0.,direction.z).normalized()
	fall_force=clampf(force,0.,1.)
	fall_zone=zone
	fall_point=point if point.is_finite() else actor.global_position-Vector3.UP*.4

# No dynamic body: DOWN disables hit tests. Seat the lowest visible mesh on the current floor.
func mesh_bottom(node):
	var bottom=INF
	if node==visual_rig or (not node.visible and not node.has_meta("legacy_joint")):return bottom
	if node is MeshInstance3D and node.mesh:
		bottom=(node.global_transform*node.get_aabb()).position.y
	for child in node.get_children():
		if child is Node3D:bottom=minf(bottom,mesh_bottom(child))
	return bottom

func pose_fall():
	if settled:return
	var impact_end=lerpf(.40,.64,fall_force)
	var f=smoothstep(.055 if fall_wall else 0.,.85 if fall_wall else impact_end,age)
	actor.transform=fall_start
	actor.position+=fall_travel*smoothstep(0.,.18 if fall_wall else impact_end,age)
	var yaw=actor.rotation.y
	var backwards=fall_direction.dot(actor.basis.z)<.18
	var tilt=-PI*.5 if backwards else PI*.5
	var recoil=sin(PI*smoothstep(.02,.25,age))*.16*fall_force
	actor.rotation=Vector3(lerpf(actor.rotation.x,tilt,f)-recoil,yaw,actor.rotation.z*(1.-f))
	actor.position.y=maxf(floor_y+.2,lerpf(floor_y+.2,fall_start.origin.y,cos(f*PI*.5)))
	if fall_wall:actor.rotation.x=lerpf(actor.rotation.x,-1.19,f)
	articulate(actor,anchor(),Vector2(cos(yaw),-sin(yaw)),0.,f,-1.,actor.basis.z)
	var bottom=mesh_bottom(actor)
	if is_finite(bottom):actor.position.y=maxf(floor_y+.01,actor.position.y+floor_y+.004-bottom)
	settled=f>=1.

func animate(dt):
	var sample_started=Recorder.clock()
	recorded_animate(dt)
	Recorder.finish_part(3,sample_started)

func recorded_animate(dt:float):
	if phase==Phase.DOWN and not fight.last_loss:
		pose_fall()
		return
	update_bot_slide_pose(dt)
	var root:=actor
	var feet=anchor()
	if medical_roll>.001:root.rotation=base_pose_rotation
	if climb:
		var yaw=atan2(last_step.x,last_step.y)
		frame_pose(Vector3(.56*climb_weight,yaw,.12*climb_weight),dt)
		load_pose=0.
		moving_weight=0.
		articulate(root,feet,Vector2(cos(yaw),-sin(yaw)),0.,0.,-1.,root.basis.z)
		return
	var want=lean_out*LEAN if phase==Phase.AIM and corner and limit<=0 else Vector2.ZERO
	if (taunt_pose>0. or taunt_peek>0.) and not fight.enemy.busy() and not g.opt("Polite") and prone_pose.weight<.15 and not walking:
		var peek=clampf(1.-absf(maxf(taunt_pose,taunt_peek)-.46)/.46,0.,1.)
		want+=pos2(root.basis.x)*side_turn*.26*peek
	if corner and phase==Phase.AIM and skill>=3 and not tracking and age<.23:
		# Brief shoulder check, tuck back, then commit to the full lean.
		want*=.83 if age<.115 else 0.
	if dodge>0 and not duck and not corner and phase!=Phase.DOWN:
		want=pos2(root.basis.x)*tilt*.285
	var lean_to=shift.move_toward(want,dt*4.25)
	var point=eye(feet+lean_to)
	if g.terrain:
		if lean_to!=Vector2.ZERO:point=g.terrain.lean(eye(feet),point)
	else:point=slide(eye(feet),point,.16)
	shift=pos2(point)-feet
	if root.position.x!=point.x or root.position.z!=point.z:
		root.position=Vector3(point.x,root.position.y,point.z)
	var toward=known-root.position
	var turn=atan2(toward.x,toward.z)
	if glide.remaining>0.:turn=atan2(glide.direction.x,glide.direction.z)
	var running=walking and phase in [Phase.SOUND_FAKE,Phase.RUN,Phase.CLOSE,Phase.SWING,Phase.STRAFE]
	moving_weight=move_toward(moving_weight,1. if running else 0.,dt*7.8)
	if running and since_seen>.2 and not fight.recovering:
		turn=lerp_angle(turn,atan2(last_step.x,last_step.y),.6 if phase!=Phase.SWING else .18)
	if fight.enemy.heal<=0. and medical_roll<=.08:
		turn=field.look(self,turn,running)
		if psyche.guard>0. and not tracking:turn+=.32*sin(psyche.clock*1.9)
		root.rotation.y=lerp_angle(root.rotation.y,turn,clampf(dt*TURN_GAIN[skill],0,1))
	var low=visual_jump<=0. and field.jump_speed<=0. and (needs_medical_seat() or field.low or phase==Phase.HIDE or (phase==Phase.HOLD_SILENT and corner) or (fight and fight.enemy.drop>.23 and fight.enemy.drop<.96))
	if g.terrain and g.terrain.forced_low(Vector3(feet.x,floor_y,feet.y)):
		low=true
		crouched=1.
	if prone_pose.weight>.02 or low:sprinting=false
	crouched=move_toward(crouched,maxf(fight.enemy.fold(),1. if low or glide.remaining>0 else 0.),dt*7.)
	if sprinting:load_pose=minf(.54,move_toward(load_pose,.54,dt*8.))
	else:
		var ready=psyche.frozen<=0. and (prone_aim or psyche.guard>0. or phase==Phase.AIM or (running and since_seen<.25)) and not fight.enemy.busy() and medical_roll<.07
		load_pose=move_toward(load_pose,1. if ready else (.54 if phase==Phase.SWING else 0.),dt*(5.+skill*.75 if prone_pose.weight>.25 else 8.))
	var limp=fight and fight.enemy.limp()
	var bounce=(.039*sin(2.*gait-1.16)-.042)*moving_weight
	var side=1. if fight.enemy.damage[4]>=fight.enemy.damage[5] else -1.
	var load_good=.5+.5*sin(gait*side-.45)
	if limp:
		bounce=(-.113+.079*load_good+.011*sin(2.*gait))*moving_weight
		var sway=Vector2(cos(root.rotation.y),-sin(root.rotation.y))*(.025+.053*load_good)*side*moving_weight
		if not corner and dodge<=0:
			shift=sway
			root.position.x=feet.x+sway.x
			root.position.z=feet.y+sway.y
	if fight:
		bounce-=.045*sin(PI*fight.enemy.flinch/.31)
		if fight.enemy.drop>0:bounce-=.22*sin(PI*fight.enemy.drop/fight.HANDOVER)
	root.position.y=floor_y+LOCK_HEIGHT+visual_jump-gravity.dip()-maxf(.47*crouched,maxf(.86*fight.enemy.fold(),.70*bot_slide_pose))+bounce-.184*shift.length_squared()/(LEAN*LEAN)
	var peek_intent=0.
	if crouched>.72 and not sprinting and visual_jump<=.02 and glide.remaining<=0. and prone_pose.weight<=.02 and not fight.enemy.busy():
		if phase==Phase.HIDE or (phase==Phase.AIM and field.incoming):peek_intent=-1.
		elif phase==Phase.AIM and (tracking or memory>0.):peek_intent=1.
	crouch_peek=move_toward(crouch_peek,g.Prone.head_depth(peek_intent)*g.Prone.EYE_LEAN_HEIGHT,dt*2.6)
	if absf(crouch_peek)>.001:
		var shift_y=Vector3.UP*crouch_peek
		if g.terrain:root.position.y=g.terrain.lean(root.position,root.position+shift_y).y
		else:root.position.y+=shift_y.y
	var slide_weight=bot_slide_pose
	var fold:float=fight.enemy.fold()
	var pitch:float=.38*fold+(.16+.035*cos(2.*gait))*moving_weight+.19*crouched*(1.-slide_weight)-.27*slide_weight
	var prone=prone_pose.weight
	if prone>0.:
		root.position.y=lerpf(root.position.y,floor_y+.32+.012*sin(gait)*moving_weight,prone)
		pitch=lerpf(pitch,1.42,prone)
	var yaw_now:float=root.rotation.y
	var lean_axis=Vector2(cos(yaw_now),-sin(yaw_now))
	var signed_lean=shift.dot(lean_axis)
	var roll:float=.16*fold+.10*bot_slide_pose-asin(clampf(signed_lean/.98,-.64,.64))+(-side*(.041+.072*load_good) if limp else .042*sin(gait))*moving_weight
	var shoulder_side=signf(signed_lean) if abs(signed_lean)>.03 else -1.
	var brace=clampf(shift.length()/LEAN,0.,1.)*(1.-prone)
	if g.terrain:toward=known-root.position
	frame_pose(Vector3(pitch,yaw_now,roll),dt)
	articulate(root,feet,lean_axis,brace,0.,shoulder_side,toward)

# Shared rig for offline AI and the authoritative poses of network players.
const SUPPORT_REACH=[.117,.282,.37,.416,.44,.37]
func articulate(root:Node3D,feet:Vector2,lean_axis:Vector2,brace:float,fall:float,shoulder_side:float,toward:Vector3):

	var fire_kick=actor_flash/.065
	if is_instance_valid(taunt_hand):taunt_hand.hide()
	var distance=max(.40,pos2(toward).length()-.29)
	var pitch=atan2(toward.y+.21,distance)
	rifle.position=Vector3(lerpf(-.132,shoulder_side*.206,brace),-.451+.237*load_pose,.29-fire_kick*.064)+Vector3(.041*sin(gait),.025*sin(gait*2.+.3),.021*cos(gait))*moving_weight
	rifle.rotation=Vector3(.52*(1-load_pose)-pitch*load_pose-fire_kick*.125,lerpf(.33,atan2(-rifle.position.x,distance),load_pose),0)
	if sprinting:
		var shake=fight.run_sway(stride_phase)
		rifle.position+=Vector3(shake.x,shake.y,0)
		rifle.rotation.z+=.13*sin(stride_phase)
		rifle.rotation.x+=shake.y*2.
	if fight:fight.pose_bot(self)
	if climb_weight>0.:
		rifle.position.y-=.23*climb_weight
		rifle.rotation.x+=.76*climb_weight
	if prone_pose.weight>0. and fight.enemy.heal<=0.:
		rifle.position=rifle.position.lerp(Vector3(-.12,-.055,.12),prone_pose.weight)
		rifle.rotation.x-=base_pose_rotation.x*prone_pose.weight
	if aim_set and load_pose>.8:
		var delta=root.to_local(solution)-rifle.position
		rifle.rotation.y=atan2(delta.x,delta.z)
		rifle.rotation.x=-atan2(delta.y,Vector2(delta.x,delta.z).length())-fire_kick*.11
	var holstered=fight.enemy.heal>0. or medical_roll>.10 or not climb_pose.is_empty()
	if fight.gun_holder:
		fight.gun_holder.visible=not blade.active() and not holstered and not fight.enemy.unarmed() and not fight.enemy.lost_gun(fight.active_id) and fight.enemy.drop<=0.
	if is_instance_valid(fight.twin_holder):fight.twin_holder.visible=fight.gun_holder.visible
	if blade.active():
		blade.show_on(rifle,false)
		rifle.position=Vector3(-.26+.51*blade.arc(),-.31,.33+.22*blade.arc())
		rifle.rotation=Vector3(-.3,-.63+1.39*blade.arc(),.42)
		aim_dot.visible=false
	elif is_instance_valid(blade.model):blade.model.visible=false
	var leg_rest:=Basis(Vector3.UP,root.rotation.y)
	for j in 2:
		footwork(joints[j],root,j,-1 if j==0 else 1,feet,lean_axis,brace,fall,leg_rest)
	var reverse=fight.enemy.left or (brace>.45 and shoulder_side>0)
	var reach:float=.45 if not fight else SUPPORT_REACH[fight.active_id]
	var grip_frame:=rifle.transform
	for j in 2:
		var sign_x=-1 if j==0 else 1
		var shoulder=Vector3(.304*sign_x,-.365,.04*sign_x*cos(gait)*moving_weight)
		var support=(j==1)!=reverse
		var palm:=grip_frame*Vector3(0,-.06,reach if support else 0.)
		if blade.active() and support:palm=shoulder+Vector3(0,-.34,.21)
		elif fight:palm=fight.palm_pos(self,j,palm,shoulder)
		if not climb_pose.is_empty():
			var t=Vault.phase(climb_pose)
			var both=smoothstep(0.,.24,t)*(1.-smoothstep(.82,1.,t))
			var feet_world=Vector3(feet.x,floor_y+visual_jump,feet.y)
			var grip=root.to_local(Vault.hand_target(climb_pose,feet_world,sign_x))
			palm=palm.lerp(shoulder+(grip-shoulder).limit_length(.65),both)
		elif climb_weight>0. and support:
			var grip=Vector3(sign_x*.31,-.71,.45)
			if climb:grip=root.to_local(climb.grip)+Vector3(sign_x*.28,.03,0)
			palm=palm.lerp(shoulder+(grip-shoulder).limit_length(.65),climb_weight)
		var gesturing=taunt_pose>0. and not g.opt("Polite") and support and not fight.enemy.arm_disabled(2+j) and not fight.enemy.busy() and not blade.active() and prone_pose.weight<.15
		if gesturing:
			var wave=smoothstep(0.,.16,taunt_pose)*(1.-smoothstep(.70,.92,taunt_pose))
			palm=palm.lerp(Vector3(sign_x*.32,-.18,.35),wave)
			if wave>.48:show_taunt_hand(palm,sign_x)
		var elbow=(shoulder+palm)*.5+Vector3(sign_x*.085,-.16+.05*load_pose,-.034)
		if prone_pose.weight>0. and fight.enemy.heal<=0.:
			var crawl=sin(gait+j*PI)*moving_weight
			var planted=Vector3(sign_x*.34,-.25-crawl*.075,.13+absf(crawl)*.04)
			elbow=elbow.lerp(planted,prone_pose.weight)
			if fight.enemy.unarmed():palm=palm.lerp(Vector3(sign_x*.24,-.06-crawl*.18,.15),prone_pose.weight)
		if mercy_pose>0. and not g.opt("Polite") and fight.enemy.heal<=0. and moving_weight<.36:
			var plead_weight=smoothstep(0.,.55,mercy_pose)*(1.-smoothstep(2.25,2.8,mercy_pose))
			var raised=Vector3(sign_x*.36,-.23,.25) if not fight.enemy.arm_disabled(2+j) else Vector3(sign_x*.33,-.47,.19)
			palm=palm.lerp(raised,plead_weight)
			elbow=elbow.lerp((shoulder+raised)*.5+Vector3(sign_x*.065,-.09,0),plead_weight)
		limb(limbs[j][0],shoulder,elbow)
		limb(limbs[j][1],elbow,palm)
	# Authority still computes limb transforms for shot volumes.
	if g.room and g.room.server_only:return
	drive_rig()
	g.floor_mat.set_shader_parameter("foot",Vector3(feet.x,1.0,feet.y))
	g.floor_mat.set_shader_parameter("height_scale",clampf(root.position.y/LOCK_HEIGHT,.04,1.03))

static func adjusted_ms(base_ms,tier):
	return maxi(80,roundi([1.35,1.,.8,.64,.50][clampi(int(tier),0,4)]*int(base_ms)))

func knife_range():
	return skill>=3 and actor.position.distance_to(sight_point)<=Blade.REACH and clear_fire()

func weapon_for_range(d):
	if skill>=2 and d<=7.5 and fight.bot_ammo[5]>0:return 5
	if d<3.4:return 0
	if d<10.:return 1
	if d<18.:return 2
	return 3 if d<28. else 4
