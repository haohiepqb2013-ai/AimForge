extends Node3D
## Cosmetic articulated bodies. The AFM animation remains the source for gameplay.
const Head=preload("res://classic_head.gd")
const LIVE_SLOTS=4
const TRAINING_CORPSES=10
const MISSION_CORPSES=15
const PARENT=[-1,0,0,2,0,4,0,6,0,8]
const ZONE=[1,0,2,2,3,3,4,4,5,5]
const LENGTH=[.46,.24,.27,.27,.27,.27,.33,.33,.33,.33]
const RADIUS=[.17,.11,.065,.061,.065,.061,.086,.082,.086,.082]
const LIMIT=[PI,1.10,1.85,1.45,1.85,1.45,1.36,1.25,1.36,1.25]
@export var stiffness=52.
@export var damping=12.
@export var max_angular_accel=95.
@export var gravity=9.8
@export var impulse_scale=1.
@export var soft_time=.30

class Link:
	var mesh: MeshInstance3D
	var original: MeshInstance3D
	var shown=false
	var pivot=Vector3.ZERO
	var attach=Vector3.ZERO
	var rest=Quaternion.IDENTITY
	var rotation=Quaternion.IDENTITY
	var omega=Vector3.ZERO
	var offset=Transform3D.IDENTITY
	var tip=Vector3.ZERO

class Puppet:
	var sim
	var links: Array[Link]=[]
	var bands: Array[MeshInstance3D]=[]
	var owner: Node3D
	var course
	var local_copy=false
	var corpse_id=0
	var dead=false
	var sleeping=false
	var age=0.
	var remaining=0.
	var softness=0.
	var hit_link=0
	var speed=Vector3.ZERO

var game
var slots: Array[Puppet]=[]
var local_actor: Node3D
var local_parts: Array[MeshInstance3D]=[]
var head_cache={}
var corpse_seq=0
var falls

func _exit_tree():
	if falls:falls.dispose()

func setup(g):
	game=g
	for i in corpse_limit()+LIVE_SLOTS:
		var row=Puppet.new()
		for index in ZONE.size():
			var link=Link.new()
			link.mesh=MeshInstance3D.new()
			link.mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(link.mesh)
			link.mesh.hide()
			row.links.append(link)
		for i_band in 3:
			var band=MeshInstance3D.new()
			band.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var parent=row.links[4].mesh if i_band==0 else row.bands[0]
			parent.add_child(band)
			band.hide()
			row.bands.append(band)
		slots.append(row)
	var source=g.make_actor()
	local_actor=source[0]
	var joints=source[1]
	local_actor.hide()
	local_parts.assign([local_actor.get_child(0),local_actor.get_child(0),
		g.art(local_actor,"upper"),g.art(local_actor,"lower"),
		g.art(local_actor,"upper"),g.art(local_actor,"lower"),
		joints[0][1],joints[0][2],joints[1][1],joints[1][2]])
	g.course.fight.tint_uniform(local_parts,int(g.visual("Skin")))
	prepare_mesh(local_parts[0].mesh)
	if not OS.get_cmdline_user_args().has("--old-fall"):
		falls=preload("res://afm_fall.gd").new()
		falls.setup(self)

func warm_draw(camera: Camera3D,source):
	var row=slots[0]
	if is_instance_valid(row.owner):return
	var parts=actor_parts(source) if source else local_parts
	var full_mesh=source.classic_full_mesh if source else local_parts[0].mesh
	prepare_mesh(full_mesh)
	for i in row.links.size():
		var mesh=row.links[i].mesh
		mesh.mesh=head_cache[full_mesh][1-i] if i<2 else parts[i].mesh
		mesh.material_override=parts[i].material_override
		var offset=Vector3(float(i%5-2)*.17,float(i/5)*.20-.12,-1.25)
		mesh.global_transform=Transform3D(camera.global_basis.scaled_local(Vector3.ONE*.16),camera.to_global(offset))
		mesh.show()

func finish_warm():
	if is_instance_valid(slots[0].owner):return
	for link in slots[0].links:link.mesh.hide()

func prepare_mesh(mesh: ArrayMesh):
	if mesh and not head_cache.has(mesh):
		if game.classic_head_cache.has(mesh):
			head_cache[mesh]=game.classic_head_cache[mesh]
		else:
			head_cache[mesh]=Head.split(mesh)
			game.classic_head_cache[mesh]=head_cache[mesh]

func actor_parts(course) -> Array:
	return [course.classic_body,course.classic_body,
		course.limbs[0][0],course.limbs[0][1],course.limbs[1][0],course.limbs[1][1],
		course.joints[0][1],course.joints[0][2],course.joints[1][1],course.joints[1][2]]

