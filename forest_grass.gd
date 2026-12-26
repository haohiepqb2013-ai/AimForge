extends RefCounted
const Recorder=preload("res://frame_recorder.gd")

const CELL=12.
const TOUCH_CELL=1.5
const SAMPLE_TIME=.05
const MAX_SPEED=7.
const SHADER="""
shader_type spatial;
render_mode cull_disabled;
uniform vec3 wind;
uniform bool tall;
varying float blade_height;
void vertex(){
	float height=UV.y;
	vec2 origin=MODEL_MATRIX[3].xz;
	float gust=.67+.33*sin(TIME*1.7+dot(origin,vec2(.18,.13)));
	vec2 direction=INSTANCE_CUSTOM.xy*2.0-1.0;
	float pressure=INSTANCE_CUSTOM.z;
	float ripple=sin(TIME*11.0+dot(origin,vec2(.92,1.13)));
	float flex=height*height;
	vec2 bend=wind.xz*gust*(tall ? .013 : .006);
	bend+=direction * pressure * (tall ? .30+.18*ripple : .29);
	VERTEX+=(inverse(mat3(MODEL_MATRIX))*vec3(bend.x,0.,bend.y))*flex;
	if(!tall) VERTEX.y*=1.0-.68*pressure*height;
	blade_height=height;
}
void fragment(){
	ALBEDO=COLOR.rgb * mix(.65,1.08,blade_height);
	ROUGHNESS=.96;
}
"""

var game
var grass_grid={}
var active={}
var contacts={}
var tall_cover=[]
var materials=[]
var time_until_sample=0.
var revised_shape: bool

func _init(owner,redesign: bool=false):
	game=owner
	revised_shape=redesign

func bucket(position:Vector3,size:float):
	return Vector2i(floori(position.x/size),floori(position.z/size))

func blade(surface,stem:Vector3,side:Vector3,lean:Vector3,height:float,width:float,tint:Color):
	for pair in [[0.,.54],[.54,1.]]:
		var a:float=pair[0]
		var b:float=pair[1]
		for uv in [Vector2(-1,a),Vector2(1,a),Vector2(-1,b),Vector2(1,a),Vector2(1,b),Vector2(-1,b)]:
			var lift=uv.y
			surface.set_uv(Vector2((uv.x+1.)*.5,lift))
			surface.set_color(tint)
			surface.add_vertex(stem+side*uv.x*width*(1.-lift)+Vector3.UP*height*lift+lean*lift*lift)

func mesh(tall:bool,quality:int):
	var surface=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var random=RandomNumberGenerator.new()
	random.seed=7906+int(tall)
	var count=[3,4,6,8][quality] if tall else [3,4,5,6][quality]
	for i in count:
		var angle=i*TAU/count+random.randf_range(-.24,.24)
		var radial=Vector3(cos(angle),0,sin(angle))
		var height=random.randf_range(.60,.95) if tall else random.randf_range(.17,.32)
		var tint=Color("#718055").lerp(Color("#8c794f"),random.randf()*.65) if tall else Color("#455c38").lerp(Color("#829154"),random.randf()*.65)
		var stem=radial*random.randf_range(.035,.19)
		if revised_shape:
			stem=radial*random.randf_range(.014,.115 if tall else .087)
			var lean=radial*height*random.randf_range(.22,.68)
			var cross=Vector3(-radial.z,0.,radial.x)
			var color=tint.darkened(random.randf_range(0.,.16))
			curved_leaf(surface,stem,cross,lean,height,random.randf_range(.015,.030) if tall else random.randf_range(.010,.019),color)
		else:
			blade(surface,stem,Vector3(-radial.z,0,radial.x),radial*height*.38,height,.054 if tall else .035,tint)
	surface.generate_normals()
	return surface.commit()

func curved_leaf(surface: SurfaceTool,stem: Vector3,side: Vector3,lean: Vector3,height: float,width: float,tint: Color):
	var root=stem
	var knee=stem+Vector3.UP*height*.38+lean*.09
	var shoulder=stem+Vector3.UP*height*.75+lean*.47
	var tip=stem+Vector3.UP*height+lean
	var places=[root-side*width*.60,root+side*width*.60,
		knee-side*width,knee+side*width,
		shoulder-side*width*.56,shoulder+side*width*.56,tip]
	var levels=[0.,0.,.38,.38,.75,.75,1.]
	surface.set_color(tint)
	for index in [0,1,2,1,3,2,2,3,4,3,5,4,4,5,6]:
		surface.set_uv(Vector2(float(index%2),levels[index]))
		surface.add_vertex(places[index])

func shrub_mesh() -> ArrayMesh:
	var surface=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 11:
		var angle=i*2.39996
		var axis=Vector3(cos(angle),0.,sin(angle))
		var side=Vector3(-axis.z,0.,axis.x)
		var root=axis*.12-Vector3.UP*.46
		var tip=axis*(.36+.13*sin(i*2.23))+Vector3.UP*(.33+.09*cos(i*1.72))
		for j in 4:
			var u=(j+1.)/4.
			var mid=root.lerp(tip,u)
			var end=mid+axis*.18+Vector3.DOWN*(.05+j*.012)
			var span=side*(.12-.013*j)
			var crest=mid.lerp(end,.52)+Vector3.UP*.045
			for sign_side in [-1.,1.]:
				var shade=.65+.21*u+.08*sin(i*4.2+j)
				surface.set_color(Color(shade,shade,shade))
				for vertex in [mid,crest,mid.lerp(end,.32)+span*sign_side,
					crest,end,mid.lerp(end,.32)+span*sign_side]:
					surface.add_vertex(vertex)
	surface.generate_normals()
	return surface.commit()

