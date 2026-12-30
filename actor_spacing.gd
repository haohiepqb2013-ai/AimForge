extends RefCounted

# Horizontal body clearance with vertical separation for vaults and upper floors.
const DIAMETER=.68

static func clear_step(from: Vector3,to: Vector3,height: float,bodies: Array) -> bool:
	for body in bodies:
		var center: Vector3=body[0]
		var overlap=to.y+height>center.y+.06 and to.y<center.y+body[1]-.06
		if not overlap:continue
		var start=Vector2(from.x-center.x,from.z-center.z)
		var end=Vector2(to.x-center.x,to.z-center.z)
		if end.length_squared()>=DIAMETER*DIAMETER:continue
		# Recover from an overlap introduced by a spawn on the same rung.
		# Only move vertically away from the other body, never through it.
		if start==end and from.y+height>center.y+.06 and from.y<center.y+body[1]-.06:
			if (from.y+height*.5-center.y-body[1]*.5)*(to.y-from.y)>0.:continue
		# Allow a body that spawned in contact to walk outward.
		if end.length_squared()>start.length_squared() and start.dot(end-start)>=0.:continue
		return false
	return true

static func move(from: Vector3,to: Vector3,height: float,bodies: Array) -> Vector3:
	if bodies.is_empty():return to
	var steps=maxi(1,ceili(from.distance_to(to)/.10))
	var step=(to-from)/steps
	var point=from
	for i in steps:
		var next=point+step
		if clear_step(point,next,height,bodies):
			point=next
			continue
		next=point+Vector3(0.,step.y,0.)
		if clear_step(point,next,height,bodies):point=next
		for slide in [Vector3(step.x,0.,0.),Vector3(0.,0.,step.z)]:
			next=point+slide
			if clear_step(point,next,height,bodies):point=next
	return point
