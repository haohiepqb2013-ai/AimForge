extends RefCounted
# Local +Y is up. The same transformed boxes drive visuals and segment hits.
const WALK=1
const SHOT=2
const DRAW=4
const SOLID=WALK|SHOT|DRAW
const BIN=4.
const MAX_PARTS=4096
var bins={}
var targets=[]
var ray_cells={}
var ray_list:Array[RayCell]=[]
var batches={}
var cargo_batches={}
var assets=[]
var camera_occluders=[]
var count=0
var error=""

# Group by centre, but test the union of full bounds so long rotated
# pieces cannot disappear when a segment clips a neighbouring cell.
class RayCell:
	var bounds:AABB
	var pieces=[]
	func add(part):
		bounds=part.bounds if pieces.is_empty() else bounds.merge(part.bounds)
		pieces.append(part)

class Piece:
	var frame:Transform3D
	var inverse:Transform3D
	var bounds:AABB
	var local:AABB
	var material:String
	var support:bool
	func _init(t,size,tag,can_stand):
		frame=t
		inverse=t.affine_inverse()
		local=AABB(-size*.5,size)
		bounds=t*local
		material=tag
		support=can_stand

	func contains(p:Vector3,pad:float=0.) -> bool:
		var q:=inverse*p
		if pad>0.:
			var dx=maxf(0.,absf(q.x)-local.end.x)
			var dz=maxf(0.,absf(q.z)-local.end.z)
			return dx*dx+dz*dz<=pad*pad
		return absf(q.x)<=local.end.x+pad+.00001 and absf(q.z)<=local.end.z+pad+.00001

	func hit(a:Vector3,b:Vector3) -> Array:
		if bounds.intersects_segment(a,b)==null:return []
		var local_hit=local.intersects_segment(inverse*a,inverse*b)
		if local_hit==null:return []
		var axis=(local_hit/local.size).abs().max_axis_index()
		var n=Vector3.ZERO
		n[axis]=1. if local_hit[axis]>0. else -1.
		return [frame*local_hit,(frame.basis*n).normalized(),material]

static func bin_at(p:Vector3) -> Vector2i:
	return Vector2i(floori(p.x/BIN),floori(p.z/BIN))

const EMPTY_BIN=[]
func nearby(p:Vector3) -> Array:
	return bins.get(bin_at(p),EMPTY_BIN)

var foundation
func box(t,center,size,color,tag="concrete",flags=SOLID,support=true):
	if error!="":return
	count+=1
	if count>MAX_PARTS:
		error="Quá nhiều chi tiết hình học."
		return
	var frame=Transform3D(t.basis,t*center)
	# Extend only ground-contact parts, keeping the top, windows and open bays.
	if foundation and absf(center.y-size.y*.5)<.001 and (flags & (WALK|SHOT)):
		var depth=frame.origin.y-size.y*.5-foundation.footing(frame,size)
		if depth>.001:
			if not (flags & DRAW):
				box(t,Vector3(center.x,center.y-size.y*.5-depth*.5,center.z),Vector3(size.x,depth,size.z),color,tag,DRAW)
			frame.origin.y-=depth*.5
			size.y+=depth
	if flags & DRAW:
		var key=bin_at(frame.origin)/4
		if not batches.has(key):batches[key]=[]
		batches[key].append([Transform3D(frame.basis * Basis.from_scale(size),frame.origin),color])
	if flags & DRAW and not (flags & SHOT) and size.length_squared()>.64:
		camera_occluders.append(Piece.new(frame,size,tag,false))
	if not (flags & (WALK|SHOT)):return
	var part=Piece.new(frame,size,tag,support)
	if flags & SHOT:
		targets.append(part)
		var key=bin_at(frame.origin)
		if not ray_cells.has(key):
			ray_cells[key]=RayCell.new()
			ray_list.append(ray_cells[key])
		ray_cells[key].add(part)
	if flags & WALK:
		# One metre overlap covers the largest standing radius and entry probe.
		var a=bin_at(part.bounds.position-Vector3.ONE)
		var b=bin_at(part.bounds.end+Vector3.ONE)
		if (b.x-a.x+1)*(b.y-a.y+1)>12000:
			error="Khối va chạm quá lớn."
			return
		for x in range(a.x,b.x+1):
			for z in range(a.y,b.y+1):
				var key=Vector2i(x,z)
				if not bins.has(key):bins[key]=[]
				bins[key].append(part)

func hit(a:Vector3,b:Vector3) -> Array:
	var result=[]
	var stop=b
	for cell in ray_list:
		if cell.bounds.intersects_segment(a,stop)==null:continue
		for part in cell.pieces:
			var contact=part.hit(a,stop)
			if contact.is_empty():continue
			result=contact
			stop=contact[0]
	return result

