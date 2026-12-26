extends RefCounted

var camera: Camera3D
var body: Node3D
var body_start=Vector3.ZERO
var down_axis=Vector3.ZERO
var wall_stop=false
var force=0.
var left=0.
var time=0.
var points=[]
var midpoint=Vector3.ZERO
var first=Vector3.ZERO
var last=Vector3.ZERO

func stop(g):
	if is_instance_valid(camera):
		if camera.is_current():g.cam.make_current()
		camera.queue_free()
	camera=null
	if is_instance_valid(body):body.queue_free()
	body=null
	left=0.

func clear_angle(c,point,a,b):
	if not c or c.blocked(point,a) or c.blocked(point,b):return false
	if c.g.terrain and not c.g.terrain.clear_body(point-Vector3.UP*.14,.29,.24):return false
	var line=(a+b)*.5-point
	if line.length_squared()<.1:return false
	var forward=line.normalized()
	return forward.dot((a-point).normalized())>.74 and forward.dot((b-point).normalized())>.74

func begin(g,course,killer: Vector3,victim: Vector3,direction: Vector3,intensity: float,make_body: bool):
	if not course or not g.playing:return
	stop(g)
	first=killer-Vector3.UP*.30
	last=victim-Vector3.UP*.69
	midpoint=(first+last)*.5
	var line=Vector3(first.x-last.x,0.,first.z-last.z).normalized()
	if line.is_zero_approx():line=Vector3.FORWARD
	var side=line.cross(Vector3.UP)
	var gap=first.distance_to(last)
	var range_distance=maxf(3.2,gap*.77)
	points.clear()
	for candidate in [
		midpoint+side*range_distance+Vector3.UP*(2.0+gap*.12),
		midpoint-side*range_distance+Vector3.UP*(2.0+gap*.12),
		last-line*3.8+side*.95+Vector3.UP*2.35,
		first+line*4.-side*1.05+Vector3.UP*2.45,
		midpoint+side*range_distance*.66+Vector3.UP*(4.+gap*.25)
	]:
		if clear_angle(course,candidate,first,last):points.append(candidate)
	if points.is_empty():return
	camera=Camera3D.new()
	camera.environment=g.cam.environment
	camera.fov=69.
	camera.near=.12
	camera.far=g.cam.far
	camera.cull_mask=g.cam.cull_mask
	g.add_child(camera)
	time=0.
	left=2.15
	force=intensity
	down_axis=Vector3(direction.x,0.,direction.z).normalized()
	if make_body:
		body=g.make_actor()[0]
		for child in body.get_children():child.show()
		body.position=victim
		body.rotation.y=g.cam.rotation.y+PI
		body_start=victim
		var contact=course.surface_contact(last,last+down_axis*.98)
		wall_stop=not contact.is_empty()
	tick(g,0.)

func tick(g,dt):
	if left<=0.:return
	left-=dt
	time+=dt
	if left<=0. or not g.playing or (g.online() and g.room.game.menu):
		stop(g)
		return
	var i=mini(points.size()-1,int(time/1.07))
	var origin: Vector3=points[i]
	camera.global_position=origin
	camera.look_at(midpoint,Vector3.UP)
	camera.make_current()
	g.weapon.hide()
	g.reticle.hide()
	if is_instance_valid(g.climb_arms):g.climb_arms.hide()
	if is_instance_valid(g.blade.model):g.blade.model.hide()
	if is_instance_valid(body):
		var f=smoothstep(.04,.79,time)
		var ground=g.ground_y(body_start)
		body.position=body_start+down_axis*(.11 if wall_stop else lerpf(.17,.79,force))*smoothstep(0.,.2,time)
		body.position.y=lerpf(body_start.y,ground+.28,f)
		body.rotation.x=-1.17*f if wall_stop else -1.57*f
