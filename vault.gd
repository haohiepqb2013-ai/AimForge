extends RefCounted
# Stateless geometry query, shared by local play, AI and the authoritative pawn.
const MIN_VAULT_H=.45
const MAX_VAULT_H=1.55
const STANDING_REACH=1.78
const RUN_REACH=2.08
const RUN_SPEED=2.8
const PULL=1
const WALL_STEP=2
const LADDER=3
const POSE_FIELDS=5
const REACH=1.05
const RUN_GRAB=1.26
const INPUT_BUFFER=.42
const THIN=1.0
const VAULT_TIME=.44
const MANTLE_TIME=.49
const SAMPLE=.025
const PAD=.46

class Arc:
	var start:Vector3
	var finish:Vector3
	var crest:float
	var duration:float
	var mantle:bool
	var elapsed=0.
	var grip:Vector3
	var facing=Vector3.FORWARD
	var style=0

	func pose_data():
		if style==0:return PackedFloat32Array()
		return PackedFloat32Array([style+progress()*.99,grip.x,grip.y,grip.z,atan2(-facing.x,-facing.z)])

	func settle(world):
		var q=world.separate(finish)
		if q!=null and q.distance_to(finish)<.02 and absf(world.ground_y(q)-finish.y)<.001:
			return q
		return finish

	func weight():
		return sin(PI*progress())

	func support(world,p):
		return Vector3(p.x,world.ground_y(p),p.z)

	func progress():
		return clampf(elapsed/duration,0.,1.)

	func point(t):
		# Clear the near face before crossing it; descend only beyond the rear lip.
		var up=clampf(t/.31,0.,1.)
		var down=smoothstep(.69,1.,t)
		var across=smoothstep(.29,.93 if mantle else .71,t)
		var p=start.lerp(finish,across)
		p.y=lerpf(lerpf(start.y,crest,1.-(1.-up)*(1.-up)),finish.y,down)
		p.y+=.065*sin(PI*clampf((t-.31)/.38,0.,1.))
		return p

	func advance(dt):
		elapsed=minf(duration,elapsed+dt)
		return point(progress())

class PullArc extends Arc:
	var hold: Vector3

	func point(t):
		var catch_time=.34 if style==WALL_STEP else .26
		var press_end=.74 if style==WALL_STEP else .69
		var high=Vector3(hold.x,crest,hold.z)
		if t<catch_time:
			var u=t/catch_time
			var p=start.lerp(hold,smoothstep(0.,1.,u))
			if style==WALL_STEP:p.y=lerpf(start.y,hold.y,1.-pow(1.-u,2.))
			return p
		if t<press_end:return hold.lerp(high,smoothstep(catch_time,press_end,t))
		return high.lerp(finish,smoothstep(press_end,1.,t))

	func weight():
		var t=progress()
		return smoothstep(0.,.22,t)*(1.-smoothstep(.78,1.,t))

class RunUp:
	var recent=Vector3.ZERO
	var remaining=0.

	func tick(velocity: Vector3,sprinting: bool,dt: float):
		remaining=maxf(0.,remaining-dt)
		var flat=Vector3(velocity.x,0.,velocity.z)
		if sprinting and flat.length()>=RUN_SPEED:
			recent=flat
			remaining=.27

	func speed(direction: Vector3) -> float:
		var flat=Vector3(direction.x,0.,direction.z).normalized()
		return maxf(0.,recent.dot(flat)) if remaining>0. else 0.

static func phase(data):
	return fposmod(data[0],1.)/.99

static func wall_forward(data):
	return Vector3.FORWARD.rotated(Vector3.UP,data[4])