# Windows in the local XY plane. X is relative to the wall centre, Y to its foot.
func wall(t,w,h,d,openings,ink,tag):
	if not openings is Array or openings.size()>12:return "openings cần mảng tối đa 12 lỗ."
	var pieces=[Rect2(-w*.5,0,w,h)]
	var holes=[]
	for spec in openings:
		if spec is Dictionary:
			spec=[spec.get("x"),spec.get("y"),spec.get("w"),spec.get("h")]
		if not preload("res://heightfield.gd")._nums(spec,4):return "Lỗ cần [x, y, w, h]."
		var cut=Rect2(spec[0]-spec[2]*.5,spec[1],spec[2],spec[3])
		if minf(cut.size.x,cut.size.y)<.04 or not Rect2(-w*.5,0,w,h).grow(.0001).encloses(cut):
			return "Lỗ vượt mép tường hoặc quá nhỏ."
		for other in holes:
			if other.intersects(cut):return "Hai lỗ chồng nhau."
		holes.append(cut)
		var next=[]
		for rect in pieces:
			var joint=rect.intersection(cut)
			if not joint.has_area():
				next.append(rect)
				continue
			for part in [Rect2(rect.position,Vector2(joint.position.x-rect.position.x,rect.size.y)),
					Rect2(joint.end.x,rect.position.y,rect.end.x-joint.end.x,rect.size.y),
					Rect2(joint.position.x,rect.position.y,joint.size.x,joint.position.y-rect.position.y),
					Rect2(joint.position.x,joint.end.y,joint.size.x,rect.end.y-joint.end.y)]:
				if minf(part.size.x,part.size.y)>.00001:next.append(part)
		pieces=next
	if pieces.is_empty():return "Lỗ không được xóa toàn bộ tường."
	for part in pieces:
		var p=part.get_center()
		box(t,Vector3(p.x,p.y,0),Vector3(part.size.x,part.size.y,d),ink,tag)
	return error

# X spans the rail. A continuous movement guard is never used for bullets.
func rail(t,width,height,kind,mesh=false,rise=0.):
	if kind=="none":return
	var ink=Color("334451") if mesh else Color("e4a742")
	var slope=atan2(rise,width)
	var line=Transform3D(t.basis*Basis(Vector3.BACK,slope),t.origin)
	var length=Vector2(width,rise).length()
	var sections=clampi(ceili(width/.32),1,256) if rise!=0. else 1
	for i in sections:
		var f=(i+.5)/sections-.5
		box(t,Vector3(width*f,height*.5+rise*f,0),Vector3(width/sections,height,.09),ink,"metal",SOLID if kind=="solid" else WALK,false)
	if kind=="solid":return
	var bars=clampi(ceili(width/(.31 if mesh else .86)),1,256)
	for i in bars+1:
		var f=float(i)/bars-.5
		var thickness=.016 if mesh and i%6!=0 else .052
		box(t,Vector3(f*width,height*.5+rise*f,0),Vector3(thickness,height,thickness),ink,"metal",SHOT|DRAW)
	var rows=clampi(ceili(height/.34),1,32) if mesh else 1
	for i in range(1,rows+1):
		var thickness=.014 if i<rows else .069
		var frame=line
		frame.origin.y+=height*i/rows-thickness*.5
		box(frame,Vector3.ZERO,Vector3(length,thickness,thickness),ink,"metal",SHOT|DRAW)

func cargo(t,center,size,ink,tag,wood):
	box(t,center,size,ink,tag,WALK|SHOT)
	preload("res://cargo.gd").new().draw(cargo_batches,t.translated_local(center),size,ink,wood)

func build(g,compact_foliage=false):
	for key in cargo_batches:
		render_batch(g,cargo_batches[key],.39 if key else .91)
	for entries in batches.values():
		render_batch(g,entries,.79)

	var foliage={}
	for item in assets:
		if compact_foliage and item[0] in ["oak","spruce1","grass","weeds"]:
			var offset=item[1].origin
			var sector=Vector2i(floori(offset.x/16.),floori(offset.z/16.))
			var key=[item[0],sector]
			if not foliage.has(key):foliage[key]=[]
			foliage[key].append(item)
		else:
			var node=g.art(g.arena,item[0])
			node.transform=asset_frame(item,node.mesh.get_aabb())
	for entries in foliage.values():
		batch_foliage(g,entries)

func asset_frame(item,bounds: AABB) -> Transform3D:
	var scale_by=item[2]/bounds.size
	var anchor=bounds.get_center()
	anchor.y=bounds.position.y
	return item[1]*Transform3D(Basis.IDENTITY.scaled(scale_by),-anchor*scale_by)

func batch_foliage(g,entries):
	var asset=g.art(g.arena,entries[0][0])
	var batch=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.mesh=asset.mesh
	var small=entries[0][0] in ["grass","weeds"]
	var quality=int(g.opt("Quality"))
	var stride=2 if small and quality==0 else 1
	batch.instance_count=ceili(float(entries.size())/stride)
	var bounds=asset.mesh.get_aabb()
	for i in batch.instance_count:
		batch.set_instance_transform(i,asset_frame(entries[i*stride],bounds))
	var node=MultiMeshInstance3D.new()
	node.multimesh=batch
	node.material_override=asset.material_override
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if small else asset.cast_shadow
	if small:node.visibility_range_end=[17.,25.,32.,40.][quality]
	g.arena.remove_child(asset)
	asset.queue_free()
	g.arena.add_child(node)

func render_batch(g,entries,roughness):
	var batch=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_colors=true
	batch.mesh=BoxMesh.new()
	batch.instance_count=entries.size()
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.roughness=roughness
	batch.mesh.material=mat
	for i in entries.size():
		batch.set_instance_transform(i,entries[i][0])
		batch.set_instance_color(i,entries[i][1])
	var node=MultiMeshInstance3D.new()
	node.multimesh=batch
	g.arena.add_child(node)

# Visibility needs only existence. Preserve both broad and oriented tests.
var recent_blocker:Piece

func blocks_segment(a:Vector3,b:Vector3) -> bool:
	# Re-test the last static blocker, never cache a visibility decision.
	var prev:=recent_blocker
	if prev and prev.bounds.intersects_segment(a,b)!=null and prev.local.intersects_segment(prev.inverse*a,prev.inverse*b)!=null:
		return true
	for cell:RayCell in ray_list:
		if cell.bounds.intersects_segment(a,b)==null:continue
		for part:Piece in cell.pieces:
			if part.bounds.intersects_segment(a,b)!=null and part.local.intersects_segment(part.inverse*a,part.inverse*b)!=null:
				recent_blocker=part
				return true
	return false
