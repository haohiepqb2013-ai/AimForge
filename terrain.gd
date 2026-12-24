extends RefCounted
# Version 2. Positions denote feet. Several walkable heights can share an XZ cell.
const AXES={"+x":Vector2.RIGHT,"-x":Vector2.LEFT,"+z":Vector2.DOWN,"-z":Vector2.UP}
const COLORS={"pillar":"#455666","roof":"#334555","wall":"#85909a","crate":"#b67b46","platform":"#667785"}
const STEP=.095
const HEIGHT=1.86
var heightfield
var boxes=[]
var ramps=[]
var graph=AStar3D.new()
var nodes={}

class Slope:
	var area: Rect2
	var axis: Vector2
	var low: float
	var high: float
	var grade: float
	var normal: Vector3
	var box: AABB
	func _init(rect,dir,a,b):
		area=rect
		axis=dir
		low=a
		high=b
		grade=(b-a)/absf(axis.dot(area.size))
		normal=Vector3(-axis.x*grade,1,-axis.y*grade).normalized()
		box=AABB(Vector3(area.position.x,0,area.position.y),Vector3(area.size.x,b,area.size.y))
	func top(q):
		return (low+high)*.5+axis.dot(q-area.get_center())*grade
	# Intersect the segment with the box clipped by the inclined half-space.
	func hit(a,b):
		var p=box.intersects_segment(a,b)
		if p==null:return []
		var above=p.y-top(Vector2(p.x,p.z))
		if above>.00001:
			var down=top(Vector2(b.x,b.z))-b.y
			if down<0.:return []
			p=p.lerp(b,above/(above+down))
			if not box.grow(.0001).has_point(p):return []
			return [p,normal]
		if absf(above)<.00001:return [p,normal]
		var side=((p-box.get_center())/box.size).abs().max_axis_index()
		var n=Vector3.ZERO
		n[side]=1. if p[side]>box.get_center()[side] else -1.
		return [p,n]

func number(v):
	return (v is int or v is float) and is_finite(v) and absf(v)<=10000.

func parse(d,map):
	if d.has("terrain"):
		heightfield=preload("res://heightfield.gd").new()
		var error=heightfield.parse(d.terrain,map.bounds)
		if error!="":return error
		# Legacy obstacles sit on the soil. Decks and props keep absolute Y.
		for i in map.solids.size():
			var box=map.solids[i]
			box.position.y=soil(box.get_center())
			map.solids[i]=box
	var count=map.solids.size()
	for group in ["platforms","ramps","props"]:
		var rows=d.get(group,[])
		if not rows is Array or rows.size()>128:return group+" cần mảng tối đa 128 phần tử."
		count+=rows.size()
		for i in rows.size():
			var row=rows[i]
			var hint="%s[%d] • "%[group,i]
			if not row is Dictionary:return hint+"cần một đối tượng."
			var ramp=group=="ramps"
			var keys=["x","z","w","d","y_low","y_high"] if ramp else ["x","z","w","d","y","h"]
			for k in keys:
				if not number(row.get(k)):return hint+"thiếu hoặc sai "+k
			var extra=["dir"] if ramp else (["kind","color"] if group=="props" else ["color"])
			for k in row:
				if not k in keys and not k in extra:return hint+"trường không hỗ trợ "+k
			var rect=Rect2(row.x-row.w*.5,row.z-row.d*.5,row.w,row.d)
			if minf(row.w,row.d)<.1 or not map.bounds.grow(.001).encloses(rect):return hint+"sai kích thước hoặc ngoài sân."
			if ramp:
				if not row.get("dir") is String or not AXES.has(row.dir):return hint+"dir cần +x, -x, +z hoặc -z."
				if row.y_low<0 or row.y_high<=row.y_low or row.y_high>40:return hint+"cao độ dốc không hợp lệ."
				var slope=Slope.new(rect,AXES[row.dir],row.y_low,row.y_high)
				if slope.grade>.75 or absf(slope.axis.orthogonal().dot(rect.size))<1.2:return hint+"dốc quá đứng hoặc hẹp."
				ramps.append(slope)
			else:
				var kind="platform" if group=="platforms" else row.get("kind")
				if not kind is String or not COLORS.has(kind) or (group=="props" and kind=="platform"):return hint+"kind cần roof, pillar, wall hoặc crate."
				if row.h<.08 or row.y<row.h or row.y>40:return hint+"cần 0.08 ≤ h ≤ y ≤ 40."
				var tint=row.get("color",COLORS[kind])
				if not map.color(tint):return hint+"sai mã màu."
				var box=AABB(Vector3(rect.position.x,row.y-row.h,rect.position.y),Vector3(row.w,row.h,row.d))
				map.solids.append(box)
				map.colors.append(Color(tint))
	# Bound multilayer navigation separately from the legacy flat grid.
	if map.nav.region.get_area()*(count+1)>1800000 or map.nav.region.get_area()>50000:return "Map địa hình quá phức tạp."
	boxes=map.solids
	return ""

