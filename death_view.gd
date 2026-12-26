extends RefCounted

const NEAR=.12
const CLEARANCE=.26
var camera: Camera3D
var cover: ColorRect
var body: Node3D
var local_ragdoll=false
var body_start=Vector3.ZERO
var down_axis=Vector3.ZERO
var wall_stop=false
var force=0.
var active=false
var seen_network_down=false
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
	if is_instance_valid(cover):cover.queue_free()
	cover=null
	if is_instance_valid(body):body.queue_free()
	body=null
	if local_ragdoll and is_instance_valid(g.afm_physics):g.afm_physics.release(g.afm_physics.local_actor)
	local_ragdoll=false
	active=false
	seen_network_down=false

func waiting(g) -> bool:
	return active and (not g.online() or g.room.solo)

func segment_clear(c,a: Vector3,b: Vector3) -> bool:
	if c.blocked(a,b):return false
	if c.g.terrain:
		for piece in c.g.terrain.geo.camera_occluders:
			if not piece.hit(a,b).is_empty():return false
	if c.g.online() and c.g.room.coop:
		var forest=c.g.room.game.forest
		if forest:
			if not forest.trees.trace(a,b,[]).is_empty():return false
			if forest.grass.hides_low_target(a,b):return false
	return true

func camera_space(c,point: Vector3) -> bool:
	var terrain=c.g.terrain
	if point.y-CLEARANCE<c.g.ground_y(point):return false
	for box in c.solids:
		if box.grow(CLEARANCE).has_point(point):return false
	if not c.g.free_zone() and c.g.range_wall.grow(CLEARANCE).has_point(point):return false
	if terrain:
		var base=point-Vector3.UP*CLEARANCE
		if not terrain.clear_body(base,2.*CLEARANCE,CLEARANCE):return false
		for offset in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
			var sample=base+offset*CLEARANCE
			if sample.y<terrain.soil(sample):return false
		for piece in terrain.geo.camera_occluders:
			if piece.local.grow(CLEARANCE).has_point(piece.inverse*point):return false
	return true

func clear_angle(c,point: Vector3,a: Vector3,b: Vector3) -> bool:
	if not camera_space(c,point):return false
	for sample in [a,b]:
		if not camera.is_position_in_frustum(sample):return false
		if not segment_clear(c,point,sample):return false
	return true

func sees_actor(c,point: Vector3,center: Vector3,side: Vector3,fallen: bool) -> bool:
	var samples=[center,center+side*.16,center-side*.16]
	samples.append(center-Vector3.UP*.28 if fallen else center+Vector3.UP*.26)
	var visible_samples=0
	for sample in samples:
		if camera.is_position_in_frustum(sample) and segment_clear(c,point,sample):visible_samples+=1
	return visible_samples>=3

func choose_angle(g,c,side: Vector3,candidates: Array) -> bool:
	var backup=[]
	var victim_floor=Vector3(last.x,g.ground_y(last)+.28,last.z)
	for point in candidates:
		if not camera_space(c,point):continue
		camera.global_position=point
		camera.look_at(midpoint,Vector3.UP)
		if clear_angle(c,point,first,last) and sees_actor(c,point,first,side,false) and sees_actor(c,point,victim_floor,side,true):
			points.append(point)
			return true
		if backup.is_empty():backup=choose_victim_angle(c,point,victim_floor,side)
	for sign_dir in [-1.,1.]:
		if not backup.is_empty():break
		var point=victim_floor+side*sign_dir*1.45+Vector3.UP*1.50
		if camera_space(c,point):backup=choose_victim_angle(c,point,victim_floor,side)
	if backup.is_empty():return false
	camera.global_position=backup[0]
	camera.look_at(backup[1],Vector3.UP)
	return true

func choose_victim_angle(c,point: Vector3,victim_floor: Vector3,side: Vector3) -> Array:
	var aim=last.lerp(victim_floor,.5)
	if point.distance_squared_to(aim)<.16:return []
	camera.global_position=point
	camera.look_at(aim,Vector3.UP)
	if not sees_actor(c,point,victim_floor,side,true):return []
	return [point,aim]

func show_cover(g):
	cover=ColorRect.new()
	cover.color=Color("#111820")
	cover.mouse_filter=Control.MOUSE_FILTER_IGNORE
	cover.z_index=30
	g.ui.add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var message=Label.new()
	message.text="Bạn bị hạ
Space xem kết quả" if waiting(g) else "Bạn bị hạ
Di chuột để quan sát"
	message.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	message.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	message.mouse_filter=Control.MOUSE_FILTER_IGNORE
	message.add_theme_font_size_override("font_size",22)
	cover.add_child(message)
	message.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func begin(g,course,killer: Vector3,victim: Vector3,direction: Vector3,intensity: float,make_body: bool,zone: int=1,point: Vector3=Vector3.INF):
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
	var candidates=[
		first+line*2.8+side*.9+Vector3.UP*1.45,
		first+line*2.8-side*.9+Vector3.UP*1.45,
		midpoint+side*range_distance+Vector3.UP*(2.0+gap*.12),
		midpoint-side*range_distance+Vector3.UP*(2.0+gap*.12),
		last-line*3.8+side*.95+Vector3.UP*2.35,
		first+line*4.-side*1.05+Vector3.UP*2.45,
		midpoint+side*range_distance*.66+Vector3.UP*(4.+gap*.25)
	]
	camera=Camera3D.new()
	camera.environment=g.cam.environment
	camera.fov=69.
	camera.near=NEAR
	camera.far=g.cam.far
	camera.cull_mask=g.cam.cull_mask
	g.add_child(camera)
	time=0.
	active=true
	if not choose_angle(g,course,side,candidates):show_cover(g)
	force=intensity
	down_axis=Vector3(direction.x,0.,direction.z).normalized()
	if make_body and is_instance_valid(g.afm_physics):
		local_ragdoll=g.afm_physics.die_local(course,zone,point if point.is_finite() else victim,direction,intensity)
	if make_body and not local_ragdoll:
		body=g.make_actor()[0]
		for child in body.get_children():child.show()
		body.position=victim
		body.rotation.y=g.cam.rotation.y+PI
		body_start=victim
		var contact=course.surface_contact(last,last+down_axis*.98)
		wall_stop=not contact.is_empty()
	tick(g,0.)

func tick(g,dt):
	if not active:return
	if not g.playing:
		stop(g)
		return
	time+=dt
	camera.make_current()
	if waiting(g):g.cue.text="Bạn bị hạ  •  Space xem kết quả"
	else:g.cue.text="Quan sát  •  Di chuột hoặc dùng phím để điều khiển"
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
