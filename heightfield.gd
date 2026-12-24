extends RefCounted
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
	if not cfg is Dictionary:
		return "terrain cần là đối tượng."
	for key in cfg:
		if key not in ["base","cell","ops"]:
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
	if fx + fz <= 1.0:
		return at(i, j) + (at(i + 1, j) - at(i, j)) * fx + (at(i, j + 1) - at(i, j)) * fz
	return at(i + 1, j + 1) + (at(i, j + 1) - at(i + 1, j + 1)) * (1.0 - fx) \
		+ (at(i + 1, j) - at(i + 1, j + 1)) * (1.0 - fz)

func normal(x: float, z: float) -> Vector3:
	var e := cell * 0.5
	return Vector3(ground_y(x - e, z) - ground_y(x + e, z), 2.0 * e,
		ground_y(x, z - e) - ground_y(x, z + e)).normalized()

# Tỉ lệ 0..1 trên đoạn a->b nơi chạm đất, hoặc -1 nếu không chạm.
# Giữa hai đường lưới hoặc đường chéo, mặt đất là phẳng nên chỉ cần xét các điểm cắt.
func ray(a: Vector3, b: Vector3) -> float:
	# Clip to the actual map, including the partial last cell. Never extend
	# an edge into a phantom wall behind a gate.
	if minf(a.y, b.y) > peak:
		return -1.0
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
	var t := _ray_inside(from, to)
	return lerpf(first, last, t) if t >= 0.0 else -1.0

func _ray_inside(a: Vector3, b: Vector3) -> float:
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
