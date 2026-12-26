extends RefCounted
# Per-life decisions. Positions come exclusively from the controller's own observations.
const PATIENCE=[0.,0.,.95,1.55,2.15]
const NORMAL=0
const DECOY=1
const FLANK=2
var role=NORMAL
var priority=0
var attention=0.
var pending=""
var urgent=0.
var next_plan=0.
var listen_cd=0.
var quiet=0.
var finish=0.
var fake_cd=0.
var fake_origin=Vector2.ZERO
var fake_side=Vector2.ZERO
var fake_step=false
var reverse=false
var jump_cd=0.
var jump_speed=0.
var low=false
var stalk=false
var check_gap=0.
var gap=false
var aim_leg=false
var follow_up=false
var punish=0.
var strafe_time=0.
var sidestep=0.
var crouch_time=0.
var cover_id=-1
var cover_side=Vector2.ZERO
var cover_normal=Vector2.ZERO
var quick_cover=false

var lead=Vector2.ZERO
var heard_step=Vector2.ZERO
var step_age=10.
var turn_time=0.
var bearing=0.
var escape_cd=0.
var escaping=false
var incoming=false

func seen(c,dt):
	var delta=c.pos2(c.sight_point-c.known)
	if c.tracking and dt>0:
		lead=lead.lerp((delta/dt).limit_length(5.),minf(dt*12.,1.))
	else:lead=Vector2.ZERO
	step_age=10.
	turn_time=0.

func sound(c,kind,point):
	var delta=point-c.anchor()
	bearing=atan2(delta.x,delta.y)
	turn_time=.36
	lead=Vector2.ZERO
	if kind in ["sprint","step","sneak"]:
		if step_age>.05 and step_age<.85:
			lead=((point-heard_step)/step_age).limit_length(3.)
		heard_step=point
		step_age=0.

func predicted(c):
	var base=c.pos2(c.known)
	if c.skill<2 or c.tracking or c.memory<=0 or lead.is_zero_approx():return base
	var goal=base+lead*minf(.55,.14+.1*c.skill)
	if not c.valid(Vector2i((goal*2.).round())) or c.blocked(c.known,c.eye(goal)):return base
	return goal

func look(c,yaw,running):
	if c.tracking or c.phase in [c.Phase.DOWN,c.Phase.OPEN]:return yaw
	if turn_time>0:return bearing
	if escaping:return bearing+.55*sin(c.age*7.)
	if running:return yaw
	if c.phase in [c.Phase.HOLD_SILENT,c.Phase.HIDE,c.Phase.AIM,c.Phase.RETURN]:
		# Check the exposed side, the close angle, then the far lane before peeking.
		if c.skill>=2 and c.corner and c.phase==c.Phase.HIDE:
			var edge=atan2(c.lean_out.x,c.lean_out.y)
			var stage=c.age/maxf(.01,c.limit)
			if stage<.34:return edge
			if stage<.68:return lerp_angle(edge,yaw,.55)
			return yaw
		return yaw+sin(c.age*6.4)*1.99*(1. if c.slot%2==0 else -1.)
	return yaw

func threat(c,direction=Vector3.ZERO):
	if c.phase in [c.Phase.DOWN,c.Phase.OPEN]:return
	if c.skill>=2:
		c.g.squad.cancel_taunt(c)
		if c.phase in [c.Phase.HOLD_SILENT,c.Phase.SOUND_FAKE]:
			c.corner=false
			c.aim()
	if c.can_see():
		if c.skill>=2 and escape_cd<=0:incoming=true
		return
	if direction!=Vector3.ZERO:
		bearing=atan2(direction.x,direction.z)
		turn_time=.52
	elif turn_time<=0:
		var delta=c.pos2(c.known)-c.anchor()
		bearing=atan2(delta.x,delta.y)
	if c.skill>=2 and escape_cd<=0:incoming=true

func escape(c):
	incoming=false
	escape_cd=1.65
	pending=""
	urgent=0.
	finish=0.
	c.fight.retreat(c,c.eye(c.anchor()+Vector2(sin(bearing),cos(bearing))*9.))
	if c.route.is_empty():return
	escaping=true
	if c.fight.enemy.limp() or c.fight.enemy.busy() or c.visual_jump>0 or c.glide.remaining>0:return
	var toward=(c.route[mini(2,c.route.size()-1)]-c.anchor()).normalized()
	if c.momentum>3.5 and c.glide.delay<=0 and toward.dot(c.last_step)>.45:
		c.glide.low_before=false
		if c.glide.step(0.,true,Vector3(toward.x,0,toward.y)*c.momentum,true,true):
			c.bot_sound("skid",.92)
			return
	if jump_cd<=0:
		jump_speed=5.6
		jump_cd=2.
		c.glide.quiet_jump=true

