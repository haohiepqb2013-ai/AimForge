extends RefCounted
const Recorder=preload("res://frame_recorder.gd")
# Version 2. Positions denote feet. Several walkable heights can share an XZ cell.
const AXES={"+x":Vector2.RIGHT,"-x":Vector2.LEFT,"+z":Vector2.DOWN,"-z":Vector2.UP}
const COLORS={"pillar":"#455666","roof":"#334555","wall":"#85909a","crate":"#b67b46","platform":"#667785"}
const STEP=.095
const HEIGHT=1.86
var heightfield
var boxes=[]
static var refine_contact=not OS.get_cmdline_user_args().has("--legacy-contact")
var ramps=[]
var ladders=[]
const Ladder=preload("res://ladder.gd")
var graph=AStar3D.new()
var nodes={}

const Slope=preload("res://incline.gd")
const Props=preload("res://props.gd")
const CLEARANCE=2.2
const CRAWL=1.3
const CROUCH=.62
const EYE_MIN=1.65-CROUCH
const RADIUS=.38
const Geo=preload("res://map_geometry.gd")
var geo:=Geo.new()
var features=0
var advanced=false

static func fits(bounds,t,w,d):
	for x in [-.5,.5]:
		for z in [-.5,.5]:
			var corner=t*Vector3(w*x,0,d*z)
			if not bounds.grow(.001).has_point(Vector2(corner.x,corner.z)):return false
	return true

func number(v):
	return (v is int or v is float) and is_finite(v) and absf(v)<=10000.

func parse(d,map):
	if d.has("terrain"):
		heightfield=preload("res://heightfield.gd").new()
		var error=heightfield.parse(d.terrain,map.bounds)
		if error!="":return error
		heightfield.grade_gates(d.gates)
		# Place legacy boxes before building their graph and ray geometry.
		for i in map.solids.size():
			var box=map.solids[i]
			box.position.y=soil(box.get_center())
			var y=heightfield.footing(Transform3D(Basis.IDENTITY,box.get_center()),box.size)
			box.size.y+=box.position.y-y
			box.position.y=y
			map.solids[i]=box
	for i in map.cargo_indices:
		var b=map.solids[i]
		var size=map.cargo_indices[i]
		var c=map.colors[i]
		var center=b.get_center()
		var depth=b.size.y-size.y
		center.y+=depth*.5
		preload("res://cargo.gd").new().draw(geo.cargo_batches,Transform3D(Basis.IDENTITY,center),size,c,c.r>c.b+.07)
		if depth>.001:
			geo.box(Transform3D.IDENTITY,Vector3(center.x,b.position.y+depth*.5,center.z),Vector3(size.x,depth,size.z),c.darkened(.45),"concrete",geo.DRAW)
	boxes=map.solids
	var count=boxes.size()
	for group in ["obstacles","platforms","ramps","stairs","props"]:
		var rows=map.shaped if group=="obstacles" else d.get(group,[])
		if not rows is Array or rows.size()>128:return group+" cần mảng tối đa 128 phần tử."
		count+=rows.size()
		for i in rows.size():
			var hint="%s[%d] • "%[group,i]
			var row=rows[i]
			if not row is Dictionary:return hint+"cần một đối tượng."
			if heightfield and group in ["props","obstacles"]:
				if not row.has("y"):
					geo.foundation=heightfield
				elif number(row.y) and number(row.get("x")) and number(row.get("z")):
					var size_y=row.get("h")
					if size_y==null and row.get("kind") is String and Props.TYPES.has(row.kind):size_y=Props.TYPES[row.kind][1]
					if number(size_y) and absf(row.y-size_y-heightfield.ground_y(row.x,row.z))<.001:geo.foundation=heightfield
			var message=add_feature(map,group,row)
			geo.foundation=null
			if message!="":return hint+message
			if geo.error!="":return hint+geo.error
			if geo.count+geo.assets.size()>geo.MAX_PARTS:return hint+"quá nhiều chi tiết."
	advanced=geo.count>0 or not geo.assets.is_empty()
	features=count-boxes.size()
	if map.nav.region.get_area()*(count+1)>1800000 or map.nav.region.get_area()>50000:return "Map địa hình quá phức tạp."
	index_columns()
	return ""

