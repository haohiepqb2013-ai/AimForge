extends RefCounted

# Only the two authored co-op operations create this controller.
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
	sun.directional_shadow_max_distance=[24.,32.,53.,80.][quality]
	sun.directional_shadow_mode=[0,0,1,2][quality]
	sun.shadow_blur=[.6,.7,1.,1.35][quality]
	sun.shadow_normal_bias=.7
	for p in doc.meta.trees:
		var pos=ground(p)
		var size=1.+.16*sin(p[1])
		if quality>=2:
			var key="spruce2" if quality==2 else "spruce"+str(posmod(int(pos.z),3))
			sprig(key,pos,size)
		else:pine(pos,size)
	for side in [-1,1]:
		var border_count=[26,38,44,49][quality]
		for i in border_count:
			var z=lerpf(doc.bounds[1],doc.bounds[3],float(i)/(border_count-1))
			var edge=ground([side*18.,z])+Vector3(side*(2.6+sin(i*4.)),0,0)
			var height=1.2+.42*cos(i*2.)
			if quality>=2:sprig("spruce2",edge,height)
			else:pine(edge,height)
		for i in 12:
			var end=ground([-17+i*3,side*(doc.bounds[3]-1)])+Vector3(0,0,side*4.)
			if quality>=2:sprig("spruce2",end,1.1+.24*sin(i*5.))
			else:pine(end,1.25)
	for p in doc.meta.bushes:
		var base=ground(p)
		thickets.append(base)
		for j in 7:
			var v=Vector3(.72*cos(j*2.4),.34,.67*sin(j*2.4))
			batch(base+v,Vector3(.56,.68+.32*cos(j),.56),Color("345536") if j%2 else Color("223f2a"),.36)
	var rng=RandomNumberGenerator.new()
	rng.seed=9461
	for i in [0,650,1800,3500][quality]:
		var spot=ground([rng.randf_range(-18.,18.),rng.randf_range(doc.bounds[1]+4.,doc.bounds[3]-2.)])
		if absf(spot.x-2.4*sin(spot.z*.17))<1.6:continue
		if quality>=2 and i%5==0:
			sprig("grass",spot,.68)
			continue
		for j in 3:
			var h=rng.randf_range(.11,.33)
			batch(spot+Vector3(.09*cos(j*2.),h*.4,.09*sin(j*2.)),Vector3(.045,h,.034),Color("667744"),.03)
	flush()
	for p in doc.meta.tents:
		var base=ground(p)
		for side in [-1,1]:
			var roof=g.mesh(g.arena,base+Vector3(side*1.32,2.52,0),Vector3(3.05,.10,4.7),Color("65704c"))
			roof.rotation.z=-side*.39
			if quality>=2:
				for seam in [-2.23,-1.12,0.,1.12,2.23]:
					var strap=g.mesh(g.arena,roof.position+Vector3(0,.057,seam),Vector3(3.09,.04,.055),Color("373b2c"))
					strap.rotation.z=roof.rotation.z
			if quality==3:
				for j in 6:
					g.mesh(g.arena,base+Vector3(side*2.35,.28+j*.28,2.07),Vector3(.16,.045,.12),Color("ac996c"))
			g.mesh(g.arena,base+Vector3(side*2.37,1.,1.99),Vector3(.10,2.05,.10),Color("38271e"))
		g.mesh(g.arena,base+Vector3(0,2.5,-1.97),Vector3(.075,1.1,.08),Color("513f29"))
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
		var log=g.mesh(g.arena,center+Vector3.UP*(.12+i*.06),Vector3(.18,.13,1.3),Color("563525"))
		log.rotation.y=i*1.7

func ground(p):
	return g.custom.ground_point(Vector2(p[0],p[1]))

func light(at,color,radius):
	var lamp=OmniLight3D.new()
	g.arena.add_child(lamp)
	lamp.position=at
	lamp.light_color=color
	lamp.light_energy=4.
	lamp.omni_range=radius
	lamp.shadow_enabled=quality==3 or (quality==2 and radius>10.)
	g.mesh(g.arena,at,Vector3.ONE*.17,color,true,true)
	lamps.append(at)

func pine(at,k):
	batch(at+Vector3.UP*3.,Vector3(.29,6.5,.29),Color("453326"),.65)
	for j in 4:
		var width=(2.35-.36*j)*k
		var tips=[0,3][quality]
		for i in tips:
			var a=i*TAU/tips+j*.62+at.z
			var v=Vector3(cos(a),0,sin(a))
			batch(at+Vector3.UP*(2.42+j*1.39)*k+v*width*.74,Vector3(width*.47,1.5*k,width*.47),Color("214331"),.04)
		batch(at+Vector3.UP*(3.9+j*1.42)*k,Vector3(width,3.7*k,width),[Color("163827"),Color("1f4731"),Color("265139"),Color("325d43")][j],.025)

func batch(pos,dimensions,color,ratio):
	if not groups.has(color):groups[color]=[ratio,[]]
	plant_count+=1
	groups[color][1].append(Transform3D(Basis.from_scale(dimensions),pos))

func sprig(key,at,k):
	if not detailed.has(key):detailed[key]=[]
	detailed[key].append(Transform3D(Basis(Vector3.UP,at.z*4.36)*k,at))
	plant_count+=1

func flush():
	for key in detailed:
		var mesh_node=g.art(g.arena,key)
		var field=MultiMeshInstance3D.new()
		var data=MultiMesh.new()
		data.transform_format=MultiMesh.TRANSFORM_3D
		data.mesh=mesh_node.mesh
		data.instance_count=detailed[key].size()
		for i in data.instance_count:data.set_instance_transform(i,detailed[key][i])
		mesh_node.free()
		field.multimesh=data
		var mat=StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo=true
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		mat.roughness=.97
		field.material_override=mat
		if key=="grass":field.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.arena.add_child(field)
	detailed.clear()
	for color in groups:
		var shape=CylinderMesh.new()
		shape.bottom_radius=1.
		shape.top_radius=groups[color][0]
		shape.height=1.
		shape.radial_segments=4 if color==Color("667744") else [5,7,9,12][quality]
		shape.rings=0
		var mat=StandardMaterial3D.new()
		mat.albedo_color=color
		shape.material=mat
		var batch_node=MultiMeshInstance3D.new()
		var data=MultiMesh.new()
		data.transform_format=MultiMesh.TRANSFORM_3D
		data.mesh=shape
		data.instance_count=groups[color][1].size()
		for i in data.instance_count:data.set_instance_transform(i,groups[color][1][i])
		batch_node.multimesh=data
		g.arena.add_child(batch_node)
	groups.clear()

func visible_contact(c,target):
	var reach=13.+c.skill*2.4
	if c.opponent and c.opponent.id>0 and c.opponent.noise_time>0. and c.opponent.noise==2:reach+=12.
	for lamp in lamps:
		var d=lamp.distance_to(target)
		if d<10. and not c.blocked(lamp,target):reach+=32.*(1.-d/10.)
	for shrub in thickets:
		if target.distance_to(shrub+Vector3.UP*.7)<1.25:
			reach*=.5
			break
	return c.actor.position.distance_to(target)<=reach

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
