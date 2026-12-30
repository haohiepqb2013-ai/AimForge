extends RefCounted
const Recorder=preload("res://frame_recorder.gd")
# Địa hình lưới độ cao cho Map v2. Dùng chung cho mesh, di chuyển và đường đạn.
# "terrain": {"cell":2, "base":0, "ops":[
#   {"op":"plateau","rect":[x,z,rộng,sâu],"y":3.5,"blend":4},
#   {"op":"slope","rect":[x,z,rộng,sâu],"y0":0,"y1":5,"toward":"n","blend":2},
#   {"op":"ditch","path":[[x,z],[x,z]],"width":3,"depth":1.5,"blend":2},
#   {"op":"hill","at":[x,z],"r":8,"h":2}]}

const MAX_POINTS = 40000
const MAX_OPS = 128

var cell := 2.0
var cols := 0
var rows := 0
var bounds_rect := Rect2()
var peak := -INF
var origin := Vector2.ZERO
var h := PackedFloat32Array()
var peaks:=PackedFloat32Array()
var pitch:=0

# Each tile includes the far edge vertices of all its triangles.
func rebuild_peaks():
	pitch=(cols+3)>>2
	peaks.resize(pitch*((rows+3)>>2))
	peaks.fill(-INF)
	for j in rows-1:
		for i in cols-1:
			var id:=(j>>2)*pitch+(i>>2)
			var k:=j*cols+i
			peaks[id]=maxf(peaks[id],maxf(maxf(h[k],h[k+1]),maxf(h[k+cols],h[k+cols+1])))

static func _num(v) -> bool:
	return (v is float or v is int) and is_finite(float(v)) and absf(float(v)) <= 10000.0

static func _nums(v, n: int) -> bool:
	if not v is Array or v.size() != n:
		return false
	for x in v:
		if not _num(x):
			return false
	return true

# Trả về "" nếu hợp lệ, ngược lại là thông báo lỗi.
func parse(cfg, bounds: Rect2) -> String:
	peaks.clear()
	if not cfg is Dictionary:
		return "terrain cần là đối tượng."
	for key in cfg:
		if key not in ["base","cell","ops","samples"]:
			return "Trường terrain chưa hỗ trợ • " + str(key).left(32)
	if not bounds.is_finite() or not bounds.has_area():
		return "Biên lưới độ cao không hợp lệ."
	bounds_rect = bounds
	var c = cfg.get("cell", 2.0)
	var base = cfg.get("base", 0.0)
	var ops = cfg.get("ops", [])
	if not _num(c) or c < 0.5 or c > 8.0:
		return "terrain.cell từ 0,5 đến 8."
	if not _num(base):
		return "terrain.base cần là số."
	if not ops is Array or ops.size() > MAX_OPS:
		return "terrain.ops tối đa %d thao tác." % MAX_OPS
	cell = float(c)
	origin = bounds.position
	cols = ceili(bounds.size.x / cell) + 1
	rows = ceili(bounds.size.y / cell) + 1
	if cols < 2 or rows < 2:
		return "Lưới độ cao cần ít nhất 2 × 2 đỉnh."
	if cols * rows > MAX_POINTS:
		return "Lưới độ cao quá lớn, hãy tăng cell."
	h.resize(cols * rows)
	h.fill(float(base))
	if cfg.has("samples"):
		var samples=cfg.samples
		if not samples is Array or samples.size()!=rows:return "terrain.samples sai số hàng"
		for j in rows:
			if not _nums(samples[j],cols):return "terrain.samples hàng %d sai số cột hoặc cao độ"%j
			for i in cols:h[j*cols+i]+=float(samples[j][i])
	var work := 0
	for k in ops.size():
		if not _valid_op(ops[k]):
			return "terrain.ops %d không hợp lệ." % (k + 1)
		work += cols * rows * (ops[k].path.size() - 1 if ops[k].op == "ditch" else 1)
		if work > 6000000:
			return "Địa hình quá phức tạp, hãy tăng cell hoặc giảm số đoạn rãnh."
		_apply(ops[k])
	peak = -INF
	for y in h:
		peak = maxf(peak, y)
	return ""

