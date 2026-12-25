extends Node3D

const SUIT=Color("354958")
const PANELS=Color("24333c")
const TRIM=Color("586879")
const GLOVE=Color("17222c")
const GAUZE=Color("c9c5b6")
const SELVEDGE=Color("aba792")
const STEEL=Color("a5b0b6")
const COPPER=Color("b07b54")
const LEAD=Color("675f57")
const ARM_PITCH=-29.
const TORSO_PITCH=-48.
const KNEE_PITCH=-66.

var game
var view: Camera3D
var model: Node3D
var grade=-1
var sides=8
var cloth: ImageTexture
var weave: ImageTexture
var materials={}
var arm
var leg
var torso
var hand
var clamp_tool
var jaws=[]
var fragment
var wrap_roll
var ribbon
var dressing_pad
var arm_wrap=[]
var shin_wrap=[]
var belly_wrap
var wound

func setup(g):
	game=g
	g.cam.add_child(self)
	view=Camera3D.new()
	view.name="TreatmentCamera"
	g.cam.add_child(view)
	hide()

static func pitch_for(zone: int):
	return deg_to_rad(KNEE_PITCH if zone>=4 else (ARM_PITCH if zone>=2 else TORSO_PITCH))

func set_view(pitch: float):
	var rotation=game.cam.global_rotation
	rotation.x=pitch
	view.global_transform=Transform3D(Basis.from_euler(rotation),game.cam.global_position)
	view.fov=game.cam.fov
	view.near=game.cam.near
	view.far=game.cam.far
	view.environment=game.cam.environment
	view.cull_mask=game.cam.cull_mask

func finish(dt: float):
	hide()
	if not view.is_current():return true
	var normal_pitch=game.cam.global_rotation.x
	var pitch=move_toward(view.global_rotation.x,normal_pitch,dt*6.4)
	if dt<=0. or is_equal_approx(pitch,normal_pitch):
		game.cam.make_current()
		return true
	set_view(pitch)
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
	node.layers=game.gear.VIEWMODEL_LAYER
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	node.position=at
	node.scale=dimensions
	return node

func box(parent,at,size,tint,kind="cloth"):
	return part(parent,BoxMesh.new(),at,size,tint,kind)

func capsule(parent,at,size,tint):
	var mesh=CapsuleMesh.new()
	mesh.radius=.5
	mesh.height=2.
	mesh.radial_segments=sides
	mesh.rings=4 if grade<2 else 8
	return part(parent,mesh,at,Vector3(size.x,size.y*.5,size.z),tint)

func oval(parent,at,size,tint):
	var mesh=SphereMesh.new()
	mesh.radial_segments=sides
	mesh.rings=4 if grade<2 else 8
	return part(parent,mesh,at,size,tint)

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

func glove(parent,at,side):
	var palm=pivot(parent)
	palm.position=at
	oval(palm,Vector3(0.,-.027,0.),Vector3(.070,.068,.061),GLOVE)
	for i in 4:
		var finger=capsule(palm,Vector3((i-1.5)*.015,.007,.012-knuckle_curve(i)),Vector3(.017,.041-i*.003,.025),GLOVE)
		finger.rotation.x=-.54
		if grade>=2:
			box(palm,Vector3((i-1.5)*.015,.013,.027-knuckle_curve(i)),Vector3(.012,.015,.006),PANELS)
	capsule(palm,Vector3(side*.031,-.011,-.009),Vector3(.024,.041,.028),TRIM).rotation.z=-side*.62
	return palm

func knuckle_curve(i: int):
	return absf(i-1.4)*.004

