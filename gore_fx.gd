extends Node3D
# Local-only effects. Analytic surfaces in AimForge have no PhysicsServer colliders.
const CAPS=[5,10,16]
const LIVES=[2.,4.,7.]
var game
var marks=[]
var wounds=[]
var particles=[]
var debris=[]
var bleeding={}
var rng=RandomNumberGenerator.new()
var ink
var splatter
var brass
var wound_material
var surfaces=preload("res://classic_surface.gd").new()

func setup(g):
	game=g
	ink=StandardMaterial3D.new()
	ink.albedo_color=Color("641221")
	ink.cull_mode=BaseMaterial3D.CULL_DISABLED
	# Compatibility renderer: one shared flat irregular mesh instead of Decal.
	splatter=ArrayMesh.new()
	var verts=PackedVector3Array()
	var ring=PackedVector3Array()
	for i in 17:
		ring.append(Vector3.RIGHT.rotated(Vector3.UP,i*TAU/17.)*rng.randf_range(.28,.6))
	for i in 17:verts.append_array(PackedVector3Array([Vector3.ZERO,ring[i-1],ring[i]]))
	var attrs=[]
	attrs.resize(Mesh.ARRAY_MAX)
	attrs[Mesh.ARRAY_VERTEX]=verts
	var uv=PackedVector2Array()
	for vertex in verts:uv.append(Vector2(vertex.x,vertex.z)+Vector2(.5,.5))
	attrs[Mesh.ARRAY_TEX_UV]=uv
	splatter.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,attrs)
	var wound_shader=game.make_shader("""
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
void fragment(){
	vec2 center=UV-0.5;
	float r=length(center);
	float rim=smoothstep(.18,.37,r);
	float side=dot(center,vec2(.6,-.8));
	vec3 shadow=vec3(.045,.009,.016);
	vec3 border=vec3(.24,.063,.077)+vec3(.10,.036,.033)*smoothstep(-.3,.3,side);
	ALBEDO=mix(shadow,border,rim);
}
""")
	wound_material=game.material_for(wound_shader)
	brass=StandardMaterial3D.new()
	brass.albedo_color=Color("ffc565")
	brass.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	set_process(false)

func ground(p):
	var y=game.ground_y(p)
	var n=Vector3.UP
	if game.terrain:
		var hit=game.terrain.surface_hit(p+Vector3.UP*.01,Vector3(p.x,y-.05,p.z))
		if hit.size() and hit[1].y>.15:return hit
		var slope=game.terrain.heightfield
		if slope and absf(y-slope.ground_y(p.x,p.z))<.02:n=slope.normal(p.x,p.z)
	return [Vector3(p.x,y,p.z),n]

func wall(p,axis,c):
	var end=p+axis*3.
	var near=game.terrain.surface_hit(p,end) if game.terrain else []
	for box in c.solids:
		var q=box.intersects_segment(p,end)
		if q==null or (near.size() and q.distance_to(p)>=near[0].distance_to(p)):continue
		var diff=q-box.get_center()
		var local=diff.abs()-box.size*.5
		var k=local.max_axis_index()
		var normal=Vector3.ZERO
		normal[k]=signf(diff[k])
		near=[q,normal]
	return near

func stain(hit,size):
	if hit.is_empty() or not game.visual("Decals"):return
	var cap=[20,50,100][game.visual("Marks")]
	var node
	if marks.size()>=cap:node=marks.pop_front()
	else:
		node=MeshInstance3D.new()
		node.mesh=splatter
		node.material_override=ink
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	var n=hit[1].normalized()
	node.position=hit[0]+n*.006
	node.basis=Basis(Quaternion(Vector3.UP,n))*Basis(Vector3.UP,rng.randf_range(0,TAU))
	node.scale=Vector3(size,.006,size*.68)
	marks.append(node)