# Conservative XZ broad phase for immutable flat layouts. Each marked cell
# retains the existing narrow phase for stairs, ceilings and oriented solids.
var occupied_columns={}
var foot_parts={}
var indexed_flat=false
var indexed_box_count=-1
var hill_boxes:Dictionary={}
var hill_count=-1
var hill_parts=false
func local_boxes(p:Vector3,pad:float=0.) -> Array:
	if hill_count!=boxes.size() or pad>1.:return boxes
	return hill_boxes.get(Vector2i(floori(p.x/4.),floori(p.z/4.)),Geo.EMPTY_BIN)
func mark_columns(box:AABB):
	var lo=box.position-Vector3.ONE
	var hi=box.end+Vector3.ONE
	for x in range(floori(lo.x),floori(hi.x)+1):
		for z in range(floori(lo.z),floori(hi.z)+1):
			occupied_columns[Vector2i(x,z)]=true

func index_columns():
	hill_boxes.clear()
	hill_count=-1
	if heightfield:
		var entries:=0
		for box:AABB in boxes:
			var x0:=floori((box.position.x-1.01)/4.)
			var x1:=floori((box.end.x+1.01)/4.)
			var z0:=floori((box.position.z-1.01)/4.)
			var z1:=floori((box.end.z+1.01)/4.)
			entries+=(x1-x0+1)*(z1-z0+1)
			if entries>16384:
				hill_boxes.clear()
				break
			for x in range(x0,x1+1):
				for z in range(z0,z1+1):
					var cell:=Vector2i(x,z)
					if not hill_boxes.has(cell):hill_boxes[cell]=[]
					hill_boxes[cell].append(box)
		if entries<=16384:hill_count=boxes.size()
	indexed_flat=false
	hill_parts=false
	occupied_columns.clear()
	foot_parts.clear()
	if (not heightfield and geo.count>1024) or not advanced:return
	if heightfield and geo.bins.size()>512:return
	for b:AABB in boxes:mark_columns(b)
	for r:Slope in ramps:mark_columns(r.frame*r.box)
	var seen={}
	for parts in geo.bins.values():
		for piece:Geo.Piece in parts:
			if not seen.has(piece):mark_columns(piece.bounds)
			seen[piece]=true
	# Preserve original bin order. A rotated local pad of .5 extends at
	# most sqrt(2)*.5 on either world axis. Keep a full metre of margin.
	for key:Vector2i in occupied_columns:
		var centre:=Vector3(key.x+.5,0.,key.y+.5)
		for piece:Geo.Piece in geo.nearby(centre):
			var b:=piece.bounds
			if b.position.x>key.x+2. or b.end.x<key.x-1.:continue
			if b.position.z>key.y+2. or b.end.z<key.y-1.:continue
			if not foot_parts.has(key):foot_parts[key]=[]
			foot_parts[key].append(piece)
	indexed_box_count=boxes.size()
	hill_parts=heightfield!=null
	indexed_flat=not hill_parts

func foot_candidates(p:Vector3,pad:float=0.) -> Array:
	if not (indexed_flat or hill_parts) or pad>.5:return geo.nearby(p)
	return foot_parts.get(Vector2i(floori(p.x),floori(p.z)),Geo.EMPTY_BIN)

func empty_column(p:Vector3) -> bool:
	return indexed_flat and boxes.size()==indexed_box_count and not occupied_columns.has(Vector2i(floori(p.x),floori(p.z)))

# Only static hills without ramps. The one metre dilation covers the foot disk.
func bare_soil(p:Vector3) -> bool:
	return hill_parts and ramps.is_empty() and hill_count==boxes.size() and not occupied_columns.has(Vector2i(floori(p.x),floori(p.z)))

# The entire XZ rectangle of the stride must be clear. Keep the ordinary
# axis order and height samples, including the step limit on steep slopes.
func open_stride(a:Vector3,b:Vector3)->bool:
	if not hill_parts or not ramps.is_empty() or hill_count!=boxes.size():return false
	var lo:=Vector2i(floori(minf(a.x,b.x)),floori(minf(a.z,b.z)))
	var hi:=Vector2i(floori(maxf(a.x,b.x)),floori(maxf(a.z,b.z)))
	if hi.x-lo.x>1 or hi.y-lo.y>1:return false
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			if occupied_columns.has(Vector2i(x,z)):return false
	return true