static func hand_target(data,feet: Vector3,side: int) -> Vector3:
	var outward=-wall_forward(data)
	var across=Vector3.UP.cross(outward)
	var lip=Vector3(data[1],data[2],data[3])
	var style=int(data[0])
	var t=phase(data)
	var reach=lip+across*side*(.27 if style==LADDER else .285)+outward*.036
	if style==LADDER:
		var rung_step=.26
		var level=feet.y+1.37+sin(t*TAU*5.+float(side)*PI*.5)*.19
		reach.y=minf(lip.y+.11,roundf(level/rung_step)*rung_step)
	else:
		var let_go=smoothstep(.79,.99,t)
		reach.y+=.03-.25*let_go
		reach-=outward*.12*let_go
	return reach

static func top_at(world,p:Vector3,max_height=MAX_VAULT_H) -> float:
	var high=p+Vector3.UP*max_height
	# Sample solid supports only. A ramp, railing or painted line is not a ledge.
	var y=-INF
	for b:AABB in world.boxes:
		if b.end.y<=high.y+.0001 and world.inside(b,p):y=maxf(y,b.end.y)
	for part in world.geo.nearby(p):
		if part.support and part.bounds.end.y<=high.y+.0001 and part.contains(p):
			y=maxf(y,part.bounds.end.y)
	return y

static func stable(world,p):
	if world.headroom(p)<world.CLEARANCE-.0001 or not world.clear_body(p):return false
	if world.heightfield and absf(world.soil(p)-p.y)<.01:
		var hf=world.heightfield
		# Actual triangle gradient rather than the smoothed shading normal.
		for sx in [-.01,.01]:
			for sz in [-.01,.01]:
				var x=p.x+sx
				var z=p.z+sz
				var dx=hf.ground_y(x+.001,z)-hf.ground_y(x-.001,z)
				var dz=hf.ground_y(x,z+.001)-hf.ground_y(x,z-.001)
				if Vector2(dx,dz).length()>.00201:return false
	# Check the landing patch, including cliffs smaller than a heightfield cell.
	for i in 12:
		var q=p+Vector3.RIGHT.rotated(Vector3.UP,i*TAU/12.)*world.RADIUS
		if absf(world.ground_y(q,.18)-p.y)>.1801:return false
	return true

static func run_ledge_ahead(world,feet: Vector3,look: Vector3) -> bool:
	var flat=Vector3(look.x,0.,look.z).normalized()
	if flat.is_zero_approx():return false
	for i in 11:
		var y=top_at(world,feet+flat*(.52+.19*i),RUN_REACH)
		if y>feet.y+STANDING_REACH:return true
	return false

# A grab must have a supporting top within the sampled cylinder.
# Include neighbouring bins for the maximum run-up radius and rotated ledges.
static func candidate(world,feet:Vector3,run_speed:float) -> bool:
	var reach:float=(RUN_GRAB if run_speed>=RUN_SPEED else REACH)+SAMPLE+.002
	var low:=feet.y+MIN_VAULT_H-.001
	var high:=feet.y+RUN_REACH+.001
	for b:AABB in world.boxes:
		if b.end.y>=low and b.end.y<=high and world.inside(b,feet,reach):return true
	var geo=world.geo
	var margin:=Vector3(reach,0,reach)
	var a:Vector2i=geo.bin_at(feet-margin)
	var b:Vector2i=geo.bin_at(feet+margin)
	for x in range(a.x,b.x+1):
		for z in range(a.y,b.y+1):
			var pieces=geo.bins.get(Vector2i(x,z))
			if pieces==null:continue
			for part in pieces:
				if not part.support:continue
				var box:AABB=part.bounds
				if box.end.y>=low and box.end.y<=high and world.inside(box,feet,reach):return true
	return false

static func try_vault(world,bounds,feet,forward,run_speed=0.):
	if world and not candidate(world,feet,run_speed):return null
	var arc=find_arc(world,bounds,feet,forward,run_speed)
	if arc or not world or run_speed<RUN_SPEED or not run_ledge_ahead(world,feet,forward):return arc
	for angle in [.28,-.28,.55,-.55]:
		arc=find_arc(world,bounds,feet,forward.rotated(Vector3.UP,angle),run_speed*cos(angle))
		if arc:return arc
	return null

