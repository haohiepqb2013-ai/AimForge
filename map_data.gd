extends RefCounted
# Data only. A map never loads code, paths or external resources.
const MAX_BYTES=2097152
const MATERIALS={"grass":"grass","stone":"stone","concrete":"stone","asphalt":"stone",
	"dirt":"grass","mud":"grass","metal":"stone","wood":"stone"}
const WEATHER={"clear":-1,"snow":0,"dust":1,"rain":2,"embers":3}
var doc={}
var bounds=Rect2()
var spawn=Vector3.ZERO
var heading=0.
var gates=[]
var cover=[]
var cargo_indices={}
var solids=[]
var shaped=[]
var colors=[]
var nav=AStarGrid2D.new()
var weather=-1
var theme=0
var surfaces=[]
var terrain

static func number(v):
	return (v is float or v is int) and is_finite(float(v))

static func vector(v,n):
	if not v is Array or v.size()!=n:return false
	for x in v:
		if not number(x) or absf(x)>10000:return false
	return true

static func color(v):
	if not v is String or v.length()!=7 or v[0]!="#":return false
	for k in v.substr(1):
		if not "0123456789abcdefABCDEF".contains(k):return false
	return true

func validate(source,baked_path=""):
	if source.to_utf8_buffer().size()>MAX_BYTES:return "Tệp JSON vượt 2 MiB."
	var reader=JSON.new()
	if reader.parse(source)!=OK:return "Dòng %d • %s"%[reader.get_error_line()+1,reader.get_error_message()]
	var d=reader.data
	if not d is Dictionary or not number(d.get("version")) or d.version not in [1.,2.]:return "Cần đối tượng JSON có version = 1 hoặc 2."
	for key in d:
		if d.version==2 and key in ["platforms","ramps","stairs","props","terrain"]:continue
		if not key in ["version","name","bounds","player","theme","weather","sun","ground","speaker","gates","cover","obstacles","backdrop","meta","surfaces"]:
			return "Trường chưa hỗ trợ • "+str(key).left(35)
	if not d.get("backdrop",true) is bool:return "backdrop phải là true hoặc false."
	var title=d.get("name")
	if not title is String or title.strip_edges().is_empty() or title.length()>34 or "\n" in title or "\r" in title:return "Tên map cần 1–34 ký tự trên một dòng."
	if not vector(d.get("bounds"),4):return "bounds cần [xMin, zMin, xMax, zMax]."
	var a=d.bounds
	bounds=Rect2(a[0],a[1],a[2]-a[0],a[3]-a[1])
	if minf(bounds.size.x,bounds.size.y)<6:return "Kiểm tra thứ tự bounds. Mỗi chiều cần ít nhất 6 m."
	var lo=Vector2i(((bounds.position+Vector2.ONE*.6)*2.).ceil())
	var hi=Vector2i(((bounds.end-Vector2.ONE*.6)*2.).floor())
	var region=Rect2i(lo,hi-lo+Vector2i.ONE)
	if region.get_area()>400000:return "Lưới đường đi vượt 400.000 ô. Hãy giảm diện tích."
	if not vector(d.get("player"),3):return "player cần [x, z, yaw]."
	spawn=Vector3(d.player[0],0,d.player[1])
	heading=deg_to_rad(d.player[2])
	var auto_height=d.has("terrain") and vector(d.get("speaker"),2)
	if auto_height:d.speaker=[d.speaker[0],0.,d.speaker[1]]
	elif d.has("terrain") and vector(d.get("speaker"),3) and d.speaker[1]==0.:
		auto_height=true
	if not vector(d.get("speaker"),3) or not bounds.has_point(Vector2(d.speaker[0],d.speaker[2])):return "speaker cần [x, y, z] trong sân."
	if not d.has("terrain") and d.speaker[1]<0:return "Loa nằm dưới mặt sân."
	var t=d.get("theme",0)
	if not number(t) or t!=floor(t) or t<0 or t>4:return "theme phải là số nguyên từ 0 đến 4."
	theme=int(t)
	surfaces.clear()
	var zones=d.get("surfaces",[])
	if not zones is Array or zones.size()>64:return "Tối đa 64 vùng vật liệu."
	for z in zones:
		if not z is Array or z.size()!=5 or not vector(z.slice(0,4),4) or not z[4] is String or not MATERIALS.has(z[4]) or z[2]<=0 or z[3]<=0:
			return "Vùng cần [x, z, rộng, sâu, vật liệu]."
		surfaces.append([Rect2(z[0],z[1],z[2],z[3]),MATERIALS[z[4]]])
	var sky=d.get("weather","clear")
	if not sky is String or not WEATHER.has(sky):return "Thời tiết gồm clear, snow, rain, dust hoặc embers."
	weather=WEATHER[sky]
	var sun=d.get("sun",{})
	if not sun is Dictionary or not vector(sun.get("angles",[-40,120]),2):return "sun.angles cần [pitch, yaw]."
	for key in sun:
		if not key in ["angles","color","energy","ambient","fog"]:return "Trường sun không hợp lệ • "+key.left(25)
	if not color(sun.get("color","#ffffff")) or not color(d.get("ground","#687781")):return "Màu cần mã #RRGGBB."
	for k in ["energy","ambient","fog"]:
		var v=sun.get(k,0)
		if not number(v) or v<0 or v>(.08 if k=="fog" else 6.):return "Giá trị sun."+k+" không hợp lệ."
	if not d.get("obstacles") is Array or not d.get("cover",[]) is Array or not d.get("gates") is Array or d.gates.is_empty():return "Cần mảng obstacles và ít nhất một cửa trong gates."
	# Bound setup cost by the combined grid and geometry workload, not four slots.
	var budget=4000000-region.get_area()-(d.gates.size()+d.get("cover",[]).size()+1)*(d.obstacles.size()+d.gates.size())
	if budget<0:return "Quá nhiều cặp cửa, điểm nấp và vật cản cần kiểm tra."
	nav.region=region
	nav.cell_size=Vector2.ONE*.5
	nav.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav.default_compute_heuristic=AStarGrid2D.HEURISTIC_OCTILE
	nav.default_estimate_heuristic=AStarGrid2D.HEURISTIC_OCTILE
	nav.update()
	for i in d.obstacles.size():
		var row=d.obstacles[i]
		var hint="Vật cản %d • "%(i+1)
		if d.version==2:
			if row is Dictionary:
				shaped.append(row)
				continue
			# Keep [x,z,w,h,d,color], optionally append yaw or a settings object.
			if row is Array and row.size() in [6,7] and (row.back() is Dictionary or number(row.back())):
				if not vector(row.slice(0,5),5):return hint+"cần [x,z,w,h,d]."
				var opts=row.back() if row.back() is Dictionary else {"yaw":row.back()}
				var block={"x":row[0],"z":row[1],"w":row[2],"h":row[3],"d":row[4]}
				if row.size()==7:block.color=row[5]
				block.merge(opts)
				shaped.append(block)
				continue
		if not row is Array or not row.size() in [5,6] or not vector(row.slice(0,5),5):return hint+"cần [x, z, rộng, cao, sâu] và màu tùy chọn."
		if row.size()==6 and not color(row[5]):return hint+"màu cần #RRGGBB."
		var size=Vector3(row[2],row[3],row[4])
		if minf(size.x,minf(size.y,size.z))<.1:return hint+"kích thước tối thiểu 0,1 m."
		var box=AABB(Vector3(row[0]-size.x*.5,0,row[1]-size.z*.5),size)
		var foot=Rect2(box.position.x,box.position.z,size.x,size.z)
		if not bounds.grow(.001).encloses(foot):return hint+"vượt biên map."
		var r=foot.grow(.54)
		var start=Vector2i((r.position*2.).ceil())
		var area=Rect2i(start,Vector2i((r.end*2.).floor())-start+Vector2i.ONE).intersection(region)
		budget-=area.get_area()+350
		if budget<0:return "Bố cục quá phức tạp. Hãy gộp các vật cản trùng nhau."
		if area.has_area():nav.fill_solid_region(area,true)
		if d.version==2 and size.y>=.45 and size.y<=1.55 and minf(size.x,size.z)>=.4:
			cargo_indices[solids.size()]=size
		solids.append(box)
		colors.append(Color(row[5] if row.size()==6 else "#657483"))
	if d.version==2:
		terrain=preload("res://terrain.gd").new()
		var error=terrain.parse(d,self)
		if error!="":return error
		if terrain.heightfield:
			spawn.y=terrain.soil(spawn)
			var surface=terrain.heightfield.ground_y(d.speaker[0],d.speaker[2])
			if auto_height:d.speaker[1]=surface+4.6
			elif d.speaker[1]<surface-.001:return "Loa nằm dưới mặt địa hình."
		if (d.gates.size()+d.get("cover",[]).size())*region.get_area()>4000000:return "Quá nhiều lối cần kiểm tra."
		if not terrain.load_baked_graph(baked_path,source,region) and not terrain.build_graph(region,spawn):return "Quá nhiều lớp hoặc không có lối đi tại vị trí xuất phát."
	var origin=Vector2(spawn.x,spawn.z)
	if not open_point(origin):return "Vị trí người chơi sát tường, ngoài sân hoặc nằm trong vật cản."
	for i in d.gates.size():
		var gate=d.gates[i]
		var hint="Cửa %d • "%(i+1)
		if not vector(gate,3) or not gate[2] in [0.,90.,-90.,180.]:return hint+"dùng [x, z, yaw] với 0, 90, -90 hoặc 180."
		var p=Vector2(gate[0],gate[1])
		var angle=deg_to_rad(gate[2])
		var direction=Vector2(sin(angle),cos(angle))
		var edge=bounds.get_center()-direction*bounds.size*.5
		if absf((p-edge).dot(direction))>.01:return hint+"đặt sát biên và quay vào trong."
		for other in gates:
			if p.distance_to(other.point)<3.6:return hint+"hai cửa quá gần nhau."
		var entry=p+direction*1.5
		if not open_point(entry) or not bounds.has_point(entry+direction.orthogonal()*1.6) or not bounds.has_point(entry-direction.orthogonal()*1.6):return hint+"cửa bị chắn hoặc quá sát góc."
		if terrain:
			for j in 16:
				var q=p+direction*j*.1
				if not terrain.clear_body(ground_point(q),2.,.55):return hint+"địa hình chắn lối vào."
		for box in solids:
			if box.grow(.56).intersects_segment(ground_point(p)+Vector3.UP*.05,ground_point(entry)+Vector3.UP*.05)!=null:return hint+"có vật cản chắn lối vào."
		if not reachable(origin,entry):return hint+"không có lối đến người chơi."
		gates.append({"point":p,"angle":angle,"direction":direction,"entry":entry,"y":ground_point(p).y,"entry_y":ground_point(entry).y})
	for i in d.get("cover",[]).size():
		var row=d.cover[i]
		if not vector(row,2):return "Điểm nấp %d cần [x, z]."%(i+1)
		var p=Vector2(row[0],row[1])
		if not open_point(p) or not reachable(origin,p):return "Điểm nấp %d bị chắn hoặc không đến được."%(i+1)
		cover.append(p)
	doc=d
	return ""