func add_feature(map,group,row):
	indexed_flat=false
	if not number(row.get("yaw",0.)):return "yaw cần số độ."
	var rail=row.get("railing","none")
	if not rail is String or rail not in ["none","bars","solid"]:return "railing cần none, bars hoặc solid."
	var tag=row.get("surface","concrete")
	if not tag is String or not map.MATERIALS.has(tag):return "surface không hợp lệ."
	var stair=group=="stairs"
	var ramp=group=="ramps"
	var pos=row.get("at") if stair else [row.get("x"),row.get("z")]
	if not map.vector(pos,2):return "Thiếu vị trí XZ."
	var center=Vector3(pos[0],0,pos[1])
	var t=Transform3D(Basis(Vector3.UP,deg_to_rad(row.get("yaw",0.))),center)
	var kind=row.get("kind") if group=="props" else ("platform" if group=="platforms" else "wall")
	if group=="props" and (not kind is String or kind=="platform"):return "kind không hợp lệ."
	if group=="props" and kind=="ladder":
		return Ladder.add_to(self,map,t,row)
	if group=="props" and not COLORS.has(kind):return Props.new().put(row,self,map)
	if not number(row.get("w")) or not number(row.get("d")) or minf(row.w,row.d)<.1 or not fits(map.bounds,t,row.w,row.d):
		return "Sai kích thước hoặc vượt biên sau xoay."
	var keys=["w","d","yaw","surface","railing"]
	if stair:keys.append_array(["at","steps","landing","open_under","y_low","y_high","color"])
	else:
		keys.append_array(["x","z"])
		if ramp:keys.append_array(["dir","y_low","y_high"])
		else:
			keys.append_array(["h","y","color"])
			if group=="props":keys.append("kind")
			if kind=="wall":keys.append("openings")
	for key in row:
		if key not in keys:return "Trường chưa hỗ trợ • "+str(key).left(24)
	if row.has("color") and not map.color(row.color):return "Màu cần #RRGGBB."
	if stair or ramp:
		if not number(row.get("y_low")) or not number(row.get("y_high")) or row.y_low<0 or row.y_high<=row.y_low or row.y_high>40:return "Sai cao độ."
		var axis=Vector2.UP
		var steps=0
		var rest=0.
		var open=false
		if stair:
			var n=row.get("steps")
			if not number(n) or n!=floor(n) or n<2 or n>96:return "steps cần số nguyên 2–96."
			steps=int(n)
			rest=row.get("landing",0.)
			if rest is bool:rest=1.2 if rest else 0.
			open=row.get("open_under",false)
			if not open is bool or not number(rest) or rest<0 or rest>=row.d:return "landing hoặc open_under không hợp lệ."
			var tread=(row.d-rest)/steps
			if tread<.18 or (row.y_high-row.y_low)/steps>.32:return "Mặt bậc quá ngắn hoặc bậc quá cao."
			if not fits(map.bounds,t.translated_local(Vector3.BACK*tread*.5),row.w,row.d+tread):return "Thiếu chỗ trước bậc đầu."
		else:
			if not row.get("dir") is String or not AXES.has(row.dir):return "dir cần +x, -x, +z hoặc -z."
			axis=AXES[row.dir]
		var slope=Slope.new(t,row.w,row.d,axis,row.y_low,row.y_high,steps,rest,open)
		if slope.grade>.75001 or slope.width<1.2:return "Dốc quá đứng hoặc hẹp."
		slope.material=tag
		slope.assemble(geo,rail,Color(row.get("color","#667989")))
		ramps.append(slope)
		return ""
	if not number(row.get("h")) or row.h<.08:return "Cần h ≥ 0,08 m."
	var top=row.get("y",soil(center)+row.h)
	if not number(top) or top>40 or (top<row.h and (not heightfield or row.has("y"))):return "Cao độ mặt trên không hợp lệ."
	if group=="platforms" and not row.has("y"):return "Thiếu y."
	var ink=Color(row.get("color",COLORS[kind]))
	if rail!="none" and kind!="platform":return "Lan can cần sàn, dốc hoặc cầu thang."
	var cargo=group=="obstacles" and row.h>=.45 and row.h<=1.55 and minf(row.w,row.d)>=.4
	if (kind=="crate" or cargo) and row.get("openings",[])==[]:
		t.origin.y=top-row.h
		geo.cargo(t,Vector3(0,row.h*.5,0),Vector3(row.w,row.h,row.d),ink,tag,tag=="wood" or ink.r>ink.b+.07)
		return ""
	if group!="obstacles" and not row.has("yaw") and not row.has("openings") and not row.has("surface") and rail=="none" and row.has("y"):
		var base=top-row.h
		if geo.foundation:
			var frame=Transform3D(Basis.IDENTITY,Vector3(row.x,base+row.h*.5,row.z))
			base=heightfield.footing(frame,Vector3(row.w,row.h,row.d))
		boxes.append(AABB(Vector3(row.x-row.w*.5,base,row.z-row.d*.5),Vector3(row.w,top-base,row.d)))
		map.colors.append(ink)
		return ""
	t.origin.y=top-row.h
	var error=geo.wall(t,row.w,row.h,row.d,row.get("openings",[]),ink,tag)
	if error!="":return error
	if rail!="none":
		for side in [-1,1]:
			var edge=Transform3D(t.basis*Basis(Vector3.UP,PI*.5),t*Vector3(side*(row.w*.5-.04),row.h,0))
			geo.rail(edge,row.d,1.05,rail)
	return ""