func find(root: Node3D):
	for row in slots:
		if row.owner==root:return row
	return null

func release(root: Node3D):
	var row=find(root)
	if row:retire(row)

func corpse_limit() -> int:
	return MISSION_CORPSES if game.mission.active or (game.online() and game.room.coop and game.room.drill<0) else TRAINING_CORPSES

func revive(course):
	var row=find(course.actor)
	if row and row.corpse_id>0:
		if falls:falls.stop(row.sim)
		row.owner=null
		row.course=null
		row.sleeping=true
		for link in row.links:link.original=null
	elif row:retire(row)
	if not course.actor.has_meta("afm_dead_pose"):return
	course.actor.remove_meta("afm_dead_pose")
	var parts=actor_parts(course)
	for i in parts.size():
		if i!=1:parts[i].visible=i==0 or (course.detached_mask&(1<<ZONE[i]))==0

func retire(row: Puppet):
	if falls:
		falls.stop(row.sim)
		for shoe in row.sim.shoes:shoe.hide()
	for i in row.links.size():
		var link=row.links[i]
		link.mesh.hide()
		if not row.local_copy and i!=1 and is_instance_valid(link.original):
			link.original.visible=not row.dead and link.shown and (row.course.detached_mask&(1<<ZONE[i]))==0
		link.original=null
	row.owner=null
	row.course=null
	row.corpse_id=0
	for band in row.bands:band.hide()

func reserve(root: Node3D,course,parts: Array,full_mesh: ArrayMesh,bits: int,local_copy: bool,lethal=false):
	var row=find(root)
	if row:retire(row)
	if not row:
		for candidate in slots:
			if candidate.corpse_id==0 and (not is_instance_valid(candidate.owner) or (candidate.sleeping and not candidate.local_copy)):
				row=candidate
				retire(row)
				break
	if not row and lethal:
		for candidate in slots:
			if not candidate.dead:
				row=candidate
				retire(row)
				break
	if not row:return null
	prepare_mesh(full_mesh)
	row.owner=root
	row.course=course
	row.local_copy=local_copy
	row.dead=false
	row.corpse_id=0
	row.sleeping=false
	row.age=0.
	row.remaining=.62
	row.softness=0.
	row.speed=Vector3.ZERO
	var head_visible=parts[0].visible
	for i in row.links.size():
		var link=row.links[i]
		link.original=parts[i]
		link.shown=(head_visible if i==1 else parts[i].visible) and (bits&(1<<ZONE[i]))==0
		var transform: Transform3D=parts[i].global_transform
		var pose=transform.basis.orthonormalized()
		var pivot=transform.origin
		if i==0:pivot=transform*Vector3(0,-.53,0)
		if i==1:pivot=transform*Vector3(0,Head.NECK_Y,0)
		link.pivot=pivot
		link.tip=pivot
		link.rotation=pose.get_rotation_quaternion()
		link.omega=Vector3.ZERO
		link.offset=Transform3D(pose,pivot).affine_inverse()*transform
		var parent=PARENT[i]
		if parent>=0:
			var previous=row.links[parent]
			link.attach=previous.rotation.inverse()*(pivot-previous.pivot)
			link.rest=(previous.rotation.inverse()*link.rotation).normalized()
		link.mesh.mesh=head_cache[full_mesh][1-i] if i<2 else parts[i].mesh
		link.mesh.material_override=parts[i].material_override
		link.mesh.global_transform=transform
		link.mesh.visible=link.shown
		if not local_copy:parts[i].hide()
	copy_team_band(row,parts[4].get_node_or_null("TeamArmband"))
	return row

func copy_team_band(row: Puppet,source: Node3D):
	for i in row.bands.size():
		var band=row.bands[i]
		var part=source
		if i>0:part=source.get_child(i-1) if source and source.get_child_count()>=i else null
		band.visible=part is MeshInstance3D
		if not band.visible:continue
		band.mesh=part.mesh
		band.material_override=part.material_override
		band.transform=part.transform

func apply_hit(course,zone: int,point: Vector3,direction: Vector3,power: float):
	if not course.actor.visible or course.visual_rig:return
	var row=find(course.actor)
	if not row:
		row=reserve(course.actor,course,actor_parts(course),course.classic_full_mesh,course.detached_mask,false)
	if row and not row.dead:
		row.remaining=.62
		kick(row,zone,point,direction,power)