func ground_point(p):
	var point=Vector3(p.x,0,p.y)
	if terrain:point.y=terrain.soil(point)
	return point

func cell(p):
	return Vector2i((p*2.).round())
func open_point(p):
	if not bounds.grow(-.46).has_point(p):return false
	if terrain:
		var feet=ground_point(p)
		var id=terrain.nearest(feet)
		return id>=0 and terrain.clear_body(feet,2.,.45) and terrain.graph.get_point_position(id).distance_to(feet)<.65
	for box in solids:
		if box.grow(.45).has_point(Vector3(p.x,0,p.y)):return false
	var at=cell(p)
	return nav.region.has_point(at) and not nav.is_point_solid(at)
func reachable(a,b):
	if terrain:return not terrain.path(ground_point(a),ground_point(b)).is_empty()
	return not nav.get_id_path(cell(a),cell(b)).is_empty()
func floor_box():
	return AABB(Vector3(bounds.position.x,-.4,bounds.position.y),Vector3(bounds.size.x,.4,bounds.size.y))

func build(g):
	var light=doc.get("sun",{})
	var angles=light.get("angles",[-40,120])
	var sun=g.ultra.sun
	sun.rotation_degrees=Vector3(angles[0],angles[1],0)
	sun.light_energy=light.get("energy",1.2)
	sun.light_color=Color(light.get("color","#ffffff"))
	var env=g.cam.environment
	env.ambient_light_energy=light.get("ambient",.65)
	env.fog_density=light.get("fog",0.)
	env.fog_enabled=env.fog_density>0
	env.fog_light_color=Color(g.HORIZON[theme])
	if get_meta("depot_east",false):
		env.fog_sky_affect=0.
		sun.shadow_enabled=g.opt("Quality")>=2
		sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL if g.opt("Quality")==2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance=43. if g.opt("Quality")==2 else 55.
		sun.directional_shadow_blend_splits=true
		var sky_mat=g.material_for(g.ultra.program("skies",g.ultra.SKY))
		sky_mat.set_shader_parameter("noise_field",g.grain_map)
		sky_mat.set_shader_parameter("sun_vector",sun.global_basis.z)
		sky_mat.set_shader_parameter("horizon",Vector3(.63,.72,.77))
		sky_mat.set_shader_parameter("night",false)
		env.sky.sky_material=sky_mat
		build_depot_backdrop(g)
		depot_climb_sign(g)
	g.cam.far=maxf(200.,bounds.size.length()*1.5)
	if terrain:terrain.build(g)
	var batches={}
	var forest_trunks={}
	if get_meta("west_container",false):
		for point in doc.meta.get("trees",[]):
			forest_trunks[Vector2(point[0],point[1])]=true
	for i in solids.size():
		var box=solids[i]
		var c=colors[i]
		if cargo_indices.has(i):continue
		var center=box.get_center()
		# Offline trees supply their own trunk meshes. These authored boxes
		# remain in solids and the navigation graph.
		if is_equal_approx(box.size.x,.47) and is_equal_approx(box.size.z,.47) and forest_trunks.has(Vector2(center.x,center.z)):continue
		append_box(batches,center,box.size,c)
		if (not terrain or box.position.y<.01) and box.size.y>1.5 and minf(box.size.x,box.size.z)>.45:
			for x in [-1,1]:
				for z in [-1,1]:
					var edge=box.get_center()+Vector3(x*(box.size.x*.5-.048),0,z*(box.size.z*.5-.048))
					append_box(batches,edge,Vector3(.106,box.size.y+.01,.106),c.darkened(.42))
			append_box(batches,box.get_center()+Vector3.UP*(box.size.y*.5-.038),Vector3(box.size.x+.025,.08,box.size.z+.025),c.darkened(.26))
		if box.size.y>.7:
			append_box(batches,box.get_center()+Vector3.UP*(box.size.y*.5-.15),Vector3(box.size.x+.008,.062,box.size.z+.008),c.lightened(.36))
			append_box(batches,box.get_center()-Vector3.UP*(box.size.y*.5-.08),Vector3(box.size.x+.008,.156,box.size.z+.008),c.darkened(.45))
	if terrain:terrain.markings(g,self,batches)
	if doc.get("backdrop",true) and not get_meta("depot_east",false):build_skyline(batches)
	var mid=bounds.get_center()
	if not terrain or not terrain.heightfield:
		for sign_x in [-1,1]:
			append_box(batches,Vector3(mid.x+sign_x*(bounds.size.x*.5+.1),.34,mid.y),Vector3(.2,.68,bounds.size.y),Color("263440"))
			append_box(batches,Vector3(mid.x,.34,mid.y+sign_x*(bounds.size.y*.5+.1)),Vector3(bounds.size.x,.68,.2),Color("263440"))
	for item in gates:
		var p=item.point
		var across=item.direction.orthogonal()
		for side in [-1,1]:
			var q=p+across*side*1.59
			var extra=1. if terrain and terrain.heightfield else 0.
			append_box(batches,Vector3(q.x,item.y+1.67-extra*.5,q.y),Vector3(.2,3.34+extra,.2),Color("263440"))
		append_box(batches,Vector3(p.x,item.y+3.41,p.y),Vector3(abs(across.x)*3.3+.12,.19,abs(across.y)*3.3+.12),g.accent)
		# Threshold plates identify the usable side of a spawn door.
		for i in 3:
			var pos=p+item.direction*(.4+.28*i)
			append_box(batches,Vector3(pos.x,item.y+.009,pos.y),Vector3(abs(across.x)*2.42+.075,.016,abs(across.y)*2.42+.075),g.accent)
	for key in batches:
		var list=batches[key]
		var mesh=MultiMesh.new()
		mesh.transform_format=MultiMesh.TRANSFORM_3D
		mesh.use_colors=true
		mesh.mesh=BoxMesh.new()
		mesh.instance_count=list.size()
		var mat=StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo=true
		mat.roughness=.81
		mesh.mesh.material=mat
		for j in list.size():
			mesh.set_instance_transform(j,list[j][0])
			mesh.set_instance_color(j,list[j][1])
		var node=MultiMeshInstance3D.new()
		node.multimesh=mesh
		g.arena.add_child(node)