static func inside(b:AABB,p:Vector3,pad:float=0.) -> bool:
	if pad>0.:
		var dx=p.x-clampf(p.x,b.position.x,b.end.x)
		var dz=p.z-clampf(p.z,b.position.z,b.end.z)
		return dx*dx+dz*dz<=pad*pad
	return p.x>=b.position.x-pad and p.x<=b.end.x+pad and p.z>=b.position.z-pad and p.z<=b.end.z+pad

func slope_at(p:Vector3):
	var q=Vector2(p.x,p.z)
	for r:Slope in ramps:
		if r.contains(p) and absf(r.top(q)-p.y)<.105:return r
	return null

func ladder_at(feet: Vector3,look: Vector3):
	for ladder in ladders:
		var side=ladder.approach(feet,look)
		if side:return [ladder,side]
	return []

func try_climb(bounds: Rect2,feet: Vector3,look: Vector3,run_speed=0.):
	var access=ladder_at(feet,look)
	if not access.is_empty():
		var arc=access[0].start(self,bounds,feet,access[1])
		if arc:return arc
	return Ladder.Vault.try_vault(self,bounds,feet,look,run_speed)

func soil(p:Vector3) -> float:
	return heightfield.ground_y(p.x,p.z) if heightfield else 0.

func ground_y(p:Vector3,step:float=0.) -> float:
	if empty_column(p):return 0.
	if bare_soil(p):return soil(p)
	var y:=soil(p)
	for b:AABB in local_boxes(p):
		if b.end.y>y and b.end.y<=p.y+step+.0001 and inside(b,p):y=b.end.y
	if advanced:
		for part:Geo.Piece in foot_candidates(p):
			var top=part.bounds.end.y
			if part.support and top>y and top<=p.y+step+.0001 and part.contains(p):y=top
	for r:Slope in ramps:
		if not r.contains(p):continue
		var h=r.top(Vector2(p.x,p.z))
		if h<=p.y+step+.0001:y=maxf(y,h)
	return y

func ceiling(p:Vector3,pad:float=.38) -> float:
	if pad<=.5 and empty_column(p):return INF
	var limit=INF
	for b:AABB in local_boxes(p,pad):
		if b.position.y>=p.y+.001 and inside(b,p,pad):limit=minf(limit,b.position.y)
	if advanced:
		for part:Geo.Piece in foot_candidates(p,pad):
			if part.bounds.position.y>p.y+.001 and part.contains(p,pad):
				limit=minf(limit,part.bounds.position.y)
		for r:Slope in ramps:
			if not r.under or not r.contains(p,pad):continue
			var underside=r.bottom(p,pad)
			if underside>p.y+.001:limit=minf(limit,underside)
	return limit