func build(level: int):
	if model:
		remove_child(model)
		model.queue_free()
	grade=level
	sides=[8,12,18,28][grade]
	materials.clear()
	cloth=texture(false) if grade>=1 else null
	weave=texture(true) if grade>=1 else null
	model=pivot(self)
	arm=pivot(model)
	capsule(arm,Vector3(-.066,-.006,-.007),Vector3(.104,.29,.096),SUIT).rotation.z=PI*.5
	capsule(arm,Vector3(-.215,-.159,-.031),Vector3(.111,.393,.108),SUIT).rotation.z=-.47
	box(arm,Vector3(-.116,.003,.036),Vector3(.098,.082,.027),PANELS).rotation.z=.08
	box(arm,Vector3(.082,-.003,.001),Vector3(.036,.082,.091),TRIM)
	glove(arm,Vector3(.133,-.006,0.),-1.).rotation.z=-1.42

	leg=pivot(model)
	capsule(leg,Vector3(-.178,-.214,-.041),Vector3(.159,.439,.154),SUIT).rotation.z=-.42
	capsule(leg,Vector3(-.071,-.064,-.023),Vector3(.158,.342,.152),SUIT).rotation.z=PI*.51
	capsule(leg,Vector3(.108,-.066,-.025),Vector3(.121,.248,.110),SUIT).rotation.z=PI*.46
	oval(leg,Vector3(-.093,-.040,.043),Vector3(.135,.125,.049),PANELS)
	var boot=pivot(leg)
	boot.position=Vector3(.203,-.062,.003)
	boot.rotation.z=-.25
	capsule(boot,Vector3(0.,.014,-.013),Vector3(.079,.113,.090),PANELS)
	oval(boot,Vector3(.010,-.054,.021),Vector3(.092,.070,.122),PANELS)
	box(boot,Vector3(.005,-.079,.017),Vector3(.079,.021,.101),GLOVE)
	if grade>=2:
		for i in 3:
			box(boot,Vector3(.002,-.027+i*.019,.044),Vector3(.049,.006,.007),TRIM)
	if grade==3:
		for i in 4:
			box(boot,Vector3(.043,-.054,.003+i*.018),Vector3(.005,.026,.008),PANELS)

	torso=pivot(model)
	capsule(torso,Vector3(0.,-.218,-.038),Vector3(.391,.340,.152),PANELS)
	oval(torso,Vector3(0.,-.069,-.056),Vector3(.432,.302,.160),SUIT)
	box(torso,Vector3(0.,-.177,.035),Vector3(.318,.031,.018),GLOVE)
	box(torso,Vector3(.022,-.179,.049),Vector3(.055,.034,.012),TRIM)
	for side in [-1.,1.]:
		var pocket=box(torso,Vector3(side*.140,-.023,.016),Vector3(.077,.144,.035),PANELS)
		pocket.rotation.z=side*.16
		box(torso,Vector3(side*.140,.031,.038),Vector3(.088,.024,.012),TRIM).rotation.z=side*.16
	if grade>=2:
		for i in 4:
			box(arm,Vector3(-.146+i*.018,.018,.053),Vector3(.008,.055,.007),TRIM)
			box(leg,Vector3(-.128+i*.023,-.011,.069),Vector3(.013,.044,.007),TRIM)
		for side in [-1.,1.]:
			box(torso,Vector3(side*.135,-.090,.049),Vector3(.067,.009,.006),TRIM)
	if grade==3:
		for i in 9:
			box(arm,Vector3(-.133+i*.014,-.041,.045),Vector3(.007,.003,.004),TRIM)
			box(leg,Vector3(-.14+i*.019,-.104,.030),Vector3(.008,.004,.005),TRIM)

	wound=make_wound(model)
	hand=pivot(model)
	capsule(hand,Vector3(.121,-.188,-.031),Vector3(.100,.383,.095),SUIT).rotation.z=.61
	glove(hand,Vector3(.010,-.044,-.004),1.)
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
	ribbon=box(model,Vector3.ZERO,Vector3.ONE,GAUZE,"weave")
	dressing_pad=box(model,Vector3.ZERO,Vector3(.084,.061,.012),GAUZE,"weave")
	belly_wrap=box(model,Vector3.ZERO,Vector3(.235,.039,.012),SELVEDGE,"weave")
	arm_wrap=make_wrap(.055,.092)
	shin_wrap=make_wrap(.077,.101)

func make_wound(parent):
	var builder=SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim=[.74,.91,.48,1.,.67,.82,1.12,.53,.93,.68,.57,.91]
	var center=Color("311d22")
	var inner=Color("653039")
	var outer=Color("4b3d43")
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

func make_wrap(radius: float,width: float):
	var nodes=[]
	for i in sides:
		var angle=float(i)/sides*TAU
		var segment=box(model,Vector3.ZERO,Vector3(width,TAU*radius/sides*1.16,.009),GAUZE,"weave")
		segment.set_meta("angle",angle)
		nodes.append(segment)
	return nodes

