extends RefCounted
# All coordinates are local to the centre of the authored footprint.
var frame:Transform3D
var inverse:Transform3D
var area:Rect2
var axis:Vector2
var low:float
var high:float
var grade:float
var normal:Vector3
var box:AABB
var steps=0
var landing=0.
var under=false
var tread=0.
var width=0.
var run=0.
var first=0
var material="concrete"

func _init(t,w,d,dir,a,b,n=0,rest=0.,open=false):
	frame=t
	inverse=t.affine_inverse()
	axis=dir
	area=Rect2(-w*.5,-d*.5,w,d)
	low=a
	high=b
	steps=n
	under=open
	landing=rest
	width=absf(dir.orthogonal().dot(area.size))
	run=absf(dir.dot(area.size))
	grade=(high-low)/(run-landing)
	normal=Vector3(-dir.x*grade,1,-dir.y*grade).normalized()
	if steps:
		tread=(run-landing)/steps
		first=floori(steps*.5)
		# The smooth support starts one tread in front of the first riser.
		area.size.y+=tread
	box=AABB(Vector3(-w*.5,0,-d*.5),Vector3(w,b,area.size.y))

func contains(p:Vector3,pad:float=0.) -> bool:
	var local:=inverse*p
	return absf(local.x)<=area.size.x*.5+pad+.00001 and local.z>=area.position.y-pad-.00001 and local.z<=area.end.y+pad+.00001

func local_top(q):
	var u=clampf(axis.dot(q)+run*.5+tread,0.,run+tread)
	if steps:u-=clampf(u-first*tread,0.,landing)
	return minf(high,low+grade*u)

func top(q):
	var local=inverse*Vector3(q.x,0,q.y)
	return local_top(Vector2(local.x,local.z))

func bottom(p:Vector3,pad:float):
	if not under:return -INF
	var local:=inverse*p
	return local_top(Vector2(local.x,local.z+pad))-.14

func hit(a:Vector3,b:Vector3) -> Array:
	if steps:return [] # Step meshes supply their own exact hit boxes.
	var start=inverse*a
	var stop=inverse*b
	var p=box.intersects_segment(start,stop)
	if p==null:return []
	var above=p.y-local_top(Vector2(p.x,p.z))
	if above>.00001:
		var down=low+grade*(axis.dot(Vector2(stop.x,stop.z))+run*.5)-stop.y
		if down<0.:return []
		p=p.lerp(stop,above/(above+down))
		if not box.grow(.0001).has_point(p):return []
		return [frame*p,frame.basis*normal]
	if absf(above)<.00001:return [frame*p,frame.basis*normal]
	var side=((p-box.get_center())/box.size).abs().max_axis_index()
	var n=Vector3.ZERO
	n[side]=1. if p[side]>box.get_center()[side] else -1.
	return [frame*p,frame.basis*n]

func assemble(geo,style,ink):
	if steps:
		var rise=(high-low)/steps
		for i in steps:
			var z=run*.5-i*tread-(landing if i>=first else 0.)
			var depth=tread+(landing if i==first-1 else 0.)
			var y=low+(i+1)*rise
			var thick=rise+.14 if under else y
			geo.box(frame,Vector3(0,y-thick*.5,z-depth*.5),Vector3(width,thick,depth),ink,material,geo.DRAW|geo.SHOT)
			geo.box(frame,Vector3(0,y-.012,z+.001),Vector3(width,.024,.004),Color("eab153"),material,geo.DRAW)
	if style=="none":return
	var ranges=[[-tread,run-tread],[run-tread,run]] if steps else [[0.,run]]
	if landing>0.:
		var front=(first-1)*tread
		ranges=[[-tread,front],[front,front+landing],[front+landing,run-tread],[run-tread,run]]
	var forward=Vector3(axis.x,0,axis.y)
	var across=forward.cross(Vector3.UP)
	for side in [-1,1]:
		for span in ranges:
			var length=span[1]-span[0]
			if length<.001:continue
			var a=local_top(axis*(span[0]-run*.5))
			var b=local_top(axis*(span[1]-run*.5))
			var center=forward*((span[0]+span[1]-run)*.5)+across*side*(width*.5-.04)
			center.y=(a+b)*.5
			var t=frame*Transform3D(Basis(forward,Vector3.UP,across),center)
			geo.rail(t,length,1.05,style,false,b-a)