func headroom(p:Vector3,pad:float=.38) -> float:
	return ceiling(p,pad)-p.y

func forced_low(p:Vector3):
	if empty_column(p):return false
	if bare_soil(p):return false
	# A jump changes current eye clearance, not the required ground stance.
	var floor_point=Vector3(p.x,ground_y(p),p.z)
	var gap=headroom(floor_point)
	return gap<CLEARANCE-.0001

# Support the footprint on the lip during descent. A centre-only query can
# drop feet through the side of the same box that clear_body just tested.
func landing_y(p:Vector3,_previous) -> float:
	if empty_column(p):return 0.
	if bare_soil(p):return soil(p)
	var y:=ground_y(p)
	# Release only when the entire foot disk clears the lip.
	if slope_at(p):return y
	for b:AABB in local_boxes(p,RADIUS):
		if b.end.y>y and b.end.y<=p.y+.0001 and inside(b,p,RADIUS):y=b.end.y
	if advanced:
		for part:Geo.Piece in foot_candidates(p,RADIUS):
			var top=part.bounds.end.y
			if part.support and top>y and top<=p.y+.0001 and part.contains(p,RADIUS):y=top
	for r:Slope in ramps:
		if r.contains(p,RADIUS) and not r.contains(p):
			var h=r.top(Vector2(p.x,p.z))
			if h>y and h<=p.y+.0001:y=h
	return y

func walk_clear(p:Vector3,height:float,pad:float) -> bool:
	if pad<=.5 and empty_column(p):return true
	var gap=headroom(p,pad)
	if gap<CRAWL-.0001:return false
	return clear_body(p,minf(height,HEIGHT-.62) if gap<CLEARANCE-.0001 else height,pad)

func surface_at(point):
	var band=ground_y(point)
	var p=Vector3(point.x,band,point.z)
	var slope=slope_at(p)
	if slope:return slope.material
	for part:Geo.Piece in geo.nearby(p):
		if part.support and absf(part.bounds.end.y-band)<.02 and part.contains(p):return part.material
	return ""

func clear_body(p:Vector3,height:float=HEIGHT,pad:float=.38) -> bool:
	if pad<=.5 and empty_column(p):return true
	if heightfield and p.y<soil(p)-.001:return false
	if pad<=.5 and bare_soil(p):return true
	for b:AABB in local_boxes(p,pad):
		if p.y+height<=b.position.y+.0001 or p.y>=b.end.y-.001 or not inside(b,p,pad):continue
		# A foot approaching the lip along the incline may lead its centre.
		var slope=slope_at(p)
		if slope and absf(b.end.y-slope.high)<.001 and not inside(b,p):continue
		return false
	if advanced:
		for part:Geo.Piece in foot_candidates(p,pad):
			var b:=part.bounds
			if p.y+height<=b.position.y+.0001 or p.y>=b.end.y-.001 or not part.contains(p,pad):continue
			var slope=slope_at(p)
			if slope and absf(b.end.y-slope.high)<.001 and not part.contains(p):continue
			return false
	for r:Slope in ramps:
		if not r.contains(p,pad):continue
		if r.under and p.y+height<=r.bottom(p,pad)+.0001:continue
		if p.y<r.top(Vector2(p.x,p.z))-.001:return false
	return true

# Resolve in box-local space. Reject deep corrections, narrow gaps or an
# invalid final position instead of snapping through an adjacent wall.
static func push_out(p,b,pad):
	if p.y>=b.end.y-.001:return p
	var q=Vector3(clampf(p.x,b.position.x,b.end.x),p.y,clampf(p.z,b.position.z,b.end.z))
	var d=p-q
	if d.length_squared()>=pad*pad or d.is_zero_approx():return p
	return q+d.normalized()*pad

func separate(p,height=HEIGHT,pad=RADIUS+.003):
	var q=p
	for i in 4:
		if clear_body(q,height,pad-.001):return q
		for b:AABB in boxes:
			if q.y+height>b.position.y+.001:q=push_out(q,b,pad)
		for part:Geo.Piece in geo.nearby(q):
			if q.y+height<=part.bounds.position.y+.001 or not part.contains(q,pad):continue
			q=part.frame*push_out(part.inverse*q,part.local,pad)
		if q.distance_to(p)>.12:return null
	return q if clear_body(q,height,pad-.001) else null