func wrap_site(bands:Array,site:Vector3,radius:float,angle:float,progress:float,side:float):
	for i in bands.size():
		var segment=bands[i]
		segment.visible=progress>float(i)/bands.size()
		if not segment.visible:continue
		var theta=segment.get_meta("angle")
		var axis=Vector3(cos(angle),sin(angle),0.)*side
		var normal=Vector3(-sin(angle),cos(angle),0.)*side
		segment.position=site+axis*.011*(float(i)/bands.size()-.5)+radius*(normal*sin(theta)+Vector3.BACK*(cos(theta)-1.))
		segment.rotation=Basis(axis,normal*cos(theta)-Vector3.BACK*sin(theta),normal*sin(theta)+Vector3.BACK*cos(theta)).get_euler()

func pose(zone: int,phase: float):
	var level=clampi(int(game.opt("Quality")),0,3)
	if level!=grade:build(level)
	show()
	var fov_scale=tan(deg_to_rad(game.cam.fov)*.5)
	var down_pitch=pitch_for(zone)
	var amount=smoothstep(0.,.085,phase)*(1.-smoothstep(.947,1.,phase))
	set_view(lerpf(game.cam.global_rotation.x,down_pitch,amount))
	if not view.is_current():view.make_current()
	var pointed=game.cam.global_rotation
	pointed.x=down_pitch
	var body_basis=Basis.from_euler(pointed)
	var body_pos=game.cam.global_position+body_basis*Vector3(0.,-.087*fov_scale,-.49)
	global_transform=Transform3D(body_basis*Basis.from_scale(Vector3(fov_scale,fov_scale,1.)),body_pos)

	var side=-1. if zone in [3,5] else 1.
	var down=Vector3.DOWN*.24*(1.-amount)
	arm.visible=zone in [2,3]
	leg.visible=zone in [4,5]
	torso.visible=not arm.visible and not leg.visible
	arm.position=down+Vector3(-side*.012,-.034,0.)
	arm.rotation.z=.15*side
	arm.scale.x=side
	leg.position=down+Vector3(.017*side,-.022,-.018)
	leg.rotation.z=.26*side
	leg.scale.x=side
	torso.position=down+Vector3(0.,-.039,0.)
	var site=down+Vector3(side*.034,-.034,.045)
	if torso.visible:site=down+Vector3(.017,-.045,.025)
	if leg.visible:site=down+Vector3(side*.047,-.062,.045)
	wound.position=site
	wound.rotation.z=.11*side
	wound.visible=phase<.645

	var pull=smoothstep(.31,.48,phase)
	var approach=smoothstep(.095,.26,phase)
	var out=Vector3(.132*side,.073,.098)
	var tip=site+Vector3(.102*side,.025,.068)*(1.-approach)+out*pull
	clamp_tool.visible=phase<.53
	fragment.visible=phase>=.33 and phase<.53
	for i in jaws.size():
		jaws[i].rotation.z=(1. if i==0 else -1.)*.13*(1.-smoothstep(.24,.33,phase))
	var wrap_progress=clampf((phase-.626)/.28,0.,1.)
	var orbit=wrap_progress*TAU*1.30
	wrap_roll.visible=phase>=.53 and phase<=.94
	if clamp_tool.visible:
		hand.rotation.z=-.59*side
		hand.position=tip-Vector3(0.,.084,0.).rotated(Vector3.BACK,hand.rotation.z)
	else:
		var sweep=Vector3(.10*side*cos(orbit),-.031+.066*sin(orbit),.069)
		if torso.visible:sweep=Vector3(lerpf(-.13,.13,wrap_progress),-.03,.069)
		hand.rotation.z=.28*sin(orbit)
		hand.position=site+sweep
		wrap_roll.basis=Basis(Vector3.RIGHT,PI*.27)*Basis(Vector3.UP,-orbit)
	ribbon.visible=phase>=.56 and phase<.925
	if ribbon.visible:
		var roll=model.to_local(wrap_roll.global_position)
		var span=roll-site
		ribbon.position=site+span*.52+Vector3.BACK*.004
		ribbon.rotation.z=atan2(-span.x,span.y)
		ribbon.scale=Vector3(.037,maxf(.022,Vector2(span.x,span.y).length()),.004)
	dressing_pad.visible=phase>=.615
	dressing_pad.position=site+Vector3.BACK*.009
	dressing_pad.rotation.z=.12*side
	belly_wrap.visible=torso.visible and phase>=.72
	belly_wrap.position=site+Vector3(0.,-.01,.017)
	belly_wrap.scale.x=.235*clampf(wrap_progress*1.65,.35,1.)
	wrap_site(arm_wrap,site,.055,.15*side,wrap_progress if arm.visible else 0.,side)
	wrap_site(shin_wrap,site,.077,.26*side,wrap_progress if leg.visible else 0.,side)