func die(course,zone: int,point: Vector3,direction: Vector3,power: float) -> bool:
	if course.visual_rig:return false
	var row=reserve(course.actor,course,actor_parts(course),course.classic_full_mesh,course.detached_mask,false,true)
	if not row:return false
	start_death(row,zone,point,direction,power)
	return true

func die_local(course,zone: int,point: Vector3,direction: Vector3,power: float) -> bool:
	local_actor.global_position=game.cam.global_position
	local_actor.global_basis=Basis(Vector3.UP,game.cam.rotation.y+PI)
	var volumes=course.fight.volumes(course,true)
	for zone_id in [2,3,4,5]:
		var index=2+(zone_id-2)*2
		for part in volumes:
			if part[0]!=zone_id:continue
			var axis: Vector3=part[2]-part[1]
			if axis.length_squared()<.00001:continue
			var scale_y=axis.length()/LENGTH[index]
			local_parts[index].global_transform=Transform3D(Basis(Quaternion(Vector3.DOWN,axis.normalized())).scaled_local(Vector3(1,scale_y,1)),part[1])
			index+=1
	var body=course.fight.player
	var level=game.visual("Parts")
	var bits=body.severed if level==2 else (body.fatal_parts if level==1 else 0)
	var row=reserve(local_actor,course,local_parts,local_parts[0].mesh,bits,true)
	if not row:return false
	start_death(row,zone,point,direction,power)
	row.remaining=INF
	return true

func start_death(row: Puppet,zone: int,point: Vector3,direction: Vector3,power: float):
	row.dead=true
	if not row.local_copy:row.owner.set_meta("afm_dead_pose",true)
	row.remaining=[2.,4.,7.][game.visual("Debris")]
	if game.squad and game.squad.units.has(row.course) and not row.local_copy:
		corpse_seq+=1
		row.corpse_id=corpse_seq
		row.remaining=INF
		trim_corpses()
	kick(row,zone,point,direction,power)
	var flat=Vector3(direction.x,0.,direction.z).normalized()
	row.speed=flat*lerpf(.65,2.8,power)*impulse_scale
	row.links[0].omega+=Vector3.UP.cross(flat)*lerpf(1.5,5.2,power)
	if falls:falls.start(row)

func trim_corpses():
	var oldest: Puppet
	var count=0
	for candidate in slots:
		if candidate.corpse_id==0:continue
		count+=1
		if not oldest or candidate.corpse_id<oldest.corpse_id:oldest=candidate
	if count>corpse_limit():retire(oldest)

func kick(row: Puppet,zone: int,point: Vector3,direction: Vector3,power: float):
	var nearest=INF
	row.hit_link=0
	for i in row.links.size():
		if ZONE[i]!=zone or not row.links[i].shown:continue
		var link=row.links[i]
		var distance=point.distance_squared_to(link.pivot+link.rotation*Vector3.DOWN*LENGTH[i]*.5)
		if distance>=nearest:continue
		nearest=distance
		row.hit_link=i
	var hit=row.links[row.hit_link]
	var arm=(point-hit.pivot).limit_length(.40)
	var twist=arm.cross(direction.normalized())
	if twist.length_squared()<.002:twist=(hit.rotation*Vector3.DOWN).cross(direction)*.15
	hit.omega+=twist*lerpf(8.,29.,power)*impulse_scale
	row.softness=soft_time

func _physics_process(dt: float):
	if not game:return
	var pause=not game.playing or game.pause_game.frozen
	if falls and pause!=falls.frozen:
		falls.frozen=pause
		PhysicsServer3D.space_set_active(falls.space,not pause)
	if pause:return
	for row in slots:
		if not is_instance_valid(row.owner):continue
		row.age+=dt
		row.remaining-=dt
		if row.remaining<=0.:
			retire(row)
			continue
		if row.sleeping:continue
		if falls and row.sim.active:
			falls.update(row)
			continue
		step(row,minf(dt,.023))
		if row.dead and row.age>2.25:row.sleeping=true

func bounded_rotation(parent: Quaternion,current: Quaternion,rest: Quaternion,limit: float) -> Quaternion:
	var base=(parent*rest).normalized()
	var error=(base.inverse()*current).normalized()
	if error.w<0.:error=-error
	var angle=error.get_angle()
	return (base.slerp(current,limit/angle) if angle>limit else current).normalized()