func hear(kind,distance):
	var rank=1
	if kind in ["out","drop","seat","rack"]:rank=5
	elif kind=="land" or (kind=="sprint" and distance<=10.):rank=4
	elif kind in ["shot","skid","sprint","casing"]:rank=3
	if attention>0 and rank<priority:return false
	if rank>=4 and rank>priority:next_plan=0.
	priority=rank
	attention=.72 if rank>=4 else .36
	pending=kind
	return true

func silent(c):
	return (c.skill==4 and c.fight.recovering) or (not c.fight.recovering and (quiet>0 or (role==FLANK and not c.tracking and urgent<=0)))

func listen(c):
	if c.skill<2 or role==DECOY or listen_cd>0 or c.tracking or urgent>0 or finish>0:return false
	if c.blade.time>0 or c.fight.recovering or c.fight.enemy.busy() or c.fight.bot_reload>0:return false
	if c.visual_jump>0 or jump_speed>0 or c.glide.remaining>0 or c.shift.length()>.01:return false
	c.momentum=0.
	c.foot_sound=0.
	c.dodge=0.
	c.walking=false
	c.sprinting=false
	c.fight.burst_count=0
	c.set_phase(c.Phase.HOLD_SILENT,PATIENCE[c.skill])
	listen_cd=c.limit+3.
	return true

func push(c):
	c.corner=false
	var target=c.pos2(c.known)
	if not c.g.free_zone():target.y=minf(target.y,-1.35)
	c.plan(target)
	c.set_phase(c.Phase.CLOSE)
	c.repath=.48
	next_plan=.38

func handle(c,dt):
	step_age+=dt
	turn_time=maxf(0.,turn_time-dt)
	escape_cd=maxf(0.,escape_cd-dt)
	if not c.fight.recovering:escaping=false
	punish=maxf(0.,punish-dt)
	sidestep=maxf(0.,sidestep-dt)
	crouch_time=maxf(0.,crouch_time-dt)
	if c.tracking and c.skill>=2:
		if c.phase in [c.Phase.HOLD_SILENT,c.Phase.SOUND_FAKE]:
			c.g.squad.cancel_taunt(c)
			c.aim()
		quiet=0.
		if (c.known-c.actor.position).normalized().dot(c.target_forward())>.6:
			if punish<=0:strafe_time=0.
			punish=maxf(punish,.28)
		if c.fight.recovering and not quick_cover and c.fight.enemy.drop<=0 and c.fight.recover_time>.36:
			c.fight.recovering=false
			c.fight.backoff=1.5
			escaping=false

	if incoming:
		if c.tracking:
			incoming=false
			if not c.fight.recovering:
				escape_cd=[0.,0.,1.65,1.15,.72][c.skill]
				sidestep=.25 if c.glide.delay>.2 else .42
				strafe_time=0.
				c.dodge=0.
				crouch_time=0.
				c.fight.retreat(c,c.known,true)
		else:escape(c)
	attention=maxf(0.,attention-dt)
	next_plan=maxf(0.,next_plan-dt)
	urgent=maxf(0.,urgent-dt)
	finish=maxf(0.,finish-dt)
	quiet=maxf(0.,quiet-dt)
	fake_cd=maxf(0.,fake_cd-dt)
	listen_cd=maxf(0.,listen_cd-dt)
	jump_cd=maxf(0.,jump_cd-dt)
	check_gap=maxf(0.,check_gap-dt)
	stalk=false
	if c.phase not in [c.Phase.DOWN,c.Phase.OPEN]:
		c.gravity_step(dt)
		if c.phase==c.Phase.DOWN:return
	low=false
	if attention<=0:
		pending=""
		priority=0
	if c.phase!=c.Phase.STRAFE or c.tracking:reverse=false
	if c.phase in [c.Phase.DOWN,c.Phase.OPEN] or c.fight.recovering or c.fight.enemy.busy():return
	if c.skill==4 and c.fight.enemy.hp<=40 and c.fight.backoff<=0 and (not c.tracking or c.phase==c.Phase.CLOSE):
		c.fight.retreat(c)
		return
	if c.tracking and c.skill>=2:
		pending=""
		if c.skill>=3 and c.g.free_zone() and c.actor.position.distance_to(c.known)<3.8 and role!=DECOY:
			stalk=(c.known-c.actor.position).normalized().dot(c.target_forward())>.6
		if finish>0 and next_plan<=0:push(c)
		return
	if pending!="" and next_plan<=0:
		var cue=pending
		pending=""
		var rush=punish>0 or c.skill==0 or (c.skill>=3 and cue in ["out","seat","rack"]) or (c.skill>=2 and priority==4)
		if rush:
			urgent=1.35
			quiet=0.
			if not c.tracking or c.anchor().distance_to(c.pos2(c.known))>3.:
				push(c)
				return
		if not c.tracking and (priority>=3 or c.phase==c.Phase.HOLD_SILENT or cue in ["step","sneak"]):
			next_plan=.48
			if c.skill==1:c.approach()
			else:c.close_in()
			return
	if c.phase in [c.Phase.HOLD_SILENT,c.Phase.SOUND_FAKE]:return
	if c.skill==4 and c.memory>0 and urgent<=0 and quiet<=0 and fake_cd<=0 and c.anchor().distance_to(c.pos2(c.known))<14.:
		if role!=FLANK and c.g.free_zone() and c.since_seen>.35 and not c.corner and c.visual_jump<=0 and c.glide.remaining<=0:
			if begin_fake(c):return
	if c.phase==c.Phase.AIM and not c.tracking and c.age>.34 and not c.corner and role!=DECOY:
		if c.skill>=3 and c.memory>0 and c.anchor().distance_to(c.pos2(c.known))>10.:
			c.close_in()
			return
		listen(c)