func append_box(groups,p,size,c):
	var sector=Vector2i(floor(p.x/24.),floor(p.z/24.))
	if not groups.has(sector):groups[sector]=[]
	groups[sector].append([Transform3D(Basis.IDENTITY.scaled(size),p),c])

func build_depot_backdrop(g):
	var base=PlaneMesh.new()
	base.size=Vector2(108.,116.)
	var border=MeshInstance3D.new()
	border.mesh=base
	border.position=Vector3(0.,-.09,-3.)
	var material=StandardMaterial3D.new()
	material.albedo_color=Color("#77795e")
	material.roughness=.95
	border.material_override=material
	border.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.arena.add_child(border)
	for col in 4:
		var shed=g.art(g.arena,"hangar")
		var form=Transform3D(Basis(Vector3.UP,PI),Vector3(-20.+13.*col,-.09,-37.-float(col%2)*3.))
		shed.transform=terrain.geo.asset_frame(["hangar",form,Vector3(12.4,5.9+float(col%2)*1.4,7.5)],shed.mesh.get_aabb())
	for col in 7:
		var key="oak" if col%3==0 else "spruce1"
		var tree=g.art(g.arena,key)
		var form=Transform3D(Basis(Vector3.UP,col*1.22),Vector3(-26.+8.4*col,-.08,-31.6-float(col%3)*1.3))
		tree.transform=terrain.geo.asset_frame([key,form,Vector3(4.7,8.5+float(col%3)*1.7,4.7)],tree.mesh.get_aabb())
		tree.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func depot_climb_sign(g):
	var sign_board=Label3D.new()
	sign_board.text="BỤC TẬP LEO\n%s + %s → %s"%[g.key_label(g.key(14)),g.key_label(g.key(0)),g.key_label(g.key(4))]
	sign_board.font_size=44
	sign_board.pixel_size=.006
	sign_board.outline_size=6
	sign_board.modulate=Color("#ffe5a8")
	sign_board.position=Vector3(12.8,1.43,13.907)
	g.arena.add_child(sign_board)