static func find_arc(world,bounds,feet,forward,run_speed):
	if not world or world.forced_low(feet) or not world.clear_body(feet):return null
	var dir=Vector3(forward.x,0,forward.z).normalized()
	if dir.length_squared()<.99:return null
	var limit=RUN_REACH if run_speed>=RUN_SPEED else STANDING_REACH
	var reach=RUN_GRAB if run_speed>=RUN_SPEED else REACH
	var near=0.
	var top=-INF
	for i in range(1,roundi(reach/SAMPLE)+1):
		var y=top_at(world,feet+dir*(i*SAMPLE),limit)
		if y<feet.y+MIN_VAULT_H-.0001:continue
		near=i*SAMPLE
		top=y
		break
	if near==0. or near>reach+.0001:return null
	var far=near
	while far-near<=THIN+SAMPLE*.5 and absf(top_at(world,feet+dir*far,limit)-top)<.04:
		far+=SAMPLE
	var tall=top-feet.y>STANDING_REACH
	var shelf=far-near>THIN+.001 and absf(top_at(world,feet+dir*(near+THIN+.0001),limit)-top)<.04
	if top-feet.y>MAX_VAULT_H and not shelf:return null
	var grip=feet+dir*near
	grip.y=top
	var arc: Arc
	if shelf and top-feet.y>=.90:
		var across=dir.cross(Vector3.UP)
		for side in [-1,1]:
			var hand=feet+dir*(near+.095)+across*(.27*side)
			if absf(top_at(world,hand,limit)-top)>.12:return null
		var pull=PullArc.new()
		pull.style=WALL_STEP if tall else PULL
		pull.hold=feet+dir*maxf(0.,near-.49)
		pull.hold.y=feet.y+maxf(.10,top-feet.y-(1.40 if tall else 1.12))
		pull.duration=1.03 if tall else .73
		arc=pull
	else:
		arc=Arc.new()
		arc.duration=MANTLE_TIME if shelf else VAULT_TIME
	arc.start=feet
	arc.grip=grip
	arc.facing=dir
	arc.mantle=shelf
	arc.crest=top+(.095 if arc.style else .055)
	var safe=bounds.grow(-PAD)
	var advance=near+.5 if arc.mantle else far+PAD
	for i in range(13 if arc.mantle else 10):
		var end=feet+dir*(advance+i*.05)
		if not safe.has_point(Vector2(end.x,end.z)):return null
		end.y=top
		end.y=world.ground_y(end)
		if arc.mantle and absf(end.y-top)>.01:return null
		if not arc.mantle and (end.y>top-.15 or end.y<feet.y-MAX_VAULT_H):continue
		var resolved=world.separate(end)
		if resolved==null or not safe.has_point(Vector2(resolved.x,resolved.z)):continue
		end=resolved
		if absf(world.ground_y(end)-end.y)>.001 or not stable(world,end):continue
		arc.finish=end
		if clear_arc(world,safe,arc):return arc
	return null

static func clear_arc(world,safe,arc):
	for k in 81:
		var p=arc.point(k/80.)
		if not safe.has_point(Vector2(p.x,p.z)) or not world.clear_body(p) or world.headroom(p)<world.CLEARANCE-.0001:
			return false
	return true

# A walk-only graph omits isolated crate tops. Leave them by a checked short drop.
static func drop_from(world,bounds,feet,dir):
	var safe=bounds.grow(-PAD)
	for i in range(1,22):
		var edge=feet+dir*(i*.05)
		if feet.y-world.ground_y(edge)<MIN_VAULT_H:continue
		var end=edge+dir*PAD
		if not safe.has_point(Vector2(end.x,end.z)):return null
		end.y=world.ground_y(end)
		if feet.y-end.y>MAX_VAULT_H or not stable(world,end):return null
		var arc=Arc.new()
		arc.start=feet
		arc.finish=end
		arc.grip=edge
		arc.crest=feet.y+.045
		arc.duration=VAULT_TIME
		return arc if clear_arc(world,safe,arc) else null
	return null