func _valid_op(o) -> bool:
	if not o is Dictionary:
		return false
	var blend = o.get("blend", 2.0)
	if not _num(blend) or blend < 0.0:
		return false
	match o.get("op"):
		"plateau":
			return _nums(o.get("rect"), 4) and o.rect[2] > 0 and o.rect[3] > 0 and _num(o.get("y"))
		"slope":
			return _nums(o.get("rect"), 4) and o.rect[2] > 0 and o.rect[3] > 0 \
				and _num(o.get("y0")) and _num(o.get("y1")) and o.get("toward") in ["n", "s", "e", "w"]
		"ditch":
			var path = o.get("path")
			if not path is Array or path.size() < 2 or path.size() > 32:
				return false
			for p in path:
				if not _nums(p, 2):
					return false
			return _num(o.get("width")) and o.width > 0 and _num(o.get("depth"))
		"hill":
			return _nums(o.get("at"), 2) and _num(o.get("r")) and o.r > 0 and _num(o.get("h"))
	return false

func _apply(o: Dictionary) -> void:
	var blend := float(o.get("blend", 2.0))
	for j in rows:
		for i in cols:
			var p := origin + Vector2(i, j) * cell
			var k := j * cols + i
			match o.op:
				"plateau":
					h[k] = lerpf(h[k], float(o.y), _rect_weight(p, o.rect, blend))
				"slope":
					var r: Array = o.rect
					var t := 0.0
					match o.toward:
						"n": t = (r[1] + r[3] - p.y) / r[3]
						"s": t = (p.y - r[1]) / r[3]
						"e": t = (p.x - r[0]) / r[2]
						"w": t = (r[0] + r[2] - p.x) / r[2]
					var target := lerpf(o.y0, o.y1, clampf(t, 0.0, 1.0))
					h[k] = lerpf(h[k], target, _rect_weight(p, r, blend))
				"ditch":
					var best := INF
					for s in o.path.size() - 1:
						var a := Vector2(o.path[s][0], o.path[s][1])
						var b := Vector2(o.path[s + 1][0], o.path[s + 1][1])
						if a == b:
							best = minf(best, p.distance_to(a))
							continue
						best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)))
					var over := best - float(o.width) * 0.5
					var w := 1.0 if over <= 0.0 else clampf(1.0 - over / maxf(blend, 0.001), 0.0, 1.0)
					h[k] -= float(o.depth) * w
				"hill":
					var d := p.distance_to(Vector2(o.at[0], o.at[1])) / float(o.r)
					h[k] += float(o.h) * smoothstep(0.0, 1.0, 1.0 - d)

func _rect_weight(p: Vector2, r: Array, blend: float) -> float:
	var dx := maxf(maxf(r[0] - p.x, p.x - r[0] - r[2]), 0.0)
	var dz := maxf(maxf(r[1] - p.y, p.y - r[1] - r[3]), 0.0)
	var d := Vector2(dx, dz).length()
	if d <= 0.0:
		return 1.0
	return clampf(1.0 - d / maxf(blend, 0.001), 0.0, 1.0)

func at(i: int, j: int) -> float:
	return h[clampi(j, 0, rows - 1) * cols + clampi(i, 0, cols - 1)]

# Độ cao mặt đất, khớp đúng tam giác của mesh.
func ground_y(x: float, z: float) -> float:
	var u := (x - origin.x) / cell
	var v := (z - origin.y) / cell
	var i := clampi(floori(u), 0, cols - 2)
	var j := clampi(floori(v), 0, rows - 2)
	var fx := clampf(u - i, 0.0, 1.0)
	var fz := clampf(v - j, 0.0, 1.0)
	# i and j already identify a complete cell, including at map boundaries.
	var k:int=j*cols+i
	if fx + fz <= 1.0:
		var a:float=h[k]
		return a+(h[k+1]-a)*fx+(h[k+cols]-a)*fz
	var b:float=h[k+cols+1]
	return b+(h[k+cols]-b)*(1.0-fx)+(h[k+1]-b)*(1.0-fz)

