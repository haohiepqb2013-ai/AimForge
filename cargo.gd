extends RefCounted
# Visual instances only. The envelope is centred at the collider origin.
var frame:Transform3D
var groups:Dictionary

func panel(p,size,color,metal=false):
	var key=metal
	if not groups.has(key):groups[key]=[]
	groups[key].append([Transform3D(frame.basis*Basis.from_scale(size),frame*p),color])

func draw(batches,t,size,c,wood):
	groups=batches
	frame=t
	var w=size.x
	var h=size.y
	var d=size.z
	if minf(w,minf(h,d))<.32:
		panel(Vector3.ZERO,size,c)
		return
	var dark=c.darkened(.48)
	var trim=Color("41494c") if wood else c.darkened(.29)
	var foot=minf(.13,h*.15) if wood else .04
	var lid=.035 if wood else .05
	var span=h-foot-lid
	var mid=(foot-lid)*.5
	var post=minf(.086,minf(w,d)*.16)
	# Recess the core, leaving the last 12 mm for straps and corner posts.
	panel(Vector3(0,mid,0),Vector3(w-.048,span,d-.048),dark)
	panel(Vector3(0,(h-lid)*.5,0),Vector3(w-.012,lid,d-.012),c.lightened(.13),not wood)
	if wood:
		for x in [-.38,0.,.38]:
			panel(Vector3(w*x,(foot-h)*.5,0),Vector3(.17*w,foot,d-.024),dark)
	else:
		panel(Vector3(0,(foot-h)*.5,0),Vector3(w-.012,foot,d-.012),trim,true)
	for x in [-1,1]:
		for z in [-1,1]:
			panel(Vector3(x*(w-post)*.5,mid,z*(d-post)*.5),Vector3(post,span,post),c.darkened(.23) if wood else trim,not wood)
	for axis in [0,2]:
		var along=2-axis
		var length=size[along]-2.*post-.008
		var n=clampi(roundi(length/(.31 if wood else .64)),2,10)
		for side in [-1,1]:
			var p=Vector3.UP*mid
			var dims=Vector3.UP*(span-.012)
			p[axis]=side*(size[axis]*.5-.021)
			dims[axis]=.018
			dims[along]=length/n-.007
			for i in n:
				p[along]=length*((i+.5)/n-.5)
				panel(p,dims,c.darkened(.054*(i%2)),not wood)
			p[axis]=side*(size[axis]*.5-.009)
			p[along]=0.
			dims[along]=length
			dims.y=minf(span*.11,.066)
			for sign_y in [-1,1]:
				p.y=mid+sign_y*span*(.29 if wood else .39)
				panel(p,dims,trim,true)
