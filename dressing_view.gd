extends Node3D

const ClassicHead=preload("res://classic_head.gd")
const ClassicSurface=preload("res://classic_surface.gd")

const BODY_SCALE=.73
const CHEST_CUT=-.365
const PANELS=Color("24333c")
const TRIM=Color("586879")

const GAUZE=Color("c9c5b6")
const SELVEDGE=Color("aba792")
const STEEL=Color("a5b0b6")
const COPPER=Color("b07b54")
const LEAD=Color("675f57")
const ARM_PITCH=-54.
const TORSO_PITCH=-81.
const KNEE_PITCH=-82.

var game
var source: Camera3D
var render_layer: int
var held_yaw=0.
var held_supine=false
var framing=false
var view: Camera3D
var model: Node3D
var grade=-1
var sides=8
var cloth: ImageTexture
var weave: ImageTexture
var materials={}
var body_key=""
var uniform_skin=-1
var arms=[]
var legs=[]
var torso: MeshInstance3D
var surfaces=ClassicSurface.new()
var torso_cache={}
var hand
var clamp_tool
var jaws=[]
var fragment
var wrap_roll
var dressing_pad: MeshInstance3D
var contact_pad: MeshInstance3D
var wrap_strips: Array[MeshInstance3D]=[]
var wrap_target: MeshInstance3D
var wrap_center: Vector3
var wound
var offline_fit=false
var offline_bands={}

func prepare_fitted(skin: int):
	offline_fit=true
	var level=clampi(int(game.opt("Quality")),0,3)
	var key=["bot1","sentinel","sentinel","operator"][game.enemy_tier()]
	skin=clampi(skin,0,3)
	if grade==level and body_key==key and uniform_skin==skin and not offline_bands.is_empty():return
	build(level,key,skin)
	for zone in range(1,6):
		var target=torso if zone==1 else (arms[zone-2][1] if zone<4 else legs[zone-4][0])
		var bounds=target.mesh.get_aabb()
		var center=Vector3(bounds.get_center().x,-.71 if zone==1 else (-.17 if zone<4 else -.244),bounds.end.z)
		fit_wrap(target,target.transform*center,zone)
		dressing_pad.hide()
		for strip in wrap_strips:strip.hide()
		offline_bands[zone]={"target":target,"pad":dressing_pad,"strips":wrap_strips.duplicate(),"center":center}
		dressing_pad=null
		wrap_strips.clear()
	wrap_target=null
	for node in [torso,arms[0][1],legs[0][0]]:
		var center=node.mesh.get_aabb().get_center()
		surfaces.hit(node.mesh,center+Vector3.BACK,center)
	hide()

func select_offline_band(zone:int):
	var saved=offline_bands.get(zone)
	if not saved or saved.target==wrap_target:return
	if is_instance_valid(dressing_pad):dressing_pad.hide()
	for strip in wrap_strips:strip.hide()
	wrap_target=saved.target
	dressing_pad=saved.pad
	wrap_strips.assign(saved.strips)
	wrap_center=saved.center

func setup(g,camera: Camera3D=null,layer: int=0):
	game=g
	source=camera if camera else g.cam
	render_layer=layer if layer else g.gear.VIEWMODEL_LAYER
	source.add_child(self)
	view=Camera3D.new()
	view.name="TreatmentCamera"
	source.add_child(view)
	hide()

static func pitch_for(zone: int):
	return deg_to_rad(KNEE_PITCH if zone>=4 else (ARM_PITCH if zone>=2 else TORSO_PITCH))

func set_view(pitch: float,roll: float,shift: Vector3):
	var rotation=source.global_rotation
	rotation.x=pitch
	if framing:rotation.y=held_yaw
	rotation.z+=roll
	view.global_transform=Transform3D(Basis.from_euler(rotation),source.global_position+shift)
	view.fov=source.fov
	view.keep_aspect=source.keep_aspect
	view.near=source.near
	view.far=source.far
	view.environment=source.environment
	view.cull_mask=source.cull_mask