# Traverse in small axis-separated increments. A drop leaves feet at the previous
# world height for gravity. Bots follow connected surfaces only.
func move_feet(start:Vector3,goal:Vector3,height:float,grounded:bool,allow_fall:bool=true) -> Vector3:
	var delta:=goal-start
	delta.y=0
	var steps:=maxi(1,ceili(delta.length()/.10))
	var p:=start
	if grounded and steps>1 and open_stride(start,goal):
		var clean:=true
		for i in steps:
			for axis:int in range(0,3,2):
				if absf(delta[axis])<.000001:continue
				p[axis]+=delta[axis]/steps
				var y:float=heightfield.ground_y(p.x,p.z)
				if absf(y-p.y)>STEP:
					clean=false
					break
				p.y=y
			if not clean:break
		if clean:return p
		p=start
	var stopped=-1
	for i in steps:
		for axis:int in range(0,3,2):
			if axis==stopped:continue
			if absf(delta[axis])<.000001:continue
			var q:=p
			q[axis]+=delta[axis]/steps
			# Empty indexed columns have zero support and full clearance.
			# Keep the normal path at lips, on ramps, in air and on hills.
			if grounded and p.y==0.0 and empty_column(q):
				p=q
				stopped=-1
				continue
			if grounded and bare_soil(q):
				var ground:=soil(q)
				if absf(ground-p.y)<=STEP:
					q.y=ground
					p=q
					stopped=-1
					continue
			var floor_y:float=ground_y(q,STEP if grounded else 0.)
			if grounded and floor_y<p.y-STEP:
				floor_y=landing_y(q,p)
			if grounded and absf(p.y-floor_y)<=STEP:q.y=floor_y
			elif heightfield and not grounded and floor_y>q.y and floor_y-q.y<=STEP:
				q.y=floor_y
			elif not allow_fall:continue
			var clear=walk_clear(q,height,.38) if grounded else clear_body(q,height)
			if not clear and advanced:
				var slide=separate(q,height)
				if slide!=null and slide.distance_to(p)<=absf(delta[axis]/steps)+.005 and absf(ground_y(slide,STEP)-floor_y)<.001:
					q=slide
					clear=true
			if clear:
				stopped=-1
				p=q
				if floor_y<q.y-.001:grounded=false
			elif refine_contact and grounded and absf(q.y-p.y)<.0001 and not heightfield:
				# Refine only a level contact. Never lift the feet over a lip.
				var lo:Vector3=p
				var hi:Vector3=q
				# An actor holding forward against the same face is already
				# within the contact tolerance. Avoid eight repeated queries.
				var probe:Vector3=p.move_toward(q,.0004)
				if not walk_clear(probe,height,.38):
					stopped=axis
					continue
				for j in 8:
					var mid=lo.lerp(hi,.5)
					if absf(ground_y(mid,STEP)-p.y)<.0001 and walk_clear(mid,height,.38):lo=mid
					else:hi=mid
				p=lo
				stopped=axis
	return p

# Shared nearest surface for hits, visibility and tracers.
func blocks_segment(a:Vector3,b:Vector3,ordered:bool) -> bool:
	if not geo.targets.is_empty() and geo.blocks_segment(a,b):return true
	for r:Slope in ramps:
		if not r.hit(a,b).is_empty():return true
	return heightfield!=null and heightfield.ray(a,b,ordered)>=0.

func surface_hit(a,b,ordered: bool=false):
	var hit=ramp_hit(a,b)
	if not geo.targets.is_empty():
		var part=geo.hit(a,b if hit.is_empty() else hit[0])
		if not part.is_empty():hit=part
	if heightfield:
		var t=heightfield.ray(a,b,ordered)
		if t>=0.:
			var point=a.lerp(b,t)
			if hit.is_empty() or a.distance_squared_to(point)<a.distance_squared_to(hit[0]):
				return [point,heightfield.normal(point.x,point.z)]
	return hit

