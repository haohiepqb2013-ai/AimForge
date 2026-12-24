extends RefCounted
# Stateless geometry query, shared by local play, AI and the authoritative pawn.
const MIN_VAULT_H=.45
const MAX_VAULT_H=1.55
const REACH=1.05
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

static func top_at(world,p):
	var high=p+Vector3.UP*MAX_VAULT_H
	# Sample solid supports only. A ramp, railing or painted line is not a ledge.
	var y=-INF
	for b in world.boxes:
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

static func try_vault(world,bounds,feet,forward):
	if not world or world.forced_low(feet) or not world.clear_body(feet):return null
	var dir=Vector3(forward.x,0,forward.z).normalized()
	if dir.length_squared()<.99:return null
	var near=0.
	var top=-INF
	for i in range(1,roundi(REACH/SAMPLE)+1):
		var y=top_at(world,feet+dir*(i*SAMPLE))
		if y<feet.y+MIN_VAULT_H-.0001:continue
		near=i*SAMPLE
		top=y
		break
	if near==0. or near>REACH+.0001:return null
	var far=near
	while far-near<=THIN+SAMPLE*.5 and absf(top_at(world,feet+dir*far)-top)<.04:
		far+=SAMPLE
	var arc=Arc.new()
	arc.start=feet
	arc.grip=feet+dir*near
	arc.grip.y=top
	# An inclusive test on both faces can add one sample to a 1 m box.
	arc.mantle=far-near>THIN+.001 and absf(top_at(world,feet+dir*(near+THIN+.0001))-top)<.04
	arc.duration=MANTLE_TIME if arc.mantle else VAULT_TIME
	arc.crest=top+.055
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