func build(positions:Array,tall:bool,quality:int):
	var cells={}
	for transform in positions:
		var id=bucket(transform.origin,CELL)
		if not cells.has(id):cells[id]=[]
		cells[id].append(transform)
	var geometry=mesh(tall,quality)
	var shader=Shader.new()
	shader.code=SHADER
	var material=ShaderMaterial.new()
	material.shader=shader
	material.set_shader_parameter("tall",tall)
	materials.append(material)
	for batch in cells.values():
		var center=Vector3.ZERO
		for transform in batch:center+=transform.origin
		center/=batch.size()
		var instances=MultiMesh.new()
		instances.transform_format=MultiMesh.TRANSFORM_3D
		instances.use_custom_data=true
		instances.mesh=geometry
		instances.instance_count=batch.size()
		var bounds=AABB()
		for i in batch.size():
			var transform=batch[i]
			var position=transform.origin
			transform.origin-=center
			instances.set_instance_transform(i,transform)
			instances.set_instance_custom_data(i,Color(.5,.5,0.,0.))
			var id=bucket(position,TOUCH_CELL)
			if not grass_grid.has(id):grass_grid[id]=[]
			grass_grid[id].append({"batch":instances,"index":i,"point":position,"tall":tall,"bend":Vector2.ZERO,"strength":0.})
			var limits=transform*geometry.get_aabb()
			bounds=limits if i==0 else bounds.merge(limits)
		var node=MultiMeshInstance3D.new()
		node.multimesh=instances
		node.material_override=material
		node.custom_aabb=bounds.grow(.65)
		node.position=center
		node.visibility_range_end=([26.,33.,42.,52.] if tall else [16.,22.,28.,36.])[quality]
		node.visibility_range_end_margin=2.
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		game.arena.add_child(node)

func push(from:Vector3,to:Vector3,speed:float):
	if speed<.2:return
	var travel=to-from
	var along=Vector2(travel.x,travel.z).normalized()
	var radius=Vector3(.73,0,.73)
	var lo=bucket(from.min(to)-radius,TOUCH_CELL)
	var hi=bucket(from.max(to)+radius,TOUCH_CELL)
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			for grass in grass_grid.get(Vector2i(x,z),[]):
				var foot=Geometry3D.get_closest_point_to_segment(grass.point,from,to)
				if absf(foot.y-grass.point.y)>.44 or absf(to.y-grass.point.y)>.44:continue
				var offset=Vector2(grass.point.x-foot.x,grass.point.z-foot.z)
				var reach=.72 if grass.tall else .53
				var distance=offset.length()
				if distance>=reach:continue
				var strength=(1.-smoothstep(.08,reach,distance))
				strength*=lerpf(.24,1.,clampf(speed/MAX_SPEED,0.,1.)) if grass.tall else .93
				if strength<grass.strength:continue
				grass.strength=strength
				grass.bend=along if grass.tall or distance<.01 else offset.normalized()
				active[Vector2i(grass.batch.get_instance_id(),grass.index)]=grass

func sample_positions(feet:Dictionary,dt:float):
	for id in feet:
		var point=feet[id]
		if not contacts.has(id):continue
		var before=contacts[id]
		var distance=Vector2(point.x-before.x,point.z-before.z).length()
		if distance<=.75:push(before,point,distance/dt)
	contacts=feet

func recover(dt:float):
	for id in active.keys():
		var grass=active[id]
		var rate=2.15 if grass.tall else .85
		grass.strength=move_toward(grass.strength,0.,dt*rate)
		grass.batch.set_instance_custom_data(grass.index,Color(.5+.5*grass.bend.x,.5+.5*grass.bend.y,grass.strength,0.))
		if grass.strength<=0.:active.erase(id)

func tick(session,dt:float,wind:Vector3):
	var sample_started=Recorder.clock()
	recorded_tick(session, dt, wind)
	Recorder.finish_part(11,sample_started)

func recorded_tick(session,dt:float,wind:Vector3):
	time_until_sample+=dt
	if time_until_sample<SAMPLE_TIME:return
	var step=time_until_sample
	time_until_sample=0.
	for material in materials:material.set_shader_parameter("wind",wind)
	recover(step)
	var feet={}
	for pawn in session.units.values():
		if pawn.body.hp>0 and pawn.jump<.22:feet[pawn.id]=pawn.base
	for bot in game.squad.units:
		if bot.fight.enemy.hp<=0 or not bot.actor.visible:continue
		var anchor=bot.anchor()
		feet[-bot.slot-1]=Vector3(anchor.x,bot.floor_y,anchor.y)
	sample_positions(feet,step)

func hides_low_target(eye:Vector3,target:Vector3):
	for patch in tall_cover:
		if patch.has_point(target) and patch.intersects_segment(eye,target)!=null:return true
	return false