func ramp_hit(a,b):
	var nearest=[]
	for r:Slope in ramps:
		var h=r.hit(a,b)
		if not h.is_empty() and (nearest.is_empty() or a.distance_squared_to(h[0])<a.distance_squared_to(nearest[0])):nearest=h
	return nearest

var baked_graph_loaded=false

func load_baked_graph(path,source,region):
	if path=="" or not FileAccess.file_exists(path):return false
	var file=FileAccess.open_compressed(path,FileAccess.READ,FileAccess.COMPRESSION_ZSTD)
	if not file or file.get_length()>4*1024*1024:return false
	var record=file.get_var(false)
	if not record is Array or record.size()!=5 or record[0]!="AFNAV1" or record[1]!=source.sha256_text():return false
	var ids=record[2]
	var points=record[3]
	var edges=record[4]
	if not ids is PackedInt64Array or not points is PackedVector3Array or not edges is PackedInt32Array:return false
	if ids.is_empty() or ids.size()>70000 or points.size()!=ids.size() or edges.size()%2!=0:return false
	var hydrated=AStar3D.new()
	hydrated.reserve_space(ids.size())
	var cells={}
	for i in ids.size():
		var point=points[i]
		var id=ids[i]
		if id<0 or not point.is_finite() or hydrated.has_point(id):return false
		var cell=Vector2i(roundi(point.x*2.),roundi(point.z*2.))
		if not region.has_point(cell):return false
		hydrated.add_point(id,point)
		if not cells.has(cell):cells[cell]=[]
		cells[cell].append(id)
	for i in range(0,edges.size(),2):
		var a=edges[i]
		var b=edges[i+1]
		if a==b or not hydrated.has_point(a) or not hydrated.has_point(b):return false
		hydrated.connect_points(a,b)
	graph=hydrated
	nodes=cells
	baked_graph_loaded=true
	return true

func build_graph(region,spawn):
	# Restrict box checks during graph construction to the current row plus link clearance.
	var all_boxes=boxes
	for z in range(region.position.y,region.end.y):
		boxes=all_boxes.filter(func(b):return b.position.z<=z*.5+2. and b.end.z>=z*.5-2.)
		for x in range(region.position.x,region.end.x):
			var cell=Vector2i(x,z)
			var p=Vector3(x*.5,0,z*.5)
			var heights=[soil(p)]
			for b:AABB in boxes:
				if inside(b,p) and b.end.y not in heights:heights.append(b.end.y)
			if advanced:
				for part:Geo.Piece in geo.nearby(p):
					if part.support and part.contains(p) and part.bounds.end.y not in heights:heights.append(part.bounds.end.y)
			for r:Slope in ramps:
				if r.contains(p):
					var h=r.top(Vector2(p.x,p.z))
					if h not in heights:heights.append(h)
			for h in heights:
				p.y=h
				if not walk_clear(p,HEIGHT,.43):continue
				var id=graph.get_point_count()
				if id>=70000:
					boxes=all_boxes
					return false
				graph.add_point(id,p)
				if not nodes.has(cell):nodes[cell]=[]
				nodes[cell].append(id)
				for back in [Vector2i.LEFT,Vector2i.UP,Vector2i(-1,-1),Vector2i(1,-1)]:
					for other in nodes.get(cell+back,[]):
						var q=graph.get_point_position(other)
						if not linked(p,q,cell,back):continue
						graph.connect_points(id,other)
	boxes=all_boxes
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
	var sample_started=Recorder.clock()
	var result=recorded_path(start, target)
	Recorder.finish_part(10,sample_started)
	return result

func recorded_path(start,target):
	var from=nearest(start)
	var to=nearest(target)
	if from<0 or to<0:return PackedVector3Array()
	return graph.get_point_path(from,to)

func build_ground(arena,material):
	var apron=MeshInstance3D.new()
	apron.name="OuterGround"
	apron.mesh=heightfield.apron_mesh()
	apron.material_override=material
	arena.add_child(apron)
	for cj in range(0,heightfield.rows-1,16):
		for ci in range(0,heightfield.cols-1,16):
			var node=MeshInstance3D.new()
			node.name="Soil_%d_%d"%[ci,cj]
			node.mesh=heightfield.build_mesh(ci,cj,16)
			node.material_override=material
			arena.add_child(node)

