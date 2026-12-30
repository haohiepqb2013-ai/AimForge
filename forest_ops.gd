extends RefCounted

# Shared presentation for the two forest missions.
class Rival:
	var ref
	var id
	func _init(unit):
		ref=weakref(unit)
		id=-unit.slot-1
	var c:
		get:return ref.get_ref()
	var body:
		get:return c.fight.enemy
	var prone:
		get:return c.prone_pose
	func eye():return c.actor.position
	func view():return Vector3(0,c.actor.rotation.y+PI,0)

var owner
var g
var lamps=[]
var papers=[]
var progress=0
var rivals=[]
var dispute=[]
var answer_at=0.
var next_check=0.
var split=false
var thickets=[]
var shrub_cells:Dictionary={}
var trees
var grass
var groups={}
var detailed={}
var quality=0
var plant_count=0
var team_colors=[Color("f03545"),Color("ffc233")]
var game:
	get:return owner.get_ref()

func start(session):
	owner=weakref(session)
	g=session.g
	trees=preload("res://forest_trees.gd").new(g,g.custom.get_meta("west_container",false))
	quality=clampi(int(g.opt("Quality")),0,3)
	var doc=g.custom.doc
	var soil=ShaderMaterial.new()
	soil.shader=Shader.new()
	soil.shader.code="""shader_type spatial;
	uniform int detail;
	uniform bool stone=false;
	varying vec3 world;
	void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
	float hash(vec2 p){return fract(sin(dot(p,vec2(41.13,17.71)))*413.73);}
	float patches(vec2 p){
		vec2 i=floor(p), f=smoothstep(vec2(0.),vec2(1.),fract(p));
		return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+1.),f.x),f.y);
	}
	void fragment(){
		vec2 p=world.xz;
		float k=patches(p*.45);
		if(detail>=1)k=mix(k,patches(p*2.),.35);
		if(detail>=2)k=mix(k,patches(p*12.),.16);
		if(detail==3)k+=.12*(patches(p*45.)-.5);
		float track=1.-smoothstep(1.,2.75,abs(p.x-2.4*sin(p.y*.17))+k);
		vec3 moss=mix(vec3(.064,.095,.047),vec3(.19,.25,.116),k);
		ALBEDO=mix(moss,vec3(.235,.178,.112),track*.8)*(.64+k*.66);
		if(stone){
			float veins=patches(world.xz*3.7+world.y*2.8);
			vec3 granite=mix(vec3(.065,.078,.09),vec3(.32,.33,.34),veins);
			ALBEDO=mix(granite,moss,smoothstep(.64,.93,(INV_VIEW_MATRIX*vec4(NORMAL,0.)).y)*.72);
		}
		ROUGHNESS=.96;
	}"""
	soil.set_shader_parameter("detail",quality)
	var granite=soil.duplicate()
	granite.set_shader_parameter("stone",true)
	for tile in g.arena.get_children():
		if tile is MeshInstance3D and tile.material_override==g.floor_mat:tile.material_override=soil
	for rock in doc.props:
		if rock.kind!="rock":continue
		var base=ground([rock.x,rock.z])
		var stone=MeshInstance3D.new()
		var surface=SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var count=[7,10,14,18][quality]
		var rings=[]
		for level in 4:
			var row=[]
			for j in count:
				var a=j*TAU/count
				var radius=[.58,.59,.46,.29][level]*(1.+.11*cos(rock.x+level+a*4.))
				row.append(base+Vector3(rock.w*(cos(a)*radius-.032*level),rock.h*([-.32,.49,.78,1.01][level]+.074*sin(rock.z+a*3.)),rock.d*sin(a)*radius))
			rings.append(row)
		for j in count:
			var n=(j+1)%count
			for level in 3:
				var r=rings[level]
				var s=rings[level+1]
				for v in [r[j],r[n],s[j],s[j],r[n],s[n]]:surface.add_vertex(v)
			for v in [rings[3][j],rings[3][n],base+Vector3(-.32,rock.h*1.03,0)]:surface.add_vertex(v)
		surface.generate_normals()
		stone.mesh=surface.commit()
		var mat=StandardMaterial3D.new()
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		mat.albedo_color=Color("686f69")
		stone.material_override=granite if quality>=2 else mat
		g.arena.add_child(stone)
	for c in g.squad.units:rivals.append(Rival.new(c))
	var env=g.cam.environment
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("101f38")
	env.fog_light_color=Color("182d40")
	env.fog_sky_affect=1.
	var sun=g.ultra.sun
	sun.shadow_enabled=int(g.opt("Quality"))>0
	sun.directional_shadow_max_distance=[0.,20.,28.,38.][quality]
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_blur=[.6,.7,1.,1.35][quality]
	sun.shadow_normal_bias=.7
	for p in doc.meta.trees:
		var pos=ground(p)
		var size=1.+.16*sin(p[1])
		var variant=posmod(int(pos.z),3)
		sprig("spruce"+str(variant),pos,size)
		trees.add_branch(pos,size)
	for side in [-1,1]:
		var border_count=[26,38,44,49][quality]
		for i in border_count:
			var z=lerpf(doc.bounds[1],doc.bounds[3],float(i)/(border_count-1))
			var edge=ground([side*18.,z])+Vector3(side*(2.6+sin(i*4.)),0,0)
			var scale=1.2+.42*cos(i*2.)
			sprig("spruce"+str(i%3),edge,scale)
		for i in 12:
			var edge=ground([-17+i*3,side*(doc.bounds[3]-1)])+Vector3(0,0,side*4.)
			sprig("spruce"+str(i%3),edge,1.1+.24*sin(i*5.))
	for p in doc.meta.bushes:
		var base=ground(p)
		thickets.append(base)
		var center:Vector3=base+Vector3.UP*.7
		for x in range(floori((center.x-1.25)/4.),floori((center.x+1.25)/4.)+1):
			for z in range(floori((center.z-1.25)/4.),floori((center.z+1.25)/4.)+1):
				var key:=Vector2i(x,z)
				if not shrub_cells.has(key):shrub_cells[key]=[]
				shrub_cells[key].append(center)
		for j in 7:
			var v=Vector3(.72*cos(j*2.4),.34,.67*sin(j*2.4))
			batch(base+v,Vector3(.56,.68+.32*cos(j),.56),Color("345536") if j%2 else Color("223f2a"),.36)
	build_grass(doc)
	flush()
	var camp_boxes: Dictionary={}
	for p in doc.meta.tents:
		var base=ground(p)
		for side in [-1,1]:
			var roof_pos=base+Vector3(side*1.32,2.52,0)
			var roof_roll=-side*.39
			camp_box(camp_boxes,roof_pos,Vector3(3.05,.10,4.7),Color("65704c"),roof_roll)
			if quality>=2:
				for seam in [-2.23,-1.12,0.,1.12,2.23]:
					camp_box(camp_boxes,roof_pos+Vector3(0,.057,seam),Vector3(3.09,.04,.055),Color("373b2c"),roof_roll)
			if quality==3:
				for j in 6:
					camp_box(camp_boxes,base+Vector3(side*2.35,.28+j*.28,2.07),Vector3(.16,.045,.12),Color("ac996c"))
			camp_box(camp_boxes,base+Vector3(side*2.37,1.,1.99),Vector3(.10,2.05,.10),Color("38271e"))
		camp_box(camp_boxes,base+Vector3(0,2.5,-1.97),Vector3(.075,1.1,.08),Color("513f29"))
		light(base+Vector3(0,1.86,.8),Color("ffbf77"),8.)
		var folder=g.mesh(g.arena,base+Vector3(0,.15,0),Vector3(.55,.085,.37),Color("ffc252"),false,true)
		g.mesh(folder,Vector3(0,.54,0),Vector3(.72,.1,.77),Color("fff3ce"),false,true)
		var label=Label3D.new()
		label.text="HỒ SƠ  "+str(papers.size()+1)
		label.font_size=36
		label.pixel_size=.004
		label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		label.visibility_range_end=14.
		label.modulate=Color("ffde8a")
		g.arena.add_child(label)
		label.position=base+Vector3.UP*.65
		papers.append([folder,label])
	var center=ground([0,doc.bounds[1]+18])
	for i in 6:
		var ember=g.mesh(g.arena,center+Vector3(.21*cos(i),.58,.22*sin(i)),Vector3(.28,.51+.22*sin(i*3.),.26),Color("ffac38"),true,true)
		ember.rotation.z=.35*cos(i)
	light(center+Vector3.UP*1.25,Color("ff963f"),13.)
	for i in 6:
		camp_box(camp_boxes,center+Vector3.UP*(.12+i*.06),Vector3(.18,.13,1.3),Color("563525"),i*1.7,Vector3.UP)
	# Only immutable camp decoration is batched. Intel, lights and collision data
	# keep their existing individual owners.
	if not camp_boxes.is_empty():
		var cube=BoxMesh.new()
		for color in camp_boxes:
			var material=StandardMaterial3D.new()
			material.albedo_color=color
			for placements in plant_cells(camp_boxes[color]).values():
				draw_cell(cube,material,placements,0.,0.,GeometryInstance3D.SHADOW_CASTING_SETTING_ON)