func finish(dt: float):
	hide()
	framing=false
	if not view.is_current():return true
	var current=view.global_basis.orthonormalized().get_rotation_quaternion()
	var target=source.global_basis.orthonormalized().get_rotation_quaternion()
	if current.dot(target)<0.:target=-target
	var distance=current.angle_to(target)
	var shift=view.global_position-source.global_position
	if dt<=0. or (distance<.022 and shift.length()<.006):
		source.make_current()
		return true
	var blend=minf(1.,dt*4.4/maxf(distance,.001))
	var eye=view.global_position.move_toward(source.global_position,dt*.72)
	view.global_transform=Transform3D(Basis(current.slerp(target,blend)),eye)
	return false

func texture(fabric: bool):
	var tex=Image.create(64,64,false,Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var noise=sin(x*1.23+y*2.37)*.019
			var pattern=.05 if (x+y)%5==1 else -.022
			if fabric:
				var threads=sin(x*TAU/4.)*sin(y*TAU/4.)
				pattern=threads*(.12 if grade==3 else .075)
			var light=.85+pattern+noise
			tex.set_pixel(x,y,Color(light,light,light))
	tex.generate_mipmaps()
	return ImageTexture.create_from_image(tex)

func surface(tint: Color,finish_type: String):
	var key=[tint,finish_type]
	if materials.has(key):return materials[key]
	var mat=StandardMaterial3D.new()
	mat.albedo_color=tint
	mat.roughness=.86
	mat.emission_enabled=true
	mat.emission=tint
	mat.emission_energy_multiplier=.29
	if finish_type=="metal":
		mat.metallic=.48
		mat.roughness=.33 if grade>=2 else .49
	elif grade>=1 and finish_type in ["weave","cloth"]:
		mat.albedo_texture=weave if finish_type=="weave" else cloth
		mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC if grade>=2 else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mat.uv1_scale=Vector3(4.,3.,1.) if finish_type=="weave" else Vector3(5.,7.,1.)
	materials[key]=mat
	return mat

func pivot(parent):
	var node=Node3D.new()
	parent.add_child(node)
	return node

func part(parent,mesh: Mesh,at: Vector3,dimensions: Vector3,tint: Color,kind="cloth"):
	var node=MeshInstance3D.new()
	node.mesh=mesh
	node.material_override=surface(tint,kind)
	node.layers=render_layer
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	node.position=at
	node.scale=dimensions
	return node

func box(parent,at,size,tint,kind="cloth"):
	return part(parent,BoxMesh.new(),at,size,tint,kind)

# Revolve a closed profile around Y. The same mesh makes the hollow spool and bullet.
func lathe(profile: Array):
	return revolve(profile,sides)

static func revolve(profile: Array,segments: int):
	var builder=SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in profile.size()-1:
		for i in segments:
			for corner in [Vector2i(0,0),Vector2i(1,0),Vector2i(0,1),Vector2i(0,1),Vector2i(1,0),Vector2i(1,1)]:
				var u=float(i+corner.x)/segments
				var ring: Vector2=profile[row+corner.y]
				var angle=u*TAU
				builder.set_uv(Vector2(u,float(row+corner.y)/(profile.size()-1)))
				builder.add_vertex(Vector3(cos(angle)*ring.x,ring.y,sin(angle)*ring.x))
	builder.generate_normals()
	return builder.commit()

func uniform_part(key: String,skin: int) -> MeshInstance3D:
	var node: MeshInstance3D=game.art(model,key)
	node.layers=render_layer
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var skin_material: ShaderMaterial=node.get_active_material(0)
	if skin_material and skin_material.shader.get_shader_uniform_list().any(func(uniform):return uniform.name=="bot_cloth"):
		node.material_override=skin_material.duplicate()
		node.material_override.set_shader_parameter("bot_cloth",game.course.fight.BOT_CLOTH[skin])
	return node

func build(level: int,key: String,skin: int):
	if model:
		remove_child(model)
		model.queue_free()
	offline_bands.clear()
	grade=level
	body_key=key
	uniform_skin=skin
	sides=[8,12,18,28][grade]
	materials.clear()
	surfaces.triangles.clear()
	cloth=texture(false) if grade>=1 else null
	weave=texture(true) if grade>=1 else null
	model=pivot(self)
	torso=uniform_part(key,skin)
	var original=torso.mesh
	if not torso_cache.has(original):
		torso_cache[original]=ClassicHead.split(original,CHEST_CUT,false)[1]
	torso.mesh=torso_cache[original]
	arms.clear()
	legs.clear()
	for index in 2:
		arms.append([uniform_part("upper",skin),uniform_part("lower",skin)])
		legs.append([uniform_part("leg1",skin),uniform_part("boot1",skin)])

	wound=make_wound(model)
	contact_pad=box(model,Vector3.ZERO,Vector3(.068,.043,.004),GAUZE,"weave")
	hand=pivot(model)
	clamp_tool=pivot(hand)
	jaws.clear()
	for side in [-1.,1.]:
		var jaw=pivot(clamp_tool)
		jaw.position.x=side*.0065
		box(jaw,Vector3(side*.002,.026,0.),Vector3(.007,.096,.0075),STEEL,"metal").rotation.z=-side*.052
		box(jaw,Vector3(side*.002,-.026,.001),Vector3(.011,.023,.010),PANELS,"metal")
		box(jaw,Vector3(-side*.002,.073,-.004),Vector3(.005,.023,.008),STEEL,"metal").rotation.z=side*.11
		if grade>=2:
			for i in 4:
				box(jaw,Vector3(-side*.002,.068+i*.004,.0009),Vector3(.006,.002,.002),PANELS,"metal")
		jaws.append(jaw)
	fragment=pivot(clamp_tool)
	fragment.position=Vector3(0.,.084,-.005)
	fragment.rotation.z=.68
	part(fragment,lathe([Vector2(0.,-.011),Vector2(.0075,-.011),Vector2(.0075,.003),Vector2(.0062,.008),Vector2(0.,.008)]),Vector3.ZERO,Vector3.ONE,COPPER,"metal")
	part(fragment,lathe([Vector2(0.,.004),Vector2(.0063,.004),Vector2(.0052,.011),Vector2(.003,.015),Vector2(0.,.016)]),Vector3.ZERO,Vector3.ONE,LEAD,"metal")
	if grade>=2:
		part(fragment,lathe([Vector2(.0075,-.005),Vector2(.0077,-.005),Vector2(.0077,-.003),Vector2(.0075,-.003)]),Vector3.ZERO,Vector3.ONE,LEAD,"metal")

	wrap_roll=pivot(hand)
	wrap_roll.position=Vector3(0.,.022,.014)
	wrap_roll.rotation.x=PI*.27
	var roll_mesh=lathe([Vector2(.014,-.020),Vector2(.033,-.020),Vector2(.036,-.016),Vector2(.036,.016),Vector2(.033,.020),Vector2(.014,.020),Vector2(.014,-.020)])
	part(wrap_roll,roll_mesh,Vector3.ZERO,Vector3.ONE,GAUZE,"weave")
	var core=lathe([Vector2(.012,-.021),Vector2(.016,-.021),Vector2(.016,.021),Vector2(.012,.021),Vector2(.012,-.021)])
	part(wrap_roll,core,Vector3.ZERO,Vector3.ONE,SELVEDGE,"cloth")
	if grade>=2:
		for y in [-.017,.017]:
			var rim=lathe([Vector2(.034,y-.001),Vector2(.0361,y-.001),Vector2(.0361,y+.001),Vector2(.034,y+.001)])
			part(wrap_roll,rim,Vector3.ZERO,Vector3.ONE,SELVEDGE,"weave")
	wrap_target=null
	wrap_strips.clear()
	dressing_pad=null

func make_wound(parent):
	var builder=SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim=[.74,.91,.48,1.,.67,.82,1.12,.53,.93,.68,.57,.91]
	var center=Color("18090e")
	var inner=Color("be2732")
	var outer=Color("76202a")
	for i in rim.size():
		for face in [[Vector2i(i,0),Vector2i(i+1,1),Vector2i(i,1)], [Vector2i(i,1),Vector2i(i+1,1),Vector2i(i+1,2)], [Vector2i(i,1),Vector2i(i+1,2),Vector2i(i,2)]]:
			for index in face:
				var angle=float(index.x)/rim.size()*TAU
				var distance=rim[index.x%rim.size()]*[0.,.52,1.][index.y]
				builder.set_color([center,inner,outer][index.y])
				builder.add_vertex(Vector3(cos(angle)*.022*distance,sin(angle)*.013*distance,[-.004,.001,0.][index.y]))
	builder.generate_normals()
	var mesh=builder.commit()
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.roughness=.94
	mat.emission_enabled=true
	mat.emission=Color("221417")
	mat.emission_energy_multiplier=.25
	var node=pivot(parent)
	part(node,mesh,Vector3.ZERO,Vector3.ONE,Color.WHITE).material_override=mat
	if grade>=2:
		for row in [[-.019,.006,.56],[.012,.009,-.5],[.020,-.002,.75],[-.012,-.009,.25]]:
			box(node,Vector3(row[0],row[1],.001),Vector3(.009,.0015,.003),TRIM).rotation.z=row[2]
	return node

func band_point(target: MeshInstance3D,center: Vector3,angle: float,lift: float) -> Vector3:
	var outward=Vector3(sin(angle),0.,cos(angle))
	var reach=target.mesh.get_aabb().size.length()
	var contact=surfaces.hit(target.mesh,center+outward*reach,center)
	if contact.is_empty():return Vector3.INF
	return contact.position+outward*lift

func gauze_strip(target: MeshInstance3D,center: Vector3,from: float,to: float,width: float,lift: float) -> Mesh:
	var builder=SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for column in 3:
		for row in 2:
			var corners: Array[Vector3]=[]
			for corner in [Vector2i(0,0),Vector2i(1,0),Vector2i(0,1),Vector2i(1,1)]:
				var along=float(column+corner.x)/3.
				var across=float(row+corner.y)/2.
				var slice=center+Vector3.UP*((across-.5)*width)
				corners.append(band_point(target,slice,lerpf(from,to,along),lift))
			if corners.has(Vector3.INF):continue
			for i in [0,1,2,2,1,3]:
				builder.set_uv(Vector2(float(column+(i%2))/3.,float(row+(i>>1))/2.))
				builder.add_vertex(corners[i])
	builder.generate_normals()
	return builder.commit()

func fit_wrap(target: MeshInstance3D,site: Vector3,zone: int):
	if is_instance_valid(dressing_pad):
		dressing_pad.hide()
		dressing_pad.queue_free()
	for strip in wrap_strips:
		strip.hide()
		strip.queue_free()
	wrap_strips.clear()
	wrap_target=target
	wrap_center=target.transform.affine_inverse()*site
	var bounds=target.mesh.get_aabb()
	var center=Vector3(bounds.get_center().x,wrap_center.y,bounds.get_center().z)
	var offset=wrap_center-center
	var angle=atan2(offset.x,offset.z)
	var width=.070 if zone==1 else .094
	var gap=.27 if zone==1 else .67
	var layers=24 if zone==1 else sides*2
	var pad_mesh=gauze_strip(target,center,angle-gap,angle+gap,width*.73,.004)
	dressing_pad=part(target,pad_mesh,Vector3.ZERO,Vector3.ONE,GAUZE,"weave")
	var cloth_mat: StandardMaterial3D=surface(GAUZE,"weave").duplicate()
	cloth_mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	dressing_pad.material_override=cloth_mat
	for i in layers:
		var from=angle+TAU*float(i)/layers
		var to=angle+TAU*float(i+1)/layers
		var strip_mesh=gauze_strip(target,center,from,to,width,.008)
		var strip=part(target,strip_mesh,Vector3.ZERO,Vector3.ONE,GAUZE,"weave")
		strip.material_override=cloth_mat
		wrap_strips.append(strip)

func segment(node: MeshInstance3D,start: Vector3,end: Vector3,length:float,forward:Vector3):
	var direction=end-start
	var axis=-direction.normalized()
	var front=forward.slide(axis).normalized()
	if front.is_zero_approx():front=Vector3.RIGHT.slide(axis).normalized()
	var basis=Basis(axis.cross(front),axis,front)
	node.transform=Transform3D(basis.scaled_local(Vector3(BODY_SCALE,direction.length()/length,BODY_SCALE)),start)

func exposed_surface(node: MeshInstance3D,center: Vector3,toward_eye: Vector3=Vector3.BACK) -> Vector3:
	var local=node.transform.affine_inverse()
	var ray_start=local*(center+toward_eye*.4)
	var ray_end=local*(center-toward_eye*.35)
	var hit=surfaces.hit(node.mesh,ray_start,ray_end)
	return node.transform*hit.position+toward_eye*.005 if not hit.is_empty() else center+toward_eye*.037

func chest_pose(zone: int) -> Transform3D:
	var tilt=.44 if zone<4 else .25
	var chest=Vector3(0.,.016,.145)
	if held_supine:
		tilt=0.
		chest.z=-.092
	return Transform3D(Basis(Vector3.RIGHT,tilt),chest)

func pose_body(zone: int,anatomy: Transform3D,missing: int,chest_contact: Vector3) -> Vector3:
	var injured_leg=zone>=4
	var injured_arm=zone in [2,3]
	var chest=chest_pose(zone)
	var torso_basis=anatomy.basis*chest.basis*Basis(Vector3.UP,PI)
	torso.transform=Transform3D(torso_basis.scaled_local(Vector3.ONE*BODY_SCALE),anatomy*chest.origin)
	var hip_center=chest*Vector3(0.,-.84*BODY_SCALE,0.)
	var site=Vector3.ZERO
	if not injured_arm and not injured_leg:
		var center=Vector3(.024,-.72,.03) if not chest_contact.is_finite() else chest_contact
		center.y=clampf(center.y,-.81,CHEST_CUT-.082)
		center.x=clampf(center.x,-.147,.147)
		# Project along the front axis at the impact height. A radial ray can
		# exit through the back or a pouch lip, hiding the lower abdominal wound.
		var bounds=torso.mesh.get_aabb()
		center.x=clampf(center.x,bounds.position.x+.025,bounds.end.x-.025)
		var surface_hit=surfaces.hit(torso.mesh,Vector3(center.x,center.y,bounds.end.z+.08),Vector3(center.x,center.y,bounds.position.z-.08))
		if surface_hit.is_empty():
			surface_hit=surfaces.hit(torso.mesh,Vector3(0.,center.y,bounds.end.z+.08),Vector3(0.,center.y,bounds.position.z-.08))
		if not surface_hit.is_empty():center=surface_hit.position
		else:center.z=bounds.end.z
		site=torso.transform*center
	for index in 2:
		var sign_x=1. if index==0 else -1.
		var hip=hip_center+Vector3(sign_x*.083,0.,0.)
		var knee=hip+Vector3(sign_x*.034,-.245,-.21)
		var foot=knee+Vector3(sign_x*.016,-.263,-.12)
		if injured_leg and not held_supine:
			knee=hip+Vector3(sign_x*.049,-.155,-.40)
			foot=knee+Vector3(sign_x*.007,-.283,-.045)
		var chain=legs[index]
		for node in chain:node.visible=(missing&(1<<(4+index)))==0
		var facing=anatomy.basis*Vector3.FORWARD
		segment(chain[0],anatomy*hip,anatomy*knee,.35,facing)
		segment(chain[1],anatomy*knee,anatomy*foot,.35,facing)
		if injured_leg and index==zone-4:
			site=exposed_surface(chain[0],anatomy*hip.lerp(knee,.69))
	return site

func pose_arms(zone:int,site:Vector3,anatomy:Transform3D,missing:int,resting_only:bool) -> Vector3:
	var injured_arm=zone in [2,3]
	var injured_index=zone-2
	var worker=1-injured_index if injured_arm else 0
	for index in 2:
		var sign_x=1. if index==0 else -1.
		var resting=index!=worker
		if resting_only!=resting:continue
		var shoulder=anatomy*(chest_pose(zone)*Vector3(sign_x*.268,-.365,0.)*BODY_SCALE)
		var wrist=hand.position+hand.basis*Vector3(0.,-.009,.006)
		var elbow=anatomy*Vector3(sign_x*.204,-.425,-.147)
		if zone==1 and not resting:
			elbow=anatomy*Vector3(sign_x*.28,-.39,-.32 if not held_supine else -.34)
		if zone>=4:
			elbow=anatomy*Vector3(sign_x*.208,-.422,-.24)
		if resting:
			if injured_arm:
				var elbow_depth=-.187 if held_supine else -.229
				var wrist_depth=-.20 if held_supine else -.422
				elbow=anatomy*Vector3(sign_x*.155,-.356,elbow_depth)
				wrist=anatomy*Vector3(-sign_x*.044,-.337,wrist_depth)
			else:
				wrist=anatomy*Vector3(sign_x*.175,-.538,-.34)
		# Anchor the working elbow to the shoulder/wrist plane while the roll crosses the arm.
		if injured_arm and not resting:
			var reach=wrist-shoulder
			var pole=anatomy.basis*Vector3(sign_x*.64,-1.,.18)
			var bend=pole.slide(reach.normalized()).normalized()
			elbow=shoulder.lerp(wrist,.5)+bend*sqrt(maxf(.0036,.235*.235-reach.length_squared()*.25))
		var chain=arms[index]
		for node in chain:node.visible=(missing&(1<<(2+index)))==0
		segment(chain[0],shoulder,elbow,.295,anatomy.basis*Vector3.FORWARD)
		segment(chain[1],elbow,wrist,.295,Vector3.UP)
		if injured_arm and index==injured_index:
			site=exposed_surface(chain[1],elbow.lerp(wrist,.57))
	return site

func pose(zone: int,phase: float,supine: bool=false,skin: int=0,missing: int=0,chest_contact: Vector3=Vector3.INF):
	var level=clampi(int(game.opt("Quality")),0,3)
	var key=["bot1","sentinel","sentinel","operator"][game.enemy_tier()]
	skin=clampi(skin,0,3)
	if offline_fit:
		prepare_fitted(skin)
		select_offline_band(maxi(1,zone))
	elif level!=grade or body_key!=key or uniform_skin!=skin:
		build(level,key,skin)
	if not framing:
		framing=true
		held_yaw=source.global_rotation.y
		held_supine=supine
	show()
	var down_pitch=deg_to_rad(-21. if zone>=4 else -11.) if held_supine else pitch_for(zone)
	var amount=smoothstep(0.,.085,phase)*(1.-smoothstep(.947,1.,phase))
	var camera_roll=.12*amount if held_supine else 0.
	var yaw_basis=Basis(Vector3.UP,held_yaw)
	# Lean the eyes past the vest before looking down at the abdomen or knees.
	var lower_abdomen=zone==1 and chest_contact.is_finite() and chest_contact.y<-.67
	var forward_shift=.155 if zone in [2,3] else (.42 if zone==1 else .19)
	if lower_abdomen:forward_shift=.49
	if offline_fit and zone>=4:forward_shift=.095
	var eye_shift=yaw_basis*Vector3(0.,-.022,-forward_shift)*amount if not held_supine else Vector3.ZERO
	set_view(lerpf(source.global_rotation.x,down_pitch,amount),camera_roll,eye_shift)
	if not view.is_current():view.make_current()
	var pointed=source.global_rotation
	pointed.x=down_pitch
	pointed.y=held_yaw
	# The camera pitches around the eye. Anatomy stays in the player's facing frame.
	var treatment_basis=Basis.from_euler(pointed)
	global_transform=Transform3D(treatment_basis,source.global_position)
	var body_tilt=PI*.5 if held_supine else 0.
	var body_origin=Vector3.DOWN*.23 if held_supine else Vector3.ZERO
	var anatomy=Transform3D(treatment_basis.inverse()*yaw_basis*Basis(Vector3.RIGHT,body_tilt),treatment_basis.inverse()*body_origin)

	var side=-1. if zone in [3,5] else 1.
	var injured_arm=zone in [2,3]
	var injured_leg=zone>=4
	var site=pose_body(zone,anatomy,missing,chest_contact)
	site=pose_arms(zone,site,anatomy,missing,true)
	var treated: MeshInstance3D=torso
	if injured_arm:treated=arms[zone-2][1]
	if injured_leg:treated=legs[zone-4][0]
	if offline_fit and injured_leg and wrap_target==treated:
		site=treated.transform*wrap_center
		var center=treated.transform*(wrap_center-Vector3.BACK*.1)
		site=exposed_surface(treated,center,treated.transform.basis.z.normalized())
	var eye=to_local(view.global_position)
	var outward=(eye-site).normalized()
	# A torso impact projected on its original local slice must keep that height.
	if treated!=torso:
		var inv=treated.transform.affine_inverse()
		var visible_hit=surfaces.hit(treated.mesh,inv*eye,inv*(site-outward*.14))
		if not visible_hit.is_empty():
			site=treated.transform*visible_hit.position
	if offline_fit and treated==torso:
		var local_site=treated.transform.affine_inverse()*site
		if local_site.distance_to(wrap_center)>.008:
			fit_wrap(treated,site,zone)
			offline_bands[1]={"target":treated,"pad":dressing_pad,"strips":wrap_strips.duplicate(),"center":wrap_center}
	if treated==torso:outward=torso.transform.basis.z.normalized()
	site+=outward*.009
	wound.position=site
	wound.scale=Vector3.ONE*1.26
	wound.basis=Basis(Quaternion(Vector3.BACK,outward))*Basis(Vector3.BACK,.11*side)
	wound.visible=phase<.628
	contact_pad.visible=phase>=.615 and treated!=torso and not (offline_fit and injured_leg)
	contact_pad.transform=Transform3D(wound.basis,site+outward*.003)
	if treated==torso or (offline_fit and injured_leg and not held_supine):
		var aim=(wound.global_position-view.global_position).normalized()
		var current=view.global_basis.orthonormalized()
		if aim.dot(-current.z)>.15:
			var focus=Basis.looking_at(aim,current.y)
			view.global_basis=current.slerp(focus,(.67 if injured_leg else .76)*amount)

	var pull=smoothstep(.31,.47,phase)
	fragment.scale=Vector3.ONE*1.24
	var approach=smoothstep(.095,.26,phase)
	var worker_side=-side if injured_arm else 1.
	var lateral=Vector3.RIGHT.slide(outward).normalized()*worker_side
	var tip=site+outward*(.08*(1.-approach)+.096*pull)+lateral*(.09*pull+.06*(1.-approach))
	clamp_tool.visible=phase<.53
	fragment.visible=phase>=.33 and phase<.53
	for i in jaws.size():
		jaws[i].rotation.z=(1. if i==0 else -1.)*.13*(1.-smoothstep(.24,.33,phase))
	var wrap_progress=clampf((phase-.626)/.28,0.,1.)
	var sweep_phase=sin(wrap_progress*PI)
	wrap_roll.visible=phase>=.53 and phase<=.94
	wrap_roll.basis=Basis(Vector3.RIGHT,PI*.27)*Basis(Vector3.UP,-wrap_progress*TAU)
	wrap_roll.scale=Vector3.ONE*(.45 if offline_fit and injured_leg else (.48 if treated==torso else .78))
	var blend=smoothstep(.48,.60,phase)
	var tool_axis=(-outward*.68-lateral+Vector3.UP*.38).normalized()
	var tool_basis=Basis(Quaternion(Vector3.UP,tool_axis))
	var gauze_basis=Basis.from_euler(Vector3(-.35,0.,.28*sweep_phase))
	hand.basis=tool_basis.slerp(gauze_basis,blend)
	var sweep=outward*.055+lateral*lerpf(.055,-.045,wrap_progress)+Vector3.UP*(-.015+.032*sweep_phase)
	if treated==torso:
		sweep=outward*.129+lateral*lerpf(.116,.035,wrap_progress)+torso.transform.basis.y.normalized()*.014
	if offline_fit and injured_leg:sweep=outward*.027+lateral*lerpf(.105,.053,wrap_progress)
	var release=smoothstep(.82,.95,phase)
	sweep+=lateral*.175*release-Vector3.UP*.055*release
	hand.position=(tip-tool_axis*.084).lerp(site+sweep,blend)
	if treated==torso:
		var clearance=(hand.position-site).dot(outward)
		hand.position+=outward*maxf(0.,.077-clearance)
	pose_arms(zone,site,anatomy,missing,false)
	if not offline_fit and phase>=.615 and (treated!=wrap_target or (treated.transform.affine_inverse()*site).distance_to(wrap_center)>.008):
		fit_wrap(treated,site,zone)
	if is_instance_valid(dressing_pad):dressing_pad.visible=phase>=.615
	var wrapped=ceili(wrap_progress*wrap_strips.size())
	for i in wrap_strips.size():wrap_strips[i].visible=i<wrapped