func spray(p,dir,force,spark=false):
	var level=game.visual("Blood")
	if not spark and level==0:return
	var node
	if particles.size()>=12:node=particles.pop_front()
	else:
		node=GPUParticles3D.new()
		node.one_shot=true
		node.emitting=false
		node.explosiveness=.95
		node.lifetime=.36
		node.process_material=ParticleProcessMaterial.new()
		node.draw_pass_1=BoxMesh.new()
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	node.amount=6 if spark else level*clampi(roundi(force/7.),3,14)
	node.draw_pass_1.size=Vector3(.013,.017,.036)
	node.material_override=brass if spark else ink
	node.position=p
	var pm=node.process_material
	pm.direction=dir
	pm.spread=32.
	pm.initial_velocity_min=.75
	pm.initial_velocity_max=clampf(force*.066,1.8,6.)
	pm.gravity=Vector3.DOWN*9.8
	node.restart()
	node.emitting=true
	particles.append(node)

# Offline first person has no world actor. Use the same AFM pieces as the local uniform.
func throw_local(zone,axis):
	var holder=Node3D.new()
	add_child(holder)
	holder.global_transform=Transform3D(Basis(Vector3.UP,game.cam.global_rotation.y+PI),game.cam.global_position)
	var side=-1. if zone in [2,4] else 1.
	var keys=["upper","lower"] if zone<4 else ["leg1","boot1"]
	if zone==0:keys=[["bot1","sentinel","sentinel","operator"][game.enemy_tier()]]
	var sources=[]
	for i in keys.size():
		var src=game.art(holder,keys[i])
		if zone==0:src.mesh=preload("res://classic_head.gd").split(src.mesh)[0]
		else:
			src.position=Vector3(.29*side,-.365-i*.295,.09) if zone<4 else Vector3(.12*side,-.84-i*.35,0.)
		var mat=src.get_active_material(0)
		if mat is ShaderMaterial and mat.shader.get_shader_uniform_list().any(func(u):return u.name=="bot_cloth"):
			src.material_override=mat.duplicate()
			src.material_override.set_shader_parameter("bot_cloth",game.course.fight.BOT_CLOTH[game.visual("Skin")])
		sources.append(src)
	launch(sources,zone,axis)
	holder.queue_free()

func throw_piece(c,zone,p,axis):
	var sources=[]
	if c.visual_rig:
		if zone==-1 and c.visual_rig.helmet:sources=[c.visual_rig.helmet]
		elif zone>=0:sources=c.visual_rig.parts.get(zone,[])
	elif zone>=0:
		sources=c.classic_part_nodes(zone)
	launch(sources,zone,axis,c)

func launch(sources,zone,axis,c=null):
	if sources.is_empty():return
	var quality=game.visual("Debris")
	var item
	if debris.size()>=CAPS[quality]:
		item=debris.pop_front()
	else:
		var body=RigidBody3D.new()
		body.collision_layer=0
		body.collision_mask=0
		body.can_sleep=false
		add_child(body)
		item={"body":body}
	var obj=item.body
	for child in obj.get_children():
		obj.remove_child(child)
		child.queue_free()
	var p=sources[0].global_position
	obj.freeze=false
	obj.visible=true
	obj.global_transform=Transform3D(Basis.IDENTITY,p)
	var copied={}
	for src in sources:
		var mesh=c.detached_head_mesh() if zone==0 and c and not c.visual_rig else src.mesh
		copy_piece(obj,src,mesh,copied)
		if zone>=2:
			for child in src.find_children("*","MeshInstance3D",true,false):
				if child.visible:copy_piece(obj,child,child.mesh,copied)
	obj.linear_velocity=axis*2.8+Vector3.UP*2.3
	obj.angular_velocity=Vector3(6.,3.,-5.)
	item.time=LIVES[quality]
	item.last=p
	item.trail=.05 if zone!=-1 and game.visual("Blood")>=2 else -1.
	item.bounces=0
	debris.append(item)
	set_process(true)

func copy_piece(body,source,mesh,copied):
	if not mesh or copied.has(source):return
	copied[source]=true
	var node=MeshInstance3D.new()
	node.mesh=mesh
	node.material_override=source.material_override
	node.cast_shadow=source.cast_shadow
	body.add_child(node)
	node.global_transform=source.global_transform

func chest_hit(c,point: Vector3,axis: Vector3,normal: Vector3) -> Dictionary:
	var body: MeshInstance3D=c.classic_body
	if not is_instance_valid(body) or not body.mesh:return {}
	var hit=surfaces.project(body,point,axis)
	if hit.is_empty():hit=surfaces.project(body,point,-normal)
	return hit