func camp_box(batches: Dictionary,at: Vector3,size: Vector3,color: Color,angle: float=0.,axis: Vector3=Vector3.BACK):
	if not g.custom.get_meta("west_container",false):
		var node=g.mesh(g.arena,at,size,color)
		node.rotation=axis*angle
		return
	if not batches.has(color):batches[color]=[]
	var rotation=Basis(axis,angle)
	batches[color].append(Transform3D(rotation*Basis.from_scale(size),at))

func build_grass(doc):
	grass=preload("res://forest_grass.gd").new(g,g.custom.get_meta("west_container",false))
	var random=RandomNumberGenerator.new()
	random.seed=9461
	var short_blades=[]
	var tall_blades=[]
	for i in [320,700,1500,2350][quality]:
		var x=random.randf_range(-18.,18.)
		var z=random.randf_range(doc.bounds[1]+4.,doc.bounds[3]-2.)
		var scale=random.randf_range(.72,1.29)
		if absf(x-2.4*sin(z*.17))<1.23:continue
		if grass.revised_shape:
			var patch=sin(x*.78+sin(z*.32))*cos(z*.58+x*.15)
			if patch<-.36:continue
			scale*=.76+.32*smoothstep(-.36,.65,patch)
		short_blades.append(Transform3D(Basis(Vector3.UP,i*2.4).scaled(Vector3.ONE*scale),ground([x,z])))
	# Tall patches have the same footprint and maximum height on all settings.
	for i in doc.meta.bushes.size():
		var shrub=doc.meta.bushes[i]
		var side=1. if shrub[0]>0. else -1.
		var center=Vector2(shrub[0]-side*1.05,shrub[1]+1.25*cos(i*2.4))
		if absf(center.x-2.4*sin(center.y*.17))<2.45:continue
		if not g.custom.bounds.grow(-1.6).has_point(center):continue
		var point=ground([center.x,center.y])
		grass.tall_cover.append(AABB(point-Vector3(.68,.05,.68),Vector3(1.36,.86,1.36)))
		for j in 12:
			var theta=j*2.39996+i
			var spread=sqrt((j+.5)/12.)*.93
			var spot=point+Vector3(cos(theta),0,sin(theta))*spread
			spot=g.custom.ground_point(Vector2(spot.x,spot.z))
			var scale=.83+.17*sin(j*2.7+i)
			tall_blades.append(Transform3D(Basis(Vector3.UP,theta).scaled(Vector3.ONE*scale),spot))
	plant_count+=short_blades.size()+tall_blades.size()
	grass.build(short_blades,false,quality)
	grass.build(tall_blades,true,quality)

