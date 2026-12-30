extends RefCounted
const Recorder=preload("res://frame_recorder.gd")
const CELL := 8.0
const EDGE_PAD := 0.001
const MIN_SOLIDS := 16
const MAX_CELLS_PER_BOX := 256

var boxes: Array
var indexed_count: int
var cells: Dictionary = {}
var oversized: Array[int] = []
var seen := PackedInt64Array()
var query_id := 0

func _init(solids: Array):
	boxes=solids
	indexed_count=solids.size()
	seen.resize(indexed_count)
	for id in indexed_count:
		var box: AABB=boxes[id]
		var lo := Vector2i(floori((box.position.x-EDGE_PAD)/CELL),floori((box.position.z-EDGE_PAD)/CELL))
		var hi := Vector2i(floori((box.end.x+EDGE_PAD)/CELL),floori((box.end.z+EDGE_PAD)/CELL))
		if (hi.x-lo.x+1)*(hi.y-lo.y+1)>MAX_CELLS_PER_BOX:
			oversized.append(id)
			continue
		for z in range(lo.y,hi.y+1):
			for x in range(lo.x,hi.x+1):
				var key := Vector2i(x,z)
				if not cells.has(key):cells[key]=[]
				cells[key].append(id)

func matches(solids: Array) -> bool:
	# Layout solids are static in a match. Fall back if a caller edits the list length.
	return indexed_count==solids.size() and is_same(boxes,solids)

func segment_boxes(a:Vector3,b:Vector3)->Array:
	var lo:=Vector2i(floori(minf(a.x,b.x)/CELL),floori(minf(a.z,b.z)/CELL))
	var hi:=Vector2i(floori(maxf(a.x,b.x)/CELL),floori(maxf(a.z,b.z)/CELL))
	if indexed_count<MIN_SOLIDS or (hi.x-lo.x+1)*(hi.y-lo.y+1)>16:return boxes
	query_id+=1
	var ids:=oversized.duplicate()
	for z in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			for id:int in cells.get(Vector2i(x,z),[]):
				if seen[id]==query_id:continue
				seen[id]=query_id
				ids.append(id)
	# Preserve the original tie break for touching surfaces.
	ids.sort()
	var result:Array=[]
	for id in ids:result.append(boxes[id])
	return result

func blocked(a: Vector3,b: Vector3) -> bool:
	# A short ray on a dense layout saves the most tests. For sparse layouts
	# or long diagonals, scanning a few AABBs is cheaper than crossing many cells.
	if indexed_count<MIN_SOLIDS:return linear_blocked(a,b)
	var start := Vector2i(floori(a.x/CELL),floori(a.z/CELL))
	var end := Vector2i(floori(b.x/CELL),floori(b.z/CELL))
	var span := (end-start).abs()
	if span.x+span.y>6:return linear_blocked(a,b)
	if hits_candidates(oversized,a,b):return true
	if start==end:
		var bucket: Variant=cells.get(start)
		return bucket!=null and hits_candidates(bucket,a,b)
	var dx := float(b.x)-float(a.x)
	var dz := float(b.z)-float(a.z)
	var step_x := 1 if dx>0.0 else -1
	var step_z := 1 if dz>0.0 else -1
	var stride_x := INF if dx==0.0 else CELL/absf(dx)
	var stride_z := INF if dz==0.0 else CELL/absf(dz)
	var next_x := INF if dx==0.0 else ((start.x+int(step_x>0))*CELL-a.x)/dx
	var next_z := INF if dz==0.0 else ((start.y+int(step_z>0))*CELL-a.z)/dz
	var coord := start
	query_id+=1
	# A box on a cell edge is indexed on both sides, including corner ties.
	while true:
		var candidates: Variant=cells.get(coord)
		if candidates!=null:
			for id: int in candidates:
				if seen[id]==query_id:continue
				seen[id]=query_id
				if Recorder.active:Recorder.solid_checks+=1
				var box: AABB=boxes[id]
				if box.intersects_segment(a,b)!=null:return true
		if coord==end:return false
		if coord.y==end.y or (coord.x!=end.x and next_x<=next_z):
			coord.x+=step_x
			next_x+=stride_x
		else:
			coord.y+=step_z
			next_z+=stride_z
	return false

func hits_candidates(indices: Array,a: Vector3,b: Vector3) -> bool:
	for id: int in indices:
		var box: AABB=boxes[id]
		if Recorder.active:Recorder.solid_checks+=1
		if box.intersects_segment(a,b)!=null:return true
	return false

func linear_blocked(a: Vector3,b: Vector3) -> bool:
	for box: AABB in boxes:
		if Recorder.active:Recorder.solid_checks+=1
		if box.intersects_segment(a,b)!=null:return true
	return false