func resume(c):
	if c.corner:
		c.set_phase(c.Phase.HIDE,.44)
	else:c.close_in()

# Both legs of the feint are physical movement on walkable cells. Never inject audio.
func begin_fake(c):
	fake_cd=5.5
	var start=c.anchor()
	var side=(c.pos2(c.known)-start).normalized().orthogonal()
	if side==Vector2.ZERO:return false
	for sign_dir in [c.side_turn,-c.side_turn]:
		var vector=side*sign_dir
		var clear=true
		for i in range(-9,10):
			var point=start+vector*i*.25
			if not c.valid(Vector2i((point*2.).round())) or not c.player_safe(c.eye(point),.42):
				clear=false
				break
		if not clear:continue
		fake_origin=start
		fake_side=vector
		fake_step=false
		c.foot_sound=0.
		c.route=PackedVector2Array([start+vector*2.1])
		c.set_phase(c.Phase.SOUND_FAKE,1.1)
		return true
	return false

func fake_tick(c,dt):
	if c.tracking:
		c.aim()
		return
	c.follow(dt)
	if fake_step or c.route.is_empty() or c.age>=c.limit:
		reverse=true
		quiet=7.
		c.route=PackedVector2Array([fake_origin-fake_side*2.2])
		c.set_phase(c.Phase.STRAFE)

func round_corner(c):
	reverse=false
	var target=c.pos2(c.known)
	var toward=(target-c.anchor()).normalized()
	c.plan(c.anchor()+toward*minf(3.,c.anchor().distance_to(target))-fake_side*1.3)
	c.repath=.6

func posture(c,dt):
	var fake=c.phase==c.Phase.SOUND_FAKE
	var near=c.anchor().distance_to(c.pos2(c.known))<8.
	var sneaking=silent(c) or stalk
	var blind=not c.tracking and near and c.memory>0 and urgent<=0 and role!=DECOY
	low=c.skill>=2 and not fake and (sneaking or (blind and not c.fight.recovering) or (c.duck and c.dodge>0))
	var fast=c.fight.recovering or c.pursuing or c.phase in [c.Phase.RUN,c.Phase.CLOSE] or (c.skill>=2 and c.phase==c.Phase.STRAFE)
	if c.skill==1 and near:fast=false
	if c.skill==1 and (sneaking or c.phase==c.Phase.HIDE):low=true
	if role==DECOY or fake:fast=true
	var breach=c.skill>=2 and c.fight.active_id==5 and c.phase==c.Phase.CLOSE and near and not sneaking
	if check_gap<=0:
		check_gap=.16
		gap=false
		if c.skill>=2 and not c.tracking and c.route.size()>=4 and c.memory>0 and c.g.free_zone():
			var ahead=c.eye(c.route[mini(5,c.route.size()-1)])
			gap=c.blocked(c.known,c.eye(c.anchor())) and not c.blocked(c.known,ahead)
	var cross_gap=gap and not sneaking and not fake and not c.fight.recovering
	var fit=not c.fight.enemy.limp() and not c.fight.enemy.busy()
	var enough_headroom=true
	if c.g.terrain and cross_gap:
		var feet=c.actor.position-Vector3.UP*c.LOCK_HEIGHT
		enough_headroom=c.g.terrain.clear_body(feet,2.14,.35) and not c.g.terrain.forced_low(feet)
	if c.skill>=3 and fit and enough_headroom and jump_cd<=0 and cross_gap and c.visual_jump<=0 and c.glide.remaining<=0 and (c.momentum<3.5 or blind):
		jump_speed=5.6
		c.glide.quiet_jump=true
		jump_cd=3.5 if c.skill==4 else 4.2
	if c.visual_jump>0 or jump_speed>0:low=true
	var slide_now=c.skill>=2 and not sneaking and not fake and not c.fight.recovering and (breach or cross_gap or (c.phase==c.Phase.RUN and c.route.size()<3) or (c.duck and c.dodge>0))
	if c.skill>=2 and ((c.tracking and c.phase==c.Phase.STRAFE) or quick_cover):
		fast=sidestep>0 or c.glide.remaining>0 or quick_cover
		if not c.fight.recovering or quick_cover:
			low=((stalk or crouch_time>0) and not fast) or c.visual_jump>0 or jump_speed>0
		slide_now=sidestep>0 and c.momentum>3.5 and c.glide.delay<=0 and c.glide.remaining<=0
		if slide_now and not c.route.is_empty():
			slide_now=(c.route[-1]-c.anchor()).normalized().dot(c.last_step)>.65
	var velocity=Vector3(c.last_step.x,0,c.last_step.y)*c.momentum
	if c.glide.step(dt,slide_now,velocity,c.visual_jump<=0 and jump_speed<=0,fit and fast):
		c.bot_sound("skid",.92)
	return fast and not low