func ground(p):
	return g.custom.ground_point(Vector2(p[0],p[1]))

func light(at,color,radius):
	var lamp=OmniLight3D.new()
	g.arena.add_child(lamp)
	lamp.position=at
	lamp.light_color=color
	lamp.light_energy=4.
	lamp.omni_range=radius
	lamp.shadow_enabled=false
	g.mesh(g.arena,at,Vector3.ONE*.17,color,true,true)
	lamps.append(at)

func batch(pos,dimensions,color,ratio):
	if not groups.has(color):groups[color]=[ratio,[]]
	plant_count+=1
	groups[color][1].append(Transform3D(Basis.from_scale(dimensions),pos))

func sprig(key,at,k):
	if not detailed.has(key):detailed[key]=[]
	detailed[key].append(Transform3D(Basis(Vector3.UP,at.z*4.36)*k,at))
	plant_count+=1

const CELL_SIZE=12.

func plant_cells(transforms):
	var cells={}
	for placement in transforms:
		var origin=placement.origin
		var cell=Vector2i(floori(origin.x/CELL_SIZE),floori(origin.z/CELL_SIZE))
		if not cells.has(cell):cells[cell]=[]
		cells[cell].append(placement)
	return cells

func draw_cell(mesh,material,placements,near,far,shadow,bounds_source=null):
	var center=Vector3.ZERO
	for placement in placements:center+=placement.origin
	center/=placements.size()
	var instances=MultiMesh.new()
	instances.transform_format=MultiMesh.TRANSFORM_3D
	instances.mesh=mesh
	instances.instance_count=placements.size()
	# Share the same conservative bounds across both LODs so switches line up.
	var bounds=AABB()
	var mesh_bounds=mesh.get_aabb() if bounds_source==null else bounds_source
	for i in placements.size():
		var local=placements[i]
		local.origin-=center
		instances.set_instance_transform(i,local)
		var plant=local*mesh_bounds
		bounds=plant if i==0 else bounds.merge(plant)
	var field=MultiMeshInstance3D.new()
	field.multimesh=instances
	field.material_override=material
	field.custom_aabb=bounds
	field.position=center
	field.visibility_range_begin=near
	field.visibility_range_end=far
	field.visibility_range_begin_margin=2. if near>0. else 0.
	field.visibility_range_end_margin=2. if far>0. else 0.
	field.cast_shadow=shadow
	g.arena.add_child(field)