static func inside(b,p,pad=0.):
	return p.x>=b.position.x-pad and p.x<=b.end.x+pad and p.z>=b.position.z-pad and p.z<=b.end.z+pad

func slope_at(p):
	var q=Vector2(p.x,p.z)
	for r in ramps:
		if inside(r.box,p) and absf(r.top(q)-p.y)<.105:return r
	return null

func soil(p):
	return heightfield.ground_y(p.x,p.z) if heightfield else 0.

func ground_y(p,step=0.):
	var y=soil(p)
	for b in boxes:
		if b.end.y>y and b.end.y<=p.y+step+.0001 and inside(b,p):y=b.end.y
	for r in ramps:
		if not inside(r.box,p):continue
		var h=r.top(Vector2(p.x,p.z))
		if h<=p.y+step+.0001:y=maxf(y,h)
	return y

func ceiling(p,pad=.38):
	var limit=INF
	for b in boxes:
		if b.position.y>=p.y+.001 and inside(b,p,pad):limit=minf(limit,b.position.y)
	return limit

func clear_body(p,height=HEIGHT,pad=.38):
	if heightfield and p.y<soil(p)-.001:return false
	for b in boxes:
		if p.y+height<=b.position.y+.0001 or p.y>=b.end.y-.001 or not inside(b,p,pad):continue
		# A foot approaching the lip along the incline may lead its centre.
		var slope=slope_at(p)
		if slope and absf(b.end.y-slope.high)<.001 and not inside(b,p):continue
		return false
	for r in ramps:
		if not inside(r.box,p,pad):continue
		var q=Vector2(p.x,p.z).clamp(r.area.position,r.area.end)
		if p.y<r.top(q)-.001:return false
	return true

# Traverse in small axis-separated increments. A drop leaves feet at the previous
# world height for gravity. Bots follow connected surfaces only.
func move_feet(start,goal,height,grounded,allow_fall=true):
	var delta=goal-start
	delta.y=0
	var steps=maxi(1,ceili(delta.length()/.10))
	var p=start
	for i in steps:
		for axis in [0,2]:
			if absf(delta[axis])<.000001:continue
			var q=p
			q[axis]+=delta[axis]/steps
			var floor_y=ground_y(q,STEP if grounded else 0.)
			if grounded and absf(p.y-floor_y)<=STEP:q.y=floor_y
			elif heightfield and not grounded and floor_y>q.y and floor_y-q.y<=STEP:
				q.y=floor_y
			elif not allow_fall:continue
			if clear_body(q,height):
				p=q
				if floor_y<q.y-.001:grounded=false
	return p

# Shared nearest surface for hits, visibility and tracers.
func surface_hit(a,b):
	var hit=ramp_hit(a,b)
	if heightfield:
		var t=heightfield.ray(a,b)
		if t>=0.:
			var point=a.lerp(b,t)
			if hit.is_empty() or a.distance_squared_to(point)<a.distance_squared_to(hit[0]):
				return [point,heightfield.normal(point.x,point.z)]
	return hit

func ramp_hit(a,b):
	var nearest=[]
	for r in ramps:
		var h=r.hit(a,b)
		if not h.is_empty() and (nearest.is_empty() or a.distance_squared_to(h[0])<a.distance_squared_to(nearest[0])):nearest=h
	return nearest

func build_graph(region,spawn):
	# Each deck gets a separate vertex, even directly above another path.
	for z in range(region.position.y,region.end.y):
		for x in range(region.position.x,region.end.x):
			var cell=Vector2i(x,z)
			var p=Vector3(x*.5,0,z*.5)
			var heights=[soil(p)]
			for b in boxes:
				if inside(b,p) and b.end.y not in heights:heights.append(b.end.y)
			for r in ramps:
				if inside(r.box,p):
					var h=r.top(Vector2(p.x,p.z))
					if h not in heights:heights.append(h)
			for h in heights:
				p.y=h
				if not clear_body(p,HEIGHT,.43):continue
				var id=graph.get_point_count()
				if id>=70000:return false
				graph.add_point(id,p)
				if not nodes.has(cell):nodes[cell]=[]
				nodes[cell].append(id)
				for back in [Vector2i.LEFT,Vector2i.UP,Vector2i(-1,-1),Vector2i(1,-1)]:
					for other in nodes.get(cell+back,[]):
						var q=graph.get_point_position(other)
						if not linked(p,q,cell,back):continue
						graph.connect_points(id,other)
	# Ignore unreachable rooftops when picking the nearest firing position.
	var root_id=nearest(spawn)
	if root_id<0:return false
	var reached={}
	var pending=[root_id]
	reached[root_id]=true
	while not pending.is_empty():
		var current=pending.pop_back()
		for neighbor in graph.get_point_connections(current):
			if reached.has(neighbor):continue
			reached[neighbor]=true
			pending.append(neighbor)
	for cell in nodes.keys():
		for id in nodes[cell].duplicate():
			if not reached.has(id):
				graph.remove_point(id)
				nodes[cell].erase(id)
		if nodes[cell].is_empty():nodes.erase(cell)
	return true