func build(g):
	geo.build(g,g.custom!=null and g.custom.get_meta("depot_east",false))
	for r:Slope in ramps:
		if r.steps:continue
		var pivot=Node3D.new()
		pivot.transform=r.frame
		g.arena.add_child(pivot)
		# Triangular prism, with the same plane as the collision query.
		var mesh=SurfaceTool.new()
		mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
		var corners=[]
		for f in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
			var q=r.area.position+f*r.area.size
			corners.append(Vector3(q.x,r.local_top(q),q.y))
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
		pivot.add_child(node)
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
			var strip=g.mesh(pivot,mid+right*side*(span*.5-.12)+r.normal*.008,Vector3(.105,.014,length),Color("f2b54b"))
			strip.basis=basis * Basis.from_scale(strip.scale)
			for ratio in [-.31,0.,.31]:
				var point=mid+right*side*.25+forward*length*ratio+r.normal*.012
				var arrow=g.mesh(pivot,point,Vector3(.64,.012,.095),Color("e3e5dc"))
				arrow.basis=(basis*Basis(Vector3.UP,side*.58)) * Basis.from_scale(arrow.scale)

func eye_position(base,jump,crouch,offset):
	var head=base+Vector3.UP*(1.65-crouch+jump)
	var eye=lean(head,head+offset)
	var lower=1.65-crouch+minf(0.,offset.y)
	eye.y=maxf(eye.y,base.y+maxf(.20,minf(EYE_MIN,lower)))
	return eye

func lean(head:Vector3,goal:Vector3):
	if head==goal:return head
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
		if not p.has("y") or not COLORS.has(p.kind) or p.has("yaw") or p.has("openings") or p.has("surface"):continue
		var center=Vector3(p.x,p.y-p.h*.5,p.z)
		if p.kind=="pillar" and p.h>1.6:
			for j in 4:
				map.append_box(batches,Vector3(p.x,p.y-p.h+.22+j*.28,p.z),Vector3(p.w+.026,.14,p.d+.026),ink if j%2==0 else amber)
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
		if deck.has("yaw") or deck.w<4 or deck.d<3:continue
		for side in [-1,1]:
			map.append_box(batches,Vector3(deck.x+side*(deck.w*.5-.14),deck.y+.008,deck.z),Vector3(.09,.012,deck.d),amber)
			map.append_box(batches,Vector3(deck.x,deck.y-.085,deck.z+side*deck.d*.5),Vector3(deck.w,.08,.026),ink)
			for j in mini(24,int(deck.w*.5)):
				var x=deck.x-deck.w*.5+1.+j*2.
				map.append_box(batches,Vector3(x,deck.y-.085,deck.z+side*(deck.d*.5+.018)),Vector3(.61,.08,.018),amber)

# Solo and server use the same support, ceiling and landing calculation.
func advance(base_pos,jump_y,vy,crouch,goal,dt,fall=null):
	var landed=false
	var feet=base_pos+Vector3.UP*maxf(0.,jump_y)
	var grounded=jump_y<=0. and vy<=0.
	# Sliding and injury may lower the body further. A ceiling never can.
	crouch=clampf(crouch,0.,preload("res://prone.gd").DEPTH)
	if forced_low(feet):crouch=maxf(crouch,CROUCH)
	feet=move_feet(feet,goal,HEIGHT-crouch,grounded)
	var floor_y=landing_y(feet,base_pos) if vy<=0. else ground_y(feet)
	feet.y=maxf(feet.y,floor_y)
	if forced_low(feet):crouch=maxf(crouch,CROUCH)
	if not grounded or feet.y>floor_y+.001:
		if not fall:fall=preload("res://fall.gd").new()
		var limit=maxf(feet.y,ceiling(feet)-(HEIGHT-crouch))
		var state=fall.step(feet.y,vy,floor_y,limit,dt)
		feet.y=state[0]
		vy=state[1]
		landed=state[2]
	elif fall:
		fall.fall_peak_y=-INF
	base_pos=Vector3(feet.x,floor_y,feet.z)
	jump_y=maxf(0.,feet.y-base_pos.y)
	return [base_pos,jump_y,vy,crouch,landed]