func spruce_proxy(bounds:AABB):
	var surface=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var height=bounds.size.y
	var radius=maxf(bounds.size.x,bounds.size.z)*.5
	var center=bounds.get_center()
	# Opaque silhouette with overlapping crowns and a visible trunk.
	for layer in 5:
		var foot=bounds.position.y+height*(.21+layer*.112) if layer<4 else bounds.position.y
		var width=radius*[1.,.84,.65,.43,.075][layer]
		var peak=bounds.position.y+height*[.62,.75,.89,1.,.57][layer]
		var cap=Vector3(center.x,peak,center.z)
		var tint=[Color("#1e392b"),Color("#274435"),Color("#2d4a38"),Color("#334d3c"),Color("#4b3b2d")][layer]
		for segment in 7:
			var a=float(segment)*TAU/7.
			var b=float(segment+1)*TAU/7.
			var left=Vector3(center.x+cos(a)*width,foot,center.z+sin(a)*width)
			var right=Vector3(center.x+cos(b)*width,foot,center.z+sin(b)*width)
			for v in [left,right,cap,left,Vector3(center.x,foot,center.z),right]:
				surface.set_color(tint)
				surface.add_vertex(v)
	surface.generate_normals()
	return surface.commit()

func flush():
	var no_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for key in detailed:
		var cells_for_mesh=plant_cells(detailed[key]).values()
		var variant=int(key.trim_prefix("spruce"))
		var mid=trees.mesh_for(variant,1)
		var near=trees.mesh_for(variant,0) if quality>=2 else mid
		var bounds=near.get_aabb().grow(.3)
		var distant=trees.billboard(bounds.end.y,maxf(bounds.size.x,bounds.size.z))
		var near_end=[0.,0.,25.,33.][quality]
		if g.custom.get_meta("west_container",false) and quality==2:near_end=20.
		var mid_end=[28.,36.,54.,65.][quality]
		var proxy=spruce_proxy(bounds) if quality==3 else null
		for placements in cells_for_mesh:
			if near_end>0.:
				draw_cell(near,trees.materials[0],placements,0.,near_end,no_shadow,bounds)
			draw_cell(mid,trees.materials[0],placements,near_end,mid_end,no_shadow,bounds)
			draw_cell(distant,trees.billboard_material,placements,mid_end,0.,no_shadow,bounds.grow(bounds.size.x*.35))
			if proxy:
				draw_cell(proxy,null,placements,0.,36.,GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY,bounds)
	detailed.clear()
	var leafy_shrub=grass.shrub_mesh() if grass.revised_shape else null
	for color in groups:
		var shape: Mesh=leafy_shrub
		if not shape:
			var block=CylinderMesh.new()
			block.bottom_radius=1.
			block.top_radius=groups[color][0]
			block.height=1.
			block.radial_segments=[5,7,9,12][quality]
			block.rings=0
			shape=block
		var mat=StandardMaterial3D.new()
		mat.albedo_color=color
		if leafy_shrub:
			mat.vertex_color_use_as_albedo=true
			mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		for placements in plant_cells(groups[color][1]).values():
			draw_cell(shape,mat,placements,0.,0.,no_shadow)
	groups.clear()

func tree_impact(checker,a,b,group):
	var touched=group.get("trees",[])
	if touched.size()>=4:return
	var contact=trees.trace(a,b,touched,true)
	if contact.is_empty():return
	var before=a.move_toward(contact[1],maxf(0.,a.distance_to(contact[1])-.035))
	if checker.blocked(a,before):return
	touched.append(contact[0])
	group["trees"]=touched
	trees.effect(contact[0],contact[1],contact[2])
	g.room.broadcast(["tree_fx",g.room.epoch,contact[0],contact[1],contact[2]])

var light_frame:=-1
var lighting:Dictionary={}