func mark_wound(c,zone,p,normal,chest: Dictionary):
	if not game.visual("Decals"):return
	var root=c.classic_body
	if zone==1 and chest.is_empty():return
	if zone in [2,3,4,5]:
		var parts=c.classic_part_nodes(zone)
		root=parts[0] if p.distance_squared_to(parts[0].global_position)<p.distance_squared_to(parts[1].global_position) else parts[1]
	if wounds.size()>=20:
		var old=wounds.pop_front()
		if is_instance_valid(old):old.queue_free()
	var spot=MeshInstance3D.new()
	spot.mesh=splatter
	spot.material_override=wound_material
	spot.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(spot)
	var n=normal.normalized() if normal.length_squared()>.001 else Vector3.BACK
	if zone==1:
		p=root.to_global(chest.position)
		n=(root.global_basis.inverse().transposed()*chest.normal).normalized()
	spot.global_transform=Transform3D(Basis(Quaternion(Vector3.UP,n)).scaled(Vector3.ONE*.075),p+n*(.004 if zone==1 else .008))
	spot.set_meta("combat_wound",true)
	wounds.append(spot)

func effect(c,zone,force,p,axis,normal,flags,chest: Dictionary={}):
	if c.visual_rig:c.visual_rig.react(axis)
	if flags&1 and game.visual("Helmets"):
		throw_piece(c,-1,p,axis)
		spray(p,normal,force,true)
		if not game.squad or not game.squad.units.has(c):game.radio.play("plate",.48,p)
	elif game.visual("Blood"):
		spray(p,(axis-normal*.4).normalized(),force*(1.4 if zone==0 else 1.))
	if not (flags&2):mark_wound(c,zone,p,normal,chest)
	if game.visual("Decals"):
		stain(ground(p),clampf(force*.004,.09,.37))
		stain(wall(p,axis,c),.24)
	if flags&2 and (game.visual("Parts")==2 or (flags&4 and game.visual("Parts")==1)):
		throw_piece(c,zone,p,axis)
	if game.visual("Blood")==3 and c.fight.enemy.injury and c.fight.enemy.hp>0:
		bleeding[c.actor]=[weakref(c.fight.enemy),.52,5]
		set_process(true)
	if c.visual_rig:
		c.visual_rig.mask(c.fight.enemy)
		if c.visual_rig.helmet:c.visual_rig.helmet.visible=c.fight.enemy.has_helmet
	else:c.mask_classic_parts()

func _process(dt):
	for actor in bleeding.keys():
		var status=bleeding[actor]
		var body=status[0].get_ref()
		if not is_instance_valid(actor) or not body or body.hp<=0 or not body.injury or status[2]<=0:
			bleeding.erase(actor)
			continue
		status[1]-=dt
		if status[1]<=0:
			status[1]=.72
			status[2]-=1
			spray(actor.position-Vector3.UP*.6,Vector3.DOWN,5.)
			if game.visual("Decals"):stain(ground(actor.position),.07)
	var active=false
	for item in debris:
		var obj=item.body
		if not obj.visible:continue
		item.time-=dt
		if item.time<=0:
			obj.freeze=true
			obj.visible=false
			continue
		active=true
		if obj.freeze:continue
		var pos=obj.position
		var surface=ground(Vector3(pos.x,item.last.y,pos.z))
		var contact=game.terrain.surface_hit(item.last,pos) if game.terrain and item.last.distance_squared_to(pos)>.000001 else []
		if contact.size():surface=contact
		if contact.size() or pos.y<=surface[0].y+.09:
			obj.position=surface[0]+surface[1]*.091
			obj.linear_velocity=obj.linear_velocity.bounce(surface[1])*.42
			obj.angular_velocity*=.55
			item.bounces+=1
			if item.bounces>=3 or obj.linear_velocity.length()<.45:obj.freeze=true
		item.last=obj.position
		if item.trail>0:
			item.trail-=dt
			if item.trail<=0 and item.bounces==0:
				spray(pos,Vector3.DOWN,4.)
				item.trail=.09
	if not active and bleeding.is_empty():set_process(false)
