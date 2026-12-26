extends RefCounted
const Recorder=preload("res://frame_recorder.gd")

const CELL=12.
const POOL_LIMIT=72
const STEM=Color("#503a2d")
var g
var branches=[]
var cells={}
var pieces=[]
var cursor=0
var materials=[]
var billboard_material
var twig_mesh
var needle_mesh
var bark_material
var leaf_material
var revised_shape: bool

const WIND_SHADER="""
shader_type spatial;
render_mode cull_disabled;
uniform vec3 wind;
uniform bool billboard = false;
uniform bool needle_detail = false;
uniform sampler2D silhouette : source_color, filter_linear_mipmap, repeat_disable;
void vertex(){
	vec3 origin = MODEL_MATRIX[3].xyz;
	float gust = sin(TIME * 1.38 + dot(origin.xz,vec2(.16,.097)));
	vec3 bend = wind * (.009 + gust * .004);
	VERTEX += inverse(mat3(MODEL_MATRIX)) * bend * COLOR.a;
	VERTEX.x += sin(TIME * 6.7 + VERTEX.y * 8.0 + origin.z) * .019 * COLOR.a;
	if (billboard){
		MODELVIEW_MATRIX = mat4(vec4(length(MODEL_MATRIX[0].xyz),0.,0.,0.),
			vec4(0.,length(MODEL_MATRIX[1].xyz),0.,0.),
			vec4(0.,0.,1.,0.), VIEW_MATRIX * MODEL_MATRIX[3]);
	}
}
void fragment(){
	ALBEDO = COLOR.rgb;
	if (billboard){
		vec4 texel = texture(silhouette,UV);
		if (texel.a < .5) discard;
		ALBEDO = texel.rgb;
	}
	if (needle_detail && !billboard && UV.x > .001){
		float along=UV.x;
		float offset=UV.y-0.5;
		float segment=fract(along*13.0-abs(offset)*4.3);
		float finest=abs(offset)*2.0;
		if (finest > .23 && segment > mix(.98,.52,finest)) discard;
		ALBEDO*=mix(.82,1.13,1.0-smoothstep(.12,.69,segment));
	}
	ROUGHNESS = .95;
}
"""

func _init(game,redesign: bool=false):
	g=game
	revised_shape=redesign
	var shader=Shader.new()
	shader.code=WIND_SHADER
	var solid=ShaderMaterial.new()
	solid.shader=shader
	solid.set_shader_parameter("needle_detail",redesign)
	materials.append(solid)
	billboard_material=solid.duplicate()
	billboard_material.set_shader_parameter("billboard",true)
	billboard_material.set_shader_parameter("silhouette",make_silhouette())
	materials.append(billboard_material)
	twig_mesh=BoxMesh.new()
	twig_mesh.size=Vector3(.72,.065,.065)
	needle_mesh=BoxMesh.new()
	needle_mesh.size=Vector3(.16,.015,.05)
	bark_material=material_for(STEM)
	leaf_material=material_for(Color("#46664a"))

func make_silhouette():
	var img=Image.create_empty(64,128,true,Image.FORMAT_RGBA8)
	img.fill(Color.TRANSPARENT)
	for y in 128:
		var h=1.-(y+.5)/128.
		var width=0.
		for tier in 7:
			var foot=.20+tier*.096
			var tip=foot+.31
			if h>=foot and h<=tip:
				var edge=(1.-(h-foot)/.31)*(.47-tier*.052)
				var serration=.86+.14*sin(y*1.9+tier)
				if revised_shape:serration=.95+.07*sin(y*.48+tier)+.061*cos(y*1.87)
				width=maxf(width,edge*serration)
		for x in 64:
			var lean=.027*sin(h*9.) if revised_shape else 0.
			var side=absf((x+.5)/64.-.5-lean)
			if side<width:
				img.set_pixel(x,y,Color("#355840").darkened(.31*side+.09*sin(x*1.9+y*2.4)))
			elif side<.028 and h<.73:img.set_pixel(x,y,STEM)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func cone(surface,a:Vector3,b:Vector3,shape:Vector2,sides:int,color:Color,flex:float):
	var direction=(b-a).normalized()
	var right=direction.cross(Vector3.RIGHT if absf(direction.x)<.8 else Vector3.UP).normalized()
	var up=direction.cross(right)
	for i in sides:
		var t=TAU*i/sides
		var next=TAU*(i+1)/sides
		var r=right*cos(t)+up*sin(t)
		var s=right*cos(next)+up*sin(next)
		for point in [a+r*shape.x,b+r*shape.y,a+s*shape.x,a+s*shape.x,b+r*shape.y,b+s*shape.y]:
			surface.set_color(Color(color.r,color.g,color.b,flex))
			surface.add_vertex(point)