func target_lighting(c,target:Vector3) -> Vector2:
	# Only static lamp-to-point visibility and bushes are shared. The
	# observer-to-point ray, tree cover, hearing and grass stay per bot.
	var frame:=Engine.get_process_frames()
	if frame!=light_frame:
		lighting.clear()
		light_frame=frame
	if lighting.has(target):return lighting[target]
	var bonus:=0.
	for lamp:Vector3 in lamps:
		var d=lamp.distance_to(target)
		if d<10. and not c.blocked(lamp,target):bonus+=32.*(1.-d/10.)
	var scale:=1.
	for shrub:Vector3 in shrub_cells.get(Vector2i(floori(target.x/4.),floori(target.z/4.)),[]):
		if target.distance_to(shrub)<1.25:
			scale=.5
			break
	var result:=Vector2(bonus,scale)
	lighting[target]=result
	return result

func visible_contact(c,target:Vector3):
	var reach=13.+c.skill*2.4
	if c.opponent and c.opponent.id>0 and c.opponent.noise_time>0. and c.opponent.noise==2:reach+=12.
	var light:=target_lighting(c,target)
	reach=(reach+light.x)*light.y
	var distance=c.actor.position.distance_to(target)
	if distance>reach:return false
	if distance>5. and grass.hides_low_target(c.aim_from(),target):reach*=.64
	if distance>reach:return false
	if distance>8. and distance>reach*.57:
		return trees.trace(c.aim_from(),target,[]).is_empty()
	return true

func apply(mask):
	progress=mask
	for i in papers.size():
		for node in papers[i]:node.visible=not bool(progress&(1<<i))

func collect():
	for i in papers.size():
		if progress&(1<<i):continue
		var p=papers[i][0].position
		for u in game.units.values():
			if u.body.hp<=0 or u.base.distance_to(p)>1.35 or u.c.blocked(u.eye(),p):continue
			apply(progress|(1<<i))
			g.room.broadcast(["intel",g.room.epoch,progress])
			break

func status():
	var count=(progress&1)+((progress>>1)&1)
	var text="Hồ sơ %d/2"%count
	if game.me and count<2:
		var delta=Vector3.INF
		for i in papers.size():
			if progress&(1<<i):continue
			var v=papers[i][0].position-game.me.base
			if v.length()<delta.length():delta=v
		var local=delta.rotated(Vector3.UP,-g.cam.rotation.y)
		var arrow=["↑","↗","→","↘","↓","↙","←","↖"][posmod(roundi(atan2(local.x,-local.z)*4./PI),8)]
		text+="  %s %d m • Lại gần để lấy"%[arrow,ceili(delta.length())]
	return text

func band(c,id):
	c.psyche.team=id
	var arm=c.limbs[1][0].get_node_or_null("TeamArmband")
	if arm:arm.mesh.material.albedo_color=team_colors[id]

func say(c,key):
	var banter=g.squad.banter
	var index=banter.next_variant(key)
	banter.show_line(c,key,index)
	banter.next_line=banter.clock+3.1
	g.room.broadcast(["taunt",g.room.epoch,-c.slot-1,key,index,c.actor.position])

func politics():
	if split:return
	if not dispute.is_empty():
		if game.elapsed<answer_at:return
		var a=dispute[0]
		var b=dispute[1]
		dispute.clear()
		if a.fight.enemy.hp<=0 or b.fight.enemy.hp<=0 or a.anchor().distance_to(b.anchor())>19.:return
		say(b,"refuse")
		if randf()<.45:
			split=true
			band(a,1)
			for member in g.squad.units:
				if member!=a and member!=b and member.psyche.kind in [1,3] and member.anchor().distance_to(a.anchor())<15.:
					band(member,1)
			a.route.clear()
			var away=a.anchor()-b.anchor()
			var dest=a.anchor()+away.normalized()*5.
			if g.custom.bounds.grow(-1.).has_point(dest):
				a.plan(dest,g.custom.ground_point(dest).y)
				a.set_phase(a.Phase.RUN)
			else:a.flank()
		return
	if game.elapsed<next_check:return
	next_check=game.elapsed+5.
	for a in g.squad.units:
		if a.phase in [a.Phase.DOWN,a.Phase.OPEN] or a.psyche.kind not in [1,3]:continue
		if not a.tracking and a.memory<=0. and a.psyche.pressure<.3:continue
		if a.fight.enemy.busy():continue
		for b in g.squad.units:
			if b.phase in [b.Phase.DOWN,b.Phase.OPEN] or b.psyche.kind not in [0,2,5]:continue
			if b.fight.enemy.busy() or a.anchor().distance_to(b.anchor())>14. or a.blocked(a.actor.position,b.actor.position):continue
			if randf()>.25+.5*b.psyche.pressure:return
			dispute=[a,b]
			answer_at=game.elapsed+3.2
			say(a,"dispute")
			return