func integrate(link: Link,target: Quaternion,strength: float,drag: float,dt: float):
	var error=(target*link.rotation.inverse()).normalized()
	if error.w<0.:error=-error
	var axis=Vector3(error.x,error.y,error.z)
	var torsion=axis.normalized()*error.get_angle()*strength if axis.length_squared()>.000001 else Vector3.ZERO
	link.omega=(link.omega+(torsion-link.omega*drag).limit_length(max_angular_accel)*dt).limit_length(17.)
	if link.omega.length_squared()>.000001:
		link.rotation=(Quaternion(link.omega.normalized(),link.omega.length()*dt)*link.rotation).normalized()

func step(row: Puppet,dt: float):
	row.softness=maxf(0.,row.softness-dt)
	var root=row.links[0]
	if row.dead:
		row.speed.y-=gravity*dt
		root.pivot=move_against_map(row,root.pivot,root.pivot+row.speed*dt,RADIUS[0],true)
	else:
		root.pivot=root.original.to_global(Vector3(0,-.53,0))
	var motion=0.
	for i in row.links.size():
		var link=row.links[i]
		var parent=PARENT[i]
		if not link.shown:continue
		var target=link.original.global_basis.orthonormalized().get_rotation_quaternion() if not row.dead else link.rotation
		if parent>=0:
			var driver=row.links[parent]
			if not row.dead:
				var pivot=link.original.to_global(Vector3(0,Head.NECK_Y,0)) if i==1 else link.original.global_position
				var relative=driver.original.to_global(Vector3(0,-.53,0)) if parent==0 else driver.original.global_position
				link.attach=driver.original.global_basis.orthonormalized().inverse()*(pivot-relative)
			link.pivot=driver.pivot+driver.rotation*link.attach
		var axis=Vector3.UP if i<2 else Vector3.DOWN
		if row.dead and i>0:link.omega+=(link.rotation*axis).cross(Vector3.DOWN)*gravity*dt*.38
		var strength=stiffness*(.22 if i==row.hit_link and row.softness>0. else 1.)
		if row.dead:strength=0.
		integrate(link,target,strength,2.8 if row.dead else damping,dt)
		if parent>=0 and row.dead:
			var driver=row.links[parent]
			link.rotation=bounded_rotation(driver.rotation,link.rotation,link.rest,LIMIT[i])
			if i>=6:link.rotation=limit_leg(driver.rotation,link.rotation,link.rest,i%2==0)
		var tip=link.pivot+link.rotation*axis*LENGTH[i]
		if row.dead and row.age>.025:
			var stop=move_against_map(row,link.tip,tip,RADIUS[i],false)
			var corrected=(stop-link.pivot).normalized()
			if stop.distance_squared_to(tip)>.00001 and not corrected.is_zero_approx():
				var current=link.rotation*axis
				link.rotation=(Quaternion(current,corrected)*link.rotation).normalized()
				link.omega*=.45
		link.tip=link.pivot+link.rotation*axis*LENGTH[i]
		link.mesh.global_transform=Transform3D(Basis(link.rotation),link.pivot)*link.offset
		if not row.local_copy and i!=1:link.original.hide()
		motion+=link.omega.length_squared()
	if row.dead and row.age>.90 and motion<.75 and row.speed.length_squared()<.08:
		row.sleeping=true

func limit_leg(parent: Quaternion,current: Quaternion,rest: Quaternion,upper: bool) -> Quaternion:
	var base=(parent*rest).normalized()
	var relative=(base.inverse()*current).normalized()
	if relative.w<0.:relative=-relative
	var axis=Vector3(relative.x,relative.y,relative.z)
	if axis.length_squared()<.000001:return current
	var angle=axis.normalized()*relative.get_angle()
	angle.x=clampf(angle.x,-1.13 if upper else -.35,1.24)
	angle.y=clampf(angle.y,-.29,.29)
	angle.z=clampf(angle.z,-.22 if upper else -.13,.22 if upper else .13)
	if angle.length_squared()<.000001:return base
	return (base*Quaternion(angle.normalized(),angle.length())).normalized()

func move_against_map(row: Puppet,start: Vector3,goal: Vector3,radius: float,root: bool) -> Vector3:
	var result=goal
	var difference=goal-start
	if difference.length_squared()>.00001:
		var hit=row.course.surface_contact(start,goal+difference.normalized()*radius)
		if not hit.is_empty():
			result=hit[0]+hit[1]*radius
			if root and row.speed.dot(hit[1])<0.:
				row.links[0].omega+=Vector3.DOWN.cross(hit[1])*minf(3.,row.speed.length())*.5
				row.speed=row.speed.slide(hit[1])*.56
	var floor=game.ground_y(result)+radius
	if result.y<floor:
		result.y=floor
		if root:row.speed=Vector3(row.speed.x*.76,0.,row.speed.z*.76)
	return result