func mesh_for(variant:int,lod:int):
	if revised_shape:return spruce_mesh(variant,lod)
	var surface=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng=RandomNumberGenerator.new()
	rng.seed=12640+variant*397
	var height=[7.7,8.7,7.1][variant]
	var spread=[1.88,1.55,2.08][variant]
	var offset=[-.08,.13,.06][variant]
	var tiers=7 if lod==0 else 5
	var rays=7 if lod==0 else 5
	var tufts=7 if lod==0 else 2
	var segments=8 if lod==0 else 4
	for i in 8:
		var start=float(i)/8.
		var end=float(i+1)/8.
		cone(surface,Vector3(offset*start,height*start,0),Vector3(offset*end,height*end,0),Vector2(.24*(1.-start)+.018,.24*(1.-end)+.018),8,STEM,0.)
	for layer in tiers:
		var t=float(layer)/tiers
		for ray in rays:
			var a=TAU*ray/rays+layer*1.42+rng.randf_range(-.21,.21)
			var axis=Vector3(cos(a),0,sin(a))
			var reach=spread*(1.-.84*t)*rng.randf_range(.76,1.22)
			var turn=Vector3(axis.z,0,-axis.x)
			var root=Vector3(offset*t,height*(.24+t*.7),0.)
			var tip=root+axis*reach+Vector3.UP*rng.randf_range(-.36,.1)
			if lod==0:cone(surface,root,tip,Vector2(.058*(1.-.62*t),.008),5,STEM,.18)
			for clump in tufts:
				var fraction=(clump+.7)/tufts
				var base=root.lerp(tip,fraction)+turn*rng.randf_range(-.34,.34)*reach
				var crest=base+Vector3.UP*reach*rng.randf_range(.5,.81)
				var tint=Color("#3e654c").darkened(rng.randf_range(0.,.34))
				cone(surface,base,crest,Vector2(reach*(.35-.12*fraction),.012),segments,tint,.45+.46*fraction)
	surface.generate_normals()
	return surface.commit()

# Each bough uses staggered needle sprays around a curved branch.
# Keeping the sails low and interrupted exposes branches in the lower crown.
func spruce_mesh(variant: int,lod: int) -> ArrayMesh:
	var surface=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng=RandomNumberGenerator.new()
	rng.seed=19418+variant*787
	var height=[7.7,8.7,7.1][variant]
	var spread=[1.88,1.55,2.08][variant]
	surface.set_uv(Vector2.ZERO)
	var sides=9 if lod==0 else 6
	var rings=[0.,.045,.14,.32,.54,.75,.92,1.]
	for ring in rings.size()-1:
		for i in sides:
			var shade=.10+.13*sin(i*3.1+variant)
			surface.set_color(STEM.darkened(shade))
			var a=trunk_vertex(i,sides,rings[ring],height,variant)
			var b=trunk_vertex(i+1,sides,rings[ring],height,variant)
			var c=trunk_vertex(i,sides,rings[ring+1],height,variant)
			var d=trunk_vertex(i+1,sides,rings[ring+1],height,variant)
			for point in [a,c,b,b,c,d]:surface.add_vertex(point)
	var tiers=10 if lod==0 else 7
	var rays=7 if lod==0 else 5
	var shoots=5 if lod==0 else 3
	for tier in tiers:
		var t=float(tier)/float(tiers-1)
		for segment in rays:
			var angle=TAU*segment/rays+tier*2.39996+rng.randf_range(-.27,.27)
			var dir=Vector3(cos(angle),0.,sin(angle))
			var side=Vector3(-dir.z,0.,dir.x)
			var start=Vector3.ZERO.lerp(trunk_axis(1.,height,variant),t)
			start.y=height*lerpf(.27,.975,t)+rng.randf_range(-.16,.16)*(1.-t)
			var reach=spread*lerpf(1.13,.09,t)*rng.randf_range(.76,1.24)
			var elbow=start+dir*reach*.52+Vector3.DOWN*reach*.14
			var tip=start+dir*reach+Vector3.UP*rng.randf_range(-.19,.14)*reach
			if lod==0:
				cone(surface,start,elbow,Vector2(.046*(1.-t)+.013,.024*(1.-t)+.005),4,STEM,.08)
				cone(surface,elbow,tip,Vector2(.025*(1.-t)+.005,.002),3,STEM,.24)
			for j in shoots:
				var u=float(j)/float(shoots-1)
				var sign_side=1. if j%2==0 else -1.
				var base=(start.lerp(elbow,u*2.) if u<.5 else elbow.lerp(tip,u*2.-1.))
				var leaf_length=reach*lerpf(.60,.31,u)*rng.randf_range(.80,1.19)
				var aim=(dir+side*sign_side*lerpf(.95,.15,u)).normalized()
				var tint=Color("#285039").lerp(Color("#58734a"),rng.randf()*.73)
				needle_spray(surface,base,aim,leaf_length,tint,.23+.6*u,lod)
	needle_spray(surface,trunk_axis(.94,height,variant),Vector3.UP,height*.061,Color("#466848"),.44,lod)
	surface.generate_normals()
	return surface.commit()

