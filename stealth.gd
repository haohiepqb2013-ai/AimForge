extends RefCounted
# Shared by the local controller and host simulation. Direction is fixed at entry.
const WALK=2.1
const RUN=5.05
const ACCEL=28.
static var integrated:bool=not OS.get_cmdline_user_args().has("--legacy-stride")

# Keep end velocity for the next tick. Only integrate the accelerating
# portion until the speed cap, then travel at the cap for the remainder.
static func stride(initial:float,limit:float,dt:float)->float:
	if dt<=0.:return 0.
	if initial>=limit:return limit*dt
	if not integrated:return minf(limit,initial+ACCEL*dt)*dt
	var rise:=minf(dt,(limit-initial)/ACCEL)
	return initial*rise+.5*ACCEL*rise*rise+limit*(dt-rise)
const SLIDE=.58
const SLIDE_MIN_SPEED=3.5
const SLIDE_DRAG=7.6
var direction=Vector3.ZERO
var slide_speed=0.
var slide_motion=Vector3.ZERO
var remaining=0.
var delay=0.
var low_before=false
var quiet_jump=false

# C is a physical edge for a slide, even when Shift overrides the stance.
# A low ceiling keeps the stance low until the feet clear the overhang.
static func wants_low(request,run,terrain,feet):
	if terrain and terrain.forced_low(feet):return true
	return request and not run

func step(dt,low,previous,grounded,can_slide):
	delay=maxf(0.,delay-dt)
	if not grounded or not can_slide:stop_slide()
	var start=low and not low_before and grounded and can_slide and begin_slide(previous)
	low_before=low
	advance_slide(dt)
	return start

func begin_slide(previous: Vector3) -> bool:
	var horizontal=Vector3(previous.x,0.,previous.z)
	var speed=horizontal.length()
	if remaining>0. or delay>0. or speed<SLIDE_MIN_SPEED:return false
	direction=horizontal/speed
	slide_speed=minf(speed,RUN)
	remaining=minf(SLIDE,slide_speed/SLIDE_DRAG)
	delay=1.65
	return true

func advance_slide(dt: float):
	var time=minf(dt,remaining)
	var next_speed=maxf(0.,slide_speed-SLIDE_DRAG*time)
	slide_motion=direction*((slide_speed+next_speed)*.5*time)
	remaining=maxf(0.,remaining-time)
	slide_speed=next_speed if remaining>0. else 0.

func stop_slide():
	remaining=0.
	slide_speed=0.
	slide_motion=Vector3.ZERO

func stop_if_blocked(from: Vector3,to: Vector3):
	var actual=Vector3(to.x-from.x,0.,to.z-from.z)
	if slide_motion.distance_to(actual)>.025:stop_slide()

func velocity():
	return direction*slide_speed

func landed(low):
	var noisy=not (quiet_jump or low)
	quiet_jump=false
	return noisy

static func surface(theme,point,zones):
	for zone in zones:
		if zone[0].has_point(Vector2(point.x,point.z)):return zone[1]
	if theme in [1,4] and absf(point.x)>4.:return "grass"
	return "stone"

static func ground(game,point):
	if game.terrain:
		var material=game.terrain.surface_at(point)
		if material!="":return game.custom.MATERIALS[material]
	return surface(game.custom.theme if game.custom else game.current_map,point,game.custom.surfaces if game.custom else [])

