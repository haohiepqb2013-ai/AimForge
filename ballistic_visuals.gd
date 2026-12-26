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
	quad.size=Vector2(.071,.071)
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
	float chipped=r+.035*sin(a*6.)+.02*cos(a*11.);
	if(chipped>.47)discard;
	float ring=smoothstep(.21,.27,r)*(1.-smoothstep(.34,.47,chipped));
	vec3 edge=mix(vec3(.43,.38,.30),vec3(.63,.67,.69),metal_mark);
	vec3 center=mix(vec3(.033,.027,.021),vec3(.007),deep_mark);
	ALBEDO=mix(center,edge,ring);
	ROUGHNESS=mix(.92,.44,metal_mark);
	METALLIC=metal_mark*.67;
}
"""
	decal.shader=shader
	for i in MARK_COUNT:
		var plate=node(arena,quad,decal)
		var lodged=node(plate,bullet,copper)
		lodged.rotation.x=PI*.5
		lodged.position.z=.001
		plate.hide()
		marks.append([plate,lodged])

func shot(origin: Vector3,axis: Vector3,id: int,air: Vector3):
	if id<0 or id>=Flight.ZERO.size():return
	var row=traces[next_trace]
	next_trace=(next_trace+1)%TRACE_COUNT
	row.merge({"active":true,"stopped":false,"origin":origin,"axis":axis,"id":id,"air":air,"age":0.,"d":.30},true)
	row.beam.hide()
	row.tip.hide()

func impact(point: Vector3,normal: Vector3,tag: String):
	if normal.length_squared()<.25:return
	var pair=marks[next_mark]
	next_mark=(next_mark+1)%MARK_COUNT
	var metal=tag=="metal"
	pair[0].global_transform=Transform3D(Basis.looking_at(normal,Vector3.RIGHT if absf(normal.y)>.92 else Vector3.UP,true),point+normal*.003)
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