func trunk_axis(t: float,height: float,variant: int) -> Vector3:
	return Vector3([-.12,.22,.10][variant]*t*t+.055*sin(t*8.),height*t,.10*sin(t*4.+variant)*t)

func trunk_vertex(index: int,sides: int,t: float,height: float,variant: int) -> Vector3:
	var i=index%sides
	var angle=TAU*i/sides
	var profile=lerpf(.259,.010,smoothstep(.20,1.,t))*(.92+.08*cos(i*2.7+variant))
	var flare=pow(maxf(0.,1.-t/.14),1.85)*(.015+.060*absf(sin(i*1.62)))
	var perimeter=profile+flare
	return trunk_axis(t,height,variant)+Vector3(cos(angle)*perimeter,0.,sin(angle)*perimeter)

func needle_spray(surface: SurfaceTool,start: Vector3,dir: Vector3,length: float,tint: Color,flex: float,lod: int):
	var side=Vector3(-dir.z,0.,dir.x).normalized() if absf(dir.y)<.95 else Vector3.RIGHT
	var mid=start+dir*length*.48+Vector3.UP*length*.11
	var tip=start+dir*length+Vector3.DOWN*length*.075
	for sign_side in [-1.,1.]:
		var edge=mid+side*sign_side*length*.34+Vector3.DOWN*length*.10
		var lobe=start+dir*length*.76+side*sign_side*length*.35+Vector3.DOWN*length*.19
		surface.set_color(Color(tint.r,tint.g,tint.b,flex))
		spray_vertices(surface,[start,mid,edge,mid,lobe,edge,mid,tip,lobe],start,dir,side,length)
		if lod==0:
			var filament=lobe+side*sign_side*length*.12+Vector3.DOWN*length*.08
			var pale=tint.lightened(.09)
			surface.set_color(Color(pale.r,pale.g,pale.b,flex))
			spray_vertices(surface,[edge,lobe,filament,lobe,tip,filament],start,dir,side,length)
	surface.set_uv(Vector2.ZERO)

func spray_vertices(surface: SurfaceTool,points: Array,start: Vector3,dir: Vector3,side: Vector3,length: float):
	for point: Vector3 in points:
		var relative=point-start
		surface.set_uv(Vector2(.005+relative.dot(dir)/length,.5+relative.dot(side)/length))
		surface.add_vertex(point)

func billboard(height:float,width:float):
	var quad=QuadMesh.new()
	quad.size=Vector2(width,height)
	quad.center_offset=Vector3.UP*height*.5
	return quad