func linked(p,q,cell,back):
	if absf(p.y-q.y)>.38:return false
	if back.x and back.y:
		# No cutting corners across missing floors or walls.
		for offset in [Vector2i(back.x,0),Vector2i(0,back.y)]:
			var ok=false
			for id in nodes.get(cell+offset,[]):
				if absf(graph.get_point_position(id).y-p.y)<.001:ok=true
			if not ok:return false
	if absf(p.y-q.y)>.001:
		if not slope_at(p) and not slope_at(q):
			# Keep the same grid and reject jumps between different layers.
			if not heightfield or absf(p.y-soil(p))>.001 or absf(q.y-soil(q))>.001:return false
			var mid=p.lerp(q,.5)
			mid.y=soil(mid)
			return absf(mid.y-p.y)<=.19 and absf(mid.y-q.y)<=.19 and clear_body(mid,HEIGHT,.43)
		var end=move_feet(p,q,HEIGHT,true,false)
		if end.distance_squared_to(q)>.0001:return false
		if move_feet(q,p,HEIGHT,true,false).distance_squared_to(p)>.0001:return false
	return true

func nearest(p):
	var cell=Vector2i(roundi(p.x*2),roundi(p.z*2))
	var best=-1
	var cost=INF
	for id in nodes.get(cell,[]):
		var d=graph.get_point_position(id).distance_squared_to(p)
		if d<cost:
			best=id
			cost=d
	if cost<.26:return best
	return graph.get_closest_point(p)

func path(start,target):
	var from=nearest(start)
	var to=nearest(target)
	if from<0 or to<0:return PackedVector3Array()
	return graph.get_point_path(from,to)

func build_ground(arena,material):
	for cj in range(0,heightfield.rows-1,16):
		for ci in range(0,heightfield.cols-1,16):
			var node=MeshInstance3D.new()
			node.name="Soil_%d_%d"%[ci,cj]
			node.mesh=heightfield.build_mesh(ci,cj,16)
			node.material_override=material
			arena.add_child(node)

func build(g):
	for r in ramps:
		# Triangular prism, with the same plane as the collision query.
		var mesh=SurfaceTool.new()
		mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
		var corners=[]
		for f in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
			var q=r.area.position+f*r.area.size
			corners.append(Vector3(q.x,r.top(q),q.y))
			corners.append(Vector3(q.x,0,q.y))
		for tri in [[0,2,4],[0,4,6],[0,1,2],[1,3,2],[2,3,4],[3,5,4],[4,5,6],[5,7,6],[6,7,0],[7,1,0]]:
			var a=corners[tri[0]]
			var b=corners[tri[1]]
			var c=corners[tri[2]]
			var n=(b-a).cross(c-a)
			if n.length_squared()<.000001:continue
			mesh.set_normal(-n.normalized())
			for v in [a,b,c]:mesh.add_vertex(v)
		var node=MeshInstance3D.new()
		node.mesh=mesh.commit()
		var mat=StandardMaterial3D.new()
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		mat.albedo_color=Color("526574")
		node.material_override=mat
		g.arena.add_child(node)
		var mid=r.box.get_center()
		mid.y=(r.low+r.high)*.5
		var across=r.axis.orthogonal()
		var run=absf(r.axis.dot(r.area.size))
		var span=absf(across.dot(r.area.size))
		var forward=Vector3(r.axis.x,r.grade,r.axis.y).normalized()
		var right=r.normal.cross(forward)
		var basis=Basis(right,r.normal,forward)
		var length=run*sqrt(1.+r.grade*r.grade)
		for side in [-1,1]:
			var strip=g.mesh(g.arena,mid+right*side*(span*.5-.12)+r.normal*.008,Vector3(.105,.014,length),Color("f2b54b"))
			strip.basis=basis.scaled_local(strip.scale)
			for ratio in [-.31,0.,.31]:
				var point=mid+right*side*.25+forward*length*ratio+r.normal*.012
				var arrow=g.mesh(g.arena,point,Vector3(.64,.012,.095),Color("e3e5dc"))
				arrow.basis=(basis*Basis(Vector3.UP,side*.58)).scaled_local(arrow.scale)