func normal(x: float, z: float) -> Vector3:
	var e := cell * 0.5
	return Vector3(ground_y(x - e, z) - ground_y(x + e, z), 2.0 * e,
		ground_y(x, z - e) - ground_y(x, z + e)).normalized()

# Tỉ lệ 0..1 trên đoạn a->b nơi chạm đất, hoặc -1 nếu không chạm.
# Giữa hai đường lưới hoặc đường chéo, mặt đất là phẳng nên chỉ cần xét các điểm cắt.
func ray(a: Vector3, b: Vector3, ordered: bool = false) -> float:
	# Clip to the actual map, including the partial last cell. Never extend
	# an edge into a phantom wall behind a gate.
	if minf(a.y, b.y) > peak:
		return -1.0
	if ordered and not peaks.is_empty() and above_tiles(a,b):return -1.
	var first := 0.0
	var last := 1.0
	var start := Vector2(a.x, a.z)
	var delta := Vector2(b.x, b.z) - start
	for axis in 2:
		var offset: float = origin[axis] - start[axis]
		if is_zero_approx(delta[axis]):
			if offset > 0.0 or offset + bounds_rect.size[axis] < 0.0:
				return -1.0
			continue
		var t0: float = offset / delta[axis]
		var t1: float = (offset + bounds_rect.size[axis]) / delta[axis]
		first = maxf(first, minf(t0, t1))
		last = minf(last, maxf(t0, t1))
		if first > last:
			return -1.0
	var from := a.lerp(b, first)
	var to := a.lerp(b, last)
	var t := _ray_inside(from, to, ordered)
	return lerpf(first, last, t) if t >= 0.0 else -1.0

func above_tiles(a:Vector3,b:Vector3)->bool:
	var x0:=clampi(floori((minf(a.x,b.x)-origin.x)/cell),0,cols-2)>>2
	var x1:=clampi(floori((maxf(a.x,b.x)-origin.x)/cell),0,cols-2)>>2
	var z0:=clampi(floori((minf(a.z,b.z)-origin.y)/cell),0,rows-2)>>2
	var z1:=clampi(floori((maxf(a.z,b.z)-origin.y)/cell),0,rows-2)>>2
	if (x1-x0+1)*(z1-z0+1)>12:return false
	var y:=minf(a.y,b.y)-.001
	for j in range(z0,z1+1):
		for i in range(x0,x1+1):
			if peaks[j*pitch+i]>=y:return false
	return true

func _ray_inside(a: Vector3, b: Vector3, ordered: bool) -> float:
	var sample_started=Recorder.clock()
	var result=_ordered_ray_inside(a, b) if ordered else recorded__ray_inside(a, b)
	Recorder.finish_part(8,sample_started)
	return result