func add_branch(base:Vector3,scale:float):
	var direction=Vector3(cos(base.z*1.43),0,sin(base.z*1.43))
	var point=base+Vector3.UP*(2.12*scale)+direction*.62*scale
	var twig=MeshInstance3D.new()
	twig.mesh=twig_mesh
	twig.material_override=bark_material
	twig.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	twig.position=point
	twig.basis=Basis(Quaternion(Vector3.RIGHT,(direction+Vector3.UP*.16).normalized()))
	twig.visibility_range_end=30.
	g.arena.add_child(twig)
	var crown=AABB(base+Vector3(-1.55,2.,-1.55)*scale,Vector3(3.1,4.,3.1)*scale)
	var id=branches.size()
	var trunk=AABB(base+Vector3(-.235,0,-.235),Vector3(.47,6.6,.47))
	branches.append({"node":twig,"point":point,"broken":false,"crown":crown,"trunk":trunk})
	var lo=cell(crown.position)
	var hi=cell(crown.end)
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			var key=Vector2i(x,z)
			if not cells.has(key):cells[key]=[]
			cells[key].append(id)

func cell(p:Vector3):
	return Vector2i(floori(p.x/CELL),floori(p.z/CELL))

func trace(a:Vector3,b:Vector3,skip:Array,include_trunk=false):
	var lo=cell(a.min(b))
	var hi=cell(a.max(b))
	var best=a.distance_squared_to(b)+.0001
	var result=[]
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			for id in cells.get(Vector2i(x,z),[]):
				if id in skip:continue
				var branch=branches[id]
				var entry=branch.crown.intersects_segment(a,b)
				var snapped=false
				if not branch.broken:
					var twig=AABB(branch.point-Vector3(.23,.12,.23),Vector3(.46,.24,.46))
					var touch=twig.intersects_segment(a,b)
					if touch!=null:
						entry=touch
						snapped=true
				if include_trunk:
					var bark=branch.trunk.intersects_segment(a,b)
					if bark!=null and (entry==null or a.distance_squared_to(bark)<a.distance_squared_to(entry)):
						entry=bark
						snapped=false
				if entry!=null and a.distance_squared_to(entry)<best:
					best=a.distance_squared_to(entry)
					result=[id,entry,snapped]
	return result

func material_for(tint):
	var material=StandardMaterial3D.new()
	material.albedo_color=tint
	return material

func effect(id:int,point:Vector3,snapped:bool):
	if id<0 or id>=branches.size():return
	if snapped:
		branches[id].broken=true
		branches[id].node.hide()
	var rng=RandomNumberGenerator.new()
	rng.seed=id*2341+int(point.y*107.)
	for i in range(5+int(snapped)):
		var stick=snapped and i==5
		if pieces.size()<POOL_LIMIT:
			var node=MeshInstance3D.new()
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			g.arena.add_child(node)
			pieces.append({"node":node})
		var piece=pieces[cursor]
		cursor=(cursor+1)%POOL_LIMIT
		piece.node.mesh=twig_mesh if stick else needle_mesh
		piece.node.material_override=bark_material if stick else leaf_material
		piece.node.position=point
		piece.node.rotation=Vector3.ZERO
		piece.node.show()
		piece.velocity=Vector3(rng.randf_range(-1.2,1.2),rng.randf_range(.35,1.65),rng.randf_range(-1.2,1.2))
		piece.life=1.3 if stick else .72
		piece.spin=Vector3(rng.randf_range(2.,9.),rng.randf_range(-6.,6.),3.)

var last_wind=-1.
var wind=Vector3.ZERO

func tick(dt:float,elapsed:float):
	var sample_started=Recorder.clock()
	recorded_tick(dt, elapsed)
	Recorder.finish_part(12,sample_started)

func recorded_tick(dt:float,elapsed:float):
	if absf(elapsed-last_wind)>=.1:
		last_wind=elapsed
		wind=g.bullets.wind(elapsed)
		for material in materials:material.set_shader_parameter("wind",wind)
	for piece in pieces:
		if piece.life<=0.:continue
		piece.life-=dt
		if piece.life<=0.:
			piece.node.hide()
			continue
		piece.velocity+=(wind*.2+Vector3.DOWN*7.)*dt
		piece.node.position+=piece.velocity*dt
		piece.node.rotation+=piece.spin*dt