func lean(head,goal):
	var pos=head
	var steps=maxi(1,ceili(head.distance_to(goal)/.08))
	for i in range(1,steps+1):
		var point=head.lerp(goal,float(i)/steps)
		if not clear_body(point-Vector3.UP*.14,.3,.16):break
		pos=point
	return pos

# Visual trim only. The collision surfaces remain the authored solids.
func markings(g,map,batches):
	var ink=Color("202d39")
	var paint=Color("e4e3d3")
	var amber=Color("f4b342")
	for p in map.doc.get("props",[]):
		var center=Vector3(p.x,p.y-p.h*.5,p.z)
		if p.kind=="pillar" and p.h>1.6:
			for j in 4:
				map.append_box(batches,Vector3(p.x,p.y-p.h+.22+j*.28,p.z),Vector3(p.w+.026,.14,p.d+.026),ink if j%2==0 else amber)
		if p.kind=="crate":
			for s in [-1,1]:
				map.append_box(batches,center+Vector3.RIGHT*s*p.w*.34,Vector3(.048,p.h+.014,p.d+.014),ink)
				map.append_box(batches,center+Vector3.BACK*s*p.d*.34,Vector3(p.w+.014,p.h+.014,.048),ink)
			map.append_box(batches,center+Vector3(0,.13*p.h,p.d*.5+.012),Vector3(.28*p.w,.17*p.h,.015),paint)
		if p.kind=="wall" and p.w>2.:
			map.append_box(batches,Vector3(p.x,p.y-.09,p.z),Vector3(p.w+.008,.05,p.d+.022),paint)
		if p.kind=="roof" and p.w>5. and p.d>5.:
			var bays=maxi(1,mini(12,floori(p.d/3.4)))
			for i in bays+1:
				var z=p.z+p.d*(float(i)/bays-.5)
				if not heightfield:map.append_box(batches,Vector3(p.x,.008,z),Vector3(p.w-.3,.012,.095),paint)
				map.append_box(batches,Vector3(p.x,p.y-p.h+.1,z),Vector3(p.w+.04,.2,.18),ink)
				if i==bays:continue
				var line=z+p.d/(2.*bays)
				map.append_box(batches,Vector3(p.x,p.y-p.h-.012,line),Vector3(p.w*.47,.034,.13),Color("c8fcff"))
				if not heightfield:map.append_box(batches,Vector3(p.x-p.w*.32,.009,line),Vector3(.11,.012,p.d/bays*.75),paint)
			map.append_box(batches,Vector3(p.x,p.y-.09,p.z),Vector3(p.w+.04,.08,p.d+.04),amber)
	for deck in map.doc.get("platforms",[]):
		if deck.w<4 or deck.d<3:continue
		for side in [-1,1]:
			map.append_box(batches,Vector3(deck.x+side*(deck.w*.5-.14),deck.y+.008,deck.z),Vector3(.09,.012,deck.d),amber)
			map.append_box(batches,Vector3(deck.x,deck.y-.085,deck.z+side*deck.d*.5),Vector3(deck.w,.08,.026),ink)
			for j in mini(24,int(deck.w*.5)):
				var x=deck.x-deck.w*.5+1.+j*2.
				map.append_box(batches,Vector3(x,deck.y-.085,deck.z+side*(deck.d*.5+.018)),Vector3(.61,.08,.018),amber)

# Solo and server use the same support, ceiling and landing calculation.
func advance(base_pos,jump_y,vy,crouch,goal,dt):
	var landed=false
	var feet=base_pos+Vector3.UP*jump_y
	var grounded=jump_y<=0. and vy<=0.
	var height=HEIGHT-crouch
	feet=move_feet(feet,goal,height,grounded)
	var floor_y=ground_y(feet)
	var gap=ceiling(feet)-feet.y
	crouch=maxf(crouch,HEIGHT-gap)
	var falling=not grounded or feet.y>floor_y+.001
	if falling:
		vy-=19.*dt
		var next=feet.y+vy*dt
		var limit=feet.y+gap-HEIGHT+crouch
		if next>limit:
			vy=0.
			next=limit
		feet.y=maxf(floor_y,next)
		if feet.y<=floor_y+.0001:
			feet.y=floor_y
			vy=0.
			landed=true
	base_pos=Vector3(feet.x,floor_y,feet.z)
	jump_y=maxf(0.,feet.y-base_pos.y)

	return [base_pos,jump_y,vy,crouch,landed]