# Merge the three ordered crossing sequences (columns, rows, diagonals).
# Between crossings the ray and heightfield triangle are both linear in t.
func _ordered_ray_inside(a: Vector3, b: Vector3) -> float:
	var u0 := (a.x - origin.x) / cell
	var v0 := (a.z - origin.y) / cell
	var u1 := (b.x - origin.x) / cell
	var v1 := (b.z - origin.y) / cell
	var diagonal0 := u0 + v0
	var diagonal1 := u1 + v1
	var du := u1 - u0
	var dv := v1 - v0
	var dd := diagonal1 - diagonal0
	var step_u := 1 if du > 0.0 else -1
	var step_v := 1 if dv > 0.0 else -1
	var step_d := 1 if dd > 0.0 else -1
	var line_u := ceili(u0) if step_u > 0 else floori(u0)
	var line_v := ceili(v0) if step_v > 0 else floori(v0)
	var line_d := ceili(diagonal0) if step_d > 0 else floori(diagonal0)
	var time_u := INF if is_equal_approx(u0, u1) else (line_u - u0) / du
	var time_v := INF if is_equal_approx(v0, v1) else (line_v - v0) / dv
	var time_d := INF if is_equal_approx(diagonal0, diagonal1) else (line_d - diagonal0) / dd
	var prev_t := 0.0
	var prev_d := a.y - ground_y(a.x, a.z)
	if prev_d <= 0.0:
		return 0.0
	while prev_t < 1.0:
		var t := minf(1.0, minf(time_u, minf(time_v, time_d)))
		if t > prev_t:
			var p := a.lerp(b, t)
			var d := p.y - ground_y(p.x, p.z)
			if d <= 0.0:
				return lerpf(prev_t, t, prev_d / (prev_d - d))
			prev_t = t
			prev_d = d
		if time_u == t:
			line_u += step_u
			time_u = (line_u - u0) / du
		if time_v == t:
			line_v += step_v
			time_v = (line_v - v0) / dv
		if time_d == t:
			line_d += step_d
			time_d = (line_d - diagonal0) / dd
	return -1.0

func recorded__ray_inside(a: Vector3, b: Vector3) -> float:
	var u0 := (a.x - origin.x) / cell
	var v0 := (a.z - origin.y) / cell
	var u1 := (b.x - origin.x) / cell
	var v1 := (b.z - origin.y) / cell
	var cuts: Array[float] = [0.0, 1.0]
	for pair in [[u0, u1], [v0, v1], [u0 + v0, u1 + v1]]:
		var s: float = pair[0]
		var e: float = pair[1]
		if is_equal_approx(s, e):
			continue
		for n in range(ceili(minf(s, e)), floori(maxf(s, e)) + 1):
			cuts.append((n - s) / (e - s))
	cuts.sort()
	var prev_t := 0.0
	var prev_d := a.y - ground_y(a.x, a.z)
	if prev_d <= 0.0:
		return 0.0
	for t in cuts:
		var p := a.lerp(b, t)
		var d := p.y - ground_y(p.x, p.z)
		if d <= 0.0:
			return lerpf(prev_t, t, prev_d / (prev_d - d))
		prev_t = t
		prev_d = d
	return -1.0

# Một mảnh mesh chunk x chunk ô, bắt đầu từ ô (ci, cj).
func build_mesh(ci: int, cj: int, chunk := 16) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(cj, mini(cj + chunk, rows - 1)):
		for i in range(ci, mini(ci + chunk, cols - 1)):
			for q in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var x: float = origin.x + (i + q.x) * cell
				var z: float = origin.y + (j + q.y) * cell
				st.set_normal(normal(x, z))
				st.set_uv(Vector2(x, z) * 0.25)
				st.add_vertex(Vector3(x, at(i + q.x, j + q.y), z))
	return st.commit()