func leg_point(c):
	if c.skill!=4 or not c.g.fair() or finish>0 or not c.tracking or c.actor.position.distance_to(c.sight_point)<2.5:return null
	for part in c.fight.volumes(c,true):
		if part[0]<4:continue
		var leg=part[1].lerp(part[2],.72)
		if not c.blocked(c.actor.position,leg) and not c.blocked(c.aim_from(),leg):
			return leg
	return null

# Short straight strides avoid snapping back to the grid on each reversal.
func duel_step(c,dt):
	var contact=c.phase!=c.Phase.STRAFE or c.corner
	c.phase=c.Phase.STRAFE
	c.corner=false
	c.pursuing=false
	c.limit=0.
	strafe_time-=dt
	if c.glide.remaining>0:return
	if not contact and strafe_time>0 and not c.route.is_empty():return
	var start=c.anchor()
	var delta=c.pos2(c.known)-start
	var forward=delta.normalized()
	var side=forward.orthogonal()
	var preferred=[6.,8.,13.,17.,21.,3.2][c.fight.active_id]
	var pressure=clampf((delta.length()-preferred)*.21,-.85,1.)
	if punish>0 or finish>0 or c.fight.active_id==5:
		pressure=1.7 if delta.length()>2.2 else .08
	if c.skill>=3 and delta.length()<=2.35:pressure=.45
	strafe_time=randf_range(.78,1.25)*[0.,0.,.78,.55,.41][c.skill]
	if sidestep>0:
		strafe_time=.29 if c.glide.delay>.2 else .7
		pressure*=.22
	elif c.skill>=3 and not c.blocked(c.actor.position-Vector3.UP*.52,c.known) and randf()<(.5 if contact else .35):
		crouch_time=randf_range(.14,.22)
	c.side_turn=-c.side_turn
	c.route.clear()
	var keep_lane=sidestep<=0 and c.skill>=3 and c.clear_fire()
	for sign_dir in [c.side_turn,-c.side_turn]:
		var stride=(side*sign_dir+forward*pressure).normalized()
		var goal=start
		for j in (13 if sidestep>0 else 9):
			var point=goal+stride*.25
			if not c.g.free_zone() and point.y> -1.35:break
			if not c.valid(Vector2i((point*2.).round())) or not c.player_safe(c.eye(point),.55):break
			if keep_lane and c.blocked(c.eye(point)-Vector3.UP*.22,c.known):break
			goal=point
		if start.distance_to(goal)<.45:continue
		c.side_turn=sign_dir
		c.route.append(goal)
		return
	# A narrow lane can leave no lateral space.
	var goal=start+forward*signf(pressure)*1.5
	if not c.g.free_zone():goal.y=minf(-1.4,goal.y)
	c.plan(goal)
	strafe_time=.22

func repeek(c):
	quick_cover=false
	if cover_id<0 or c.memory<=0:return false
	var slot=c.firing_slot(c.solids[cover_id],cover_normal,cover_side)
	if slot.is_empty():return false
	c.plan(slot[0])
	var end=c.anchor() if c.route.is_empty() else c.route[-1]
	if end.distance_to(slot[0])>.8:return false
	c.pick=cover_id
	c.corner=true
	c.tuck=slot[0]
	c.lean_out=slot[1]
	c.route.append(c.tuck)
	c.set_phase(c.Phase.SWING)
	return true