# One arena-local spatial hash. Only occupied cells and cooldowns are retained.
class Casings:
	const CELL=1.5
	const LIMIT=6
	const LIFE=45.
	var cells={}
	var ready={}
	var now=0.
	var mesh
	var dirty=false
	var expires=INF

	var terrain
	var anchors={}
	var airborne=[]
	var next_shell=0

	func _init(arena,site=null):
		terrain=site
		mesh=MultiMeshInstance3D.new()
		mesh.name="VoDan"
		arena.add_child(mesh)
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var batch=MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.use_colors=true
		var shell=CylinderMesh.new()
		shell.top_radius=.0072
		shell.bottom_radius=.0082
		shell.height=.042
		shell.radial_segments=8
		var brass=StandardMaterial3D.new()
		brass.vertex_color_use_as_albedo=true
		brass.roughness=.37
		brass.metallic=.67
		shell.material=brass
		batch.mesh=shell
		mesh.multimesh=batch
		for i in 12:
			var falling=MeshInstance3D.new()
			falling.mesh=shell
			falling.material_override=brass.duplicate()
			falling.material_override.albedo_color=Color("#c8a36a")
			falling.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			arena.add_child(falling)
			falling.hide()
			airborne.append({"node":falling,"time":0.})

	func cell(p):
		var tile=Vector2i(floori(p.x/CELL),floori(p.z/CELL))
		if not terrain:return tile
		var feet=Vector3(p.x,terrain.ground_y(p),p.z)
		var slope=terrain.slope_at(feet)
		var layer=-1-terrain.ramps.find(slope) if slope else roundi(feet.y*100.)
		if terrain.heightfield and is_equal_approx(feet.y,terrain.soil(feet)):layer=-1000
		return Vector3i(tile.x,tile.y,layer)

	func clear():
		cells.clear()
		anchors.clear()
		ready.clear()
		expires=INF
		dirty=false
		mesh.multimesh.visible_instance_count=0
		for record in airborne:
			record.time=0.
			record.node.hide()

	func drop(p):
		var record=airborne[next_shell]
		next_shell=(next_shell+1)%airborne.size()
		var angle=next_shell*2.39996
		record.merge({"time":.93,"pos":p+Vector3(cos(angle)*.24,1.22,sin(angle)*.24),
			"velocity":Vector3(cos(angle)*.87,.62,sin(angle)*.87),"floor":p.y,"spin":angle},true)
		var key=cell(p)
		if terrain:anchors[key]=Vector3(p.x,terrain.ground_y(p),p.z)
		var item=cells.get(key,Vector2(0,0))
		item.x=minf(12.,item.x+1.)
		item.y=now+LIFE
		cells[key]=item
		expires=minf(expires,item.y)
		dirty=true

	func crossed(who,a,b,rushing):
		if not rushing or cells.is_empty() or ready.get(who,0.)>now or a.distance_squared_to(b)<.0000001:return false
		var steps=maxi(1,ceili(a.distance_to(b)/.25))
		for i in steps+1:
			var item=cells.get(cell(a.lerp(b,float(i)/steps)),Vector2.ZERO)
			if item.x>=LIMIT and item.y>now:
				ready[who]=now+.6
				return true
		return false

	func tick(dt):
		for record in airborne:
			if record.time<=0.:continue
			record.time=maxf(0.,record.time-dt)
			record.velocity.y-=9.80665*dt
			record.pos+=record.velocity*dt
			if record.pos.y<=record.floor+.008:
				record.pos.y=record.floor+.008
				record.velocity=Vector3(record.velocity.x*.49,absf(record.velocity.y)*.31,record.velocity.z*.49)
			record.node.position=record.pos
			record.node.rotation=Vector3(record.time*8.+record.spin,record.spin,record.time*12.)
			record.node.visible=record.time>0.
		now+=dt
		if now>=expires:
			expires=INF
			for key in cells.keys():
				if cells[key].y<=now:
					cells.erase(key)
					anchors.erase(key)
					dirty=true
				else:expires=minf(expires,cells[key].y)
		if not dirty:return
		dirty=false
		var batch=mesh.multimesh
		var count=0
		for item in cells.values():count+=int(item.x)
		if batch.instance_count<count:batch.instance_count=maxi(48,count*2)
		batch.visible_instance_count=count
		var idx=0
		for key in cells:
			var item=cells[key]
			for j in int(item.x):
				var theta=2.39996*j
				var local=Vector2(.75,.75)+Vector2.from_angle(theta)*(.18+.038*j)
				var p=Vector2(key.x,key.y)*CELL+local
				var y=0.
				if terrain:
					var ref=anchors[key]
					var slope=terrain.slope_at(ref)
					var h=slope.top(p) if slope else ref.y
					if key.z==-1000:h=terrain.heightfield.ground_y(p.x,p.y)
					var candidate=Vector3(p.x,h,p.y)
					if cell(candidate)!=key:
						p=Vector2(ref.x,ref.z)+(local-Vector2(.75,.75))*.2
						h=slope.top(p) if slope else ref.y
						if key.z==-1000:h=terrain.heightfield.ground_y(p.x,p.y)
						if cell(Vector3(p.x,h,p.y))!=key:
							p=Vector2(ref.x,ref.z)
							h=ref.y
					y=h
				var axis=Basis(Vector3.UP,theta)*Basis(Vector3.RIGHT,PI*.5)
				batch.set_instance_transform(idx,Transform3D(axis,Vector3(p.x,y+.008,p.y)))
				batch.set_instance_color(idx,Color("ffb52e") if item.x>=LIMIT else Color("b69254"))
				idx+=1

# The host and clients evaluate the same path from the verified spawn and yaw.
class Entry:
	var gate
	var gate_y=0.
	var field
	var start
	var end
	var temporary=false
	var done=false
	func _init(g,point,yaw):
		field=g.terrain.heightfield if g.terrain else null
		end=point
		var back=Vector3.BACK.rotated(Vector3.UP,yaw)
		var dist=2.6
		if g.mode==4:
			for leaf in g.course.doors:
				var delta=leaf.position-point
				delta.y=0.
				if delta.dot(back)<.5 or delta.length()>5.1 or delta.cross(back).length()>.12:continue
				if leaf.basis.z.dot(back)>-.95 or not free_path(g,point,back,delta.length()):continue
				gate=leaf
				dist=delta.length()+1.22
				break
		if not gate:
			if g.mode==4:
				while dist>.2 and not free_path(g,point,back,dist):dist-=.15
			temporary=true
			gate=g.art(g.arena,"gate")
			gate.position=point+back*dist*.52
			gate.rotation.y=yaw+PI
		start=point+back*dist
		if field:gate_y=field.ground_y(gate.position.x,gate.position.z)
		gate.position.y=gate_y

	func free_path(g,p,back,d):
		for i in range(1,ceili(d/.15)+1):
			if not g.course.player_safe(p+back*minf(d,.15*i),.36):return false
		return true

	func sample(t):
		if done:return end
		gate.position.y=gate_y+2.98*smoothstep(.02,.43,t)
		if t>=1.:
			done=true
			if temporary:gate.queue_free()
			else:gate.position.y=gate_y
			return end
		var k=smoothstep(.29,1.,t)
		var point=start.lerp(end,k)
		if field:point.y=field.ground_y(point.x,point.z)
		return point+Vector3.UP*.035*sin(k*TAU*3.)*sin(k*PI)