func build_skyline(groups):
	# Decorative geometry remains outside the playable rectangle.
	var rng=RandomNumberGenerator.new()
	rng.seed=872+theme
	var middle=bounds.get_center()
	for normal in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		var side=normal.orthogonal()
		var length=absf(side.dot(bounds.size))
		var start=middle+normal*bounds.size*.5
		var n=clampi(ceili(length/7.)+3,4,48)
		for i in n:
			var pos=start+normal*rng.randf_range(10.,17.)+side*(i-n*.5)*(length+18.)/n
			var height=rng.randf_range(4.5,13.)
			var width=(length+18.)/n+.5
			var span=Vector3(absf(side.x)*width+absf(normal.x)*7.,height,absf(side.y)*width+absf(normal.y)*7.)
			var bottom=-1.
			if terrain and terrain.heightfield:
				var hf=terrain.heightfield
				bottom=hf.lowest-1.
				height+=hf.ground_y(pos.x,pos.y)-bottom
				span.y=height
			var center=Vector3(pos.x,bottom+height*.5,pos.y)
			var base=Color("394955").lerp(Color("829098"),rng.randf_range(.08,.74))
			append_box(groups,center,span,base)
			append_box(groups,center+Vector3.UP*(height*.5),Vector3(span.x+.3,.24,span.z+.3),base.darkened(.27))
			for y in [height*.5-.92,height*.5-1.68]:
				append_box(groups,center+Vector3.UP*y,Vector3(span.x+.02,.36,span.z+.02),base.darkened(.51))
			if i%3==0:
				append_box(groups,center+Vector3.UP*(height*.5+.6),Vector3(3.,1.2,2.6),base.darkened(.2))
				append_box(groups,center+Vector3.UP*(height*.5+2.8),Vector3(.12,4.2,.12),Color("344455"))

# Offline Duel uses one far boundary, selected once from the authored start.
func opposing_gates():
	var forward=Vector2(-sin(heading),-cos(heading))
	var start=Vector2(spawn.x,spawn.z)
	var middle=bounds.get_center()
	var bank=Vector2.ZERO
	var best=0.
	var result=[]
	for i in gates.size():
		var gate=gates[i]
		var inward=gate.direction
		var depth=absf(bounds.size.dot(inward))
		var alignment=-forward.dot(inward)
		if alignment<.7 or (start-middle).dot(inward)<-.001:continue
		if (gate.entry-start).dot(forward)<maxf(6.,minf(12.,depth*.3)):continue
		if alignment>best+.001:
			best=alignment
			bank=inward
			result.clear()
		if bank.is_equal_approx(inward):result.append(i)
	return result
