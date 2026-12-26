extends RefCounted

const Flight=preload("res://flight.gd")
const TRACE_COUNT=24
const MARK_COUNT=56
var traces=[]
var marks=[]
var next_trace=0
var next_mark=0

func material(tint: Color,metal: float,glowing=false) -> StandardMaterial3D:
	var mat=StandardMaterial3D.new()
	mat.albedo_color=tint
	mat.metallic=metal
	mat.roughness=.38 if metal>0. else .95
	if glowing:
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.emission_enabled=true
		mat.emission=tint*.6
	return mat

func node(parent,shape: Mesh,mat: Material):
	var mesh=MeshInstance3D.new()
	mesh.mesh=shape
	mesh.material_override=mat
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)
	return mesh

func setup(arena):
	var streak=BoxMesh.new()
	streak.size=Vector3.ONE
	var bullet=SphereMesh.new()
	bullet.radius=.005
	bullet.height=.021
	bullet.radial_segments=6
	bullet.rings=2
	var glow=material(Color("#ffb66c"),0.,true)
	var copper=material(Color("#bd8a46"),.65,true)
	for i in TRACE_COUNT:
		var beam=node(arena,streak,glow)
		var tip=node(arena,bullet,copper)
		beam.hide()
		tip.hide()
		traces.append({"beam":beam,"tip":tip,"active":false})
	var quad=QuadMesh.new()
	quad.size=Vector2(.044,.044)
	var decal=ShaderMaterial.new()
	var shader=Shader.new()
	shader.code="""
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
instance uniform float metal_mark=0.0;
instance uniform float deep_mark=0.0;
void fragment(){
	vec2 uv=UV-.5;
	float a=atan(uv.y,uv.x);
	float r=length(uv);
	float grain=fract(sin(dot(floor(UV*64.),vec2(12.9898,78.233)))*43758.5453);
	float radius=r+.017*sin(a*7.)+.013*cos(a*13.)+.024*(grain-.5);
	if(radius>.43 || (radius>.34 && grain>.82))discard;
	float bore=1.-smoothstep(.095,.155,radius);
	float rim=smoothstep(.135,.20,radius)*(1.-smoothstep(.22,.34,radius));
	vec3 edge=mix(vec3(.20,.16,.12),vec3(.25,.27,.29),metal_mark);
	vec3 center=mix(vec3(.031,.024,.02),vec3(.012),deep_mark);
	ALBEDO=mix(edge*(.58+.21*grain+.18*rim),center,bore);
	ROUGHNESS=mix(.96,.56,metal_mark);
	METALLIC=metal_mark*.5;
}
"""
	decal.shader=shader
	for i in MARK_COUNT:
		var plate=node(arena,quad,decal)
		var lodged=node(plate,bullet,copper)
		lodged.rotation.x=PI*.5
		lodged.position.z=-.003
		lodged.scale=Vector3.ONE*.50
		plate.hide()
		marks.append([plate,lodged,""])

func shot(origin: Vector3,axis: Vector3,id: int,air: Vector3):
	if id<0 or id>=Flight.ZERO.size():return
	var row=traces[next_trace]
	next_trace=(next_trace+1)%TRACE_COUNT
	row.merge({"active":true,"stopped":false,"origin":origin,"axis":axis,"id":id,"air":air,"age":0.,"d":.30},true)
	row.beam.hide()
	row.tip.hide()

func impact(point: Vector3,normal: Vector3,tag: String):
	if normal.length_squared()<.25:return
	normal=normal.normalized()
	var metal=tag=="metal"
	var diameter=.037 if metal else (.034 if tag=="ground" else .047)
	var origin=point+normal*.0015
	for mark in marks:
		var plate: MeshInstance3D=mark[0]
		if not plate.visible or mark[2]!=tag:continue
		if plate.global_basis.z.normalized().dot(normal)<.97:continue
		var separation=plate.global_position-origin
		if absf(separation.dot(normal))<.0025 and separation.length_squared()<pow(diameter*.86,2):
			return
	var pair=marks[next_mark]
	next_mark=(next_mark+1)%MARK_COUNT
	pair[2]=tag
	var basis=Basis.looking_at(normal,Vector3.RIGHT if absf(normal.y)>.92 else Vector3.UP,true)
	basis=basis.rotated(normal,next_mark*2.39996).scaled_local(Vector3.ONE*(diameter/.044))
	pair[0].global_transform=Transform3D(basis,origin)
	pair[0].set_instance_shader_parameter("metal_mark",1. if metal else 0.)
	var lodged=metal and next_mark%3==1
	pair[1].visible=lodged
	pair[0].set_instance_shader_parameter("deep_mark",1. if metal and not lodged else 0.)
	pair[0].show()

func tick(dt: float,course,on_contact: Callable=Callable()):
	for row in traces:
		if not row.active:continue
		row.age+=dt
		var d=minf(130.,Flight.distance_at(row.id,row.age))
		var origin: Vector3=row.origin
		var point=Flight.point(origin,row.axis,row.id,d,row.air)
		var previous=Flight.point(origin,row.axis,row.id,row.d,row.air)
		var contact=course.surface_contact(previous,point) if course else []
		if d>=130. or row.age>.48 or row.get("stopped",false):
			row.active=false
			row.beam.hide()
			row.tip.hide()
			continue
		if not contact.is_empty():
			point=contact[0]
			if on_contact.is_valid():on_contact.call(point,contact[1],contact[2])
			d=(point-origin).dot(row.axis)
			row.stopped=true
		var tail=Flight.point(origin,row.axis,row.id,maxf(.30,d-minf(2.1,d*.24)),row.air)
		if point.distance_squared_to(tail)<.000001:continue
		var axis=(point-tail).normalized()
		var basis=Basis.looking_at(axis,Vector3.RIGHT if absf(axis.y)>.94 else Vector3.UP)
		row.beam.global_transform=Transform3D(basis.scaled_local(Vector3(.011,.011,point.distance_to(tail))),(point+tail)*.5)
		row.tip.global_transform=Transform3D(basis*Basis(Vector3.RIGHT,PI*.5),point)
		row.beam.show()
		row.tip.show()
		row.d=d