# Merge overlapping vertex rectangles so adjacent shutters never disagree
# about the height of a shared triangle. Work on the original lattice.
var lowest=0.
func grade_gates(gates):
	peaks.clear()
	var pads=[]
	for gate in gates:
		if not _nums(gate,3) or gate[2] not in [0.,90.,-90.,180.]:continue
		var p=Vector2(gate[0],gate[1])
		if not bounds_rect.grow(.02).has_point(p):continue
		var yaw=deg_to_rad(gate[2])
		var inward=Vector2(sin(yaw),cos(yaw)).round()
		var side=inward.orthogonal()
		var patch=Rect2(p,Vector2.ZERO)
		var level=-INF
		for width in [-1.72,1.72]:
			for depth in [-.12,1.6]:
				var q=p+side*width+inward*depth
				patch=patch.expand(q)
				level=maxf(level,ground_y(q.x,q.y))
		var lo=((patch.position-origin)/cell).floor().max(Vector2.ZERO)
		var hi=((patch.end-origin)/cell).ceil().min(Vector2(cols-1,rows-1))
		var area=Rect2(lo,hi-lo)
		pads.append([area,level])
	# Adjacent plates share a height, not a bounding rectangle: a pair of
	# perpendicular banks must never flatten the terrain between them.
	var owners={}
	var levels=[]
	for pad in pads:
		var box=pad[0]
		var group=levels.size()
		levels.append(pad[1])
		for j in range(int(box.position.y),int(box.end.y)+1):
			for i in range(int(box.position.x),int(box.end.x)+1):
				var idx=j*cols+i
				if owners.has(idx):
					var other=owners[idx]
					if group!=other:
						levels[group]=maxf(levels[group],levels[other])
						for key in owners:
							if owners[key]==other:owners[key]=group
				owners[idx]=group
	var weights={}
	var blend=maxf(2.5,cell*1.5)
	var extra=ceili(blend/cell)
	for pad in pads:
		var box=pad[0]
		var level=levels[owners[int(box.position.y)*cols+int(box.position.x)]]
		for j in range(maxi(0,int(box.position.y)-extra),mini(rows,int(box.end.y)+extra+1)):
			for i in range(maxi(0,int(box.position.x)-extra),mini(cols,int(box.end.x)+extra+1)):
				var q=Vector2(i,j)
				var dist=q.distance_to(q.clamp(box.position,box.end))*cell
				var w=1.-smoothstep(0.,blend,dist)
				var idx=j*cols+i
				if w>0. and (not weights.has(idx) or w>weights[idx][0]):weights[idx]=[w,level]
	for idx in weights:h[idx]=lerpf(h[idx],weights[idx][1],weights[idx][0])
	peak=-INF
	lowest=INF
	for y in h:
		peak=maxf(peak,y)
		lowest=minf(lowest,y)
	rebuild_peaks()

# Use the corners of every intersected grid cell as a conservative lower
# bound. This includes internal dips and rotated footprints.
func footing(frame,size):
	var aabb=frame*AABB(-size*.5,size)
	var lo=((Vector2(aabb.position.x,aabb.position.z)-origin)/cell).floor().max(Vector2.ZERO)
	var hi=((Vector2(aabb.end.x,aabb.end.z)-origin)/cell).ceil().min(Vector2(cols-1,rows-1))
	var bottom=frame.origin.y-size.y*.5
	if (hi.x-lo.x+1)*(hi.y-lo.y+1)>1024:return minf(bottom,lowest-.12)
	for j in range(int(lo.y),int(hi.y)+1):
		for i in range(int(lo.x),int(hi.x)+1):bottom=minf(bottom,at(i,j)-.12)
	return bottom

# Start at the actual outermost mesh vertices, even for a partial last cell.
# Extrude the closed perimeter in order, sharing the corner spokes.
func apron_mesh():
	var loop=[]
	for i in cols:loop.append(Vector2i(i,0))
	for j in range(1,rows):loop.append(Vector2i(cols-1,j))
	for i in range(cols-2,-1,-1):loop.append(Vector2i(i,rows-1))
	for j in range(rows-2,0,-1):loop.append(Vector2i(0,j))
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring=[]
	for ij in loop:
		var q=origin+Vector2(ij)*cell
		var edge=Vector3(q.x,at(ij.x,ij.y),q.y)
		var out=Vector3(int(ij.x==cols-1)-int(ij.x==0),0,int(ij.y==rows-1)-int(ij.y==0))
		ring.append([edge,edge+out*2.,edge+out*6.+Vector3.UP*.65,edge+out*64.+Vector3.UP*5.])
	for i in ring.size():
		var a=ring[i]
		var b=ring[(i+1)%ring.size()]
		for k in 3:
			for v in [a[k],a[k+1],b[k],b[k],a[k+1],b[k+1]]:
				st.set_normal(normal(v.x,v.z))
				st.set_uv(Vector2(v.x,v.z)*.25)
				st.add_vertex(v)
	return st.commit()
