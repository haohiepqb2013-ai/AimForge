extends RefCounted
# Cosmetic world, never queried by weapons, AI or the network simulation.

const PARENTS=[-1,0,0,2,0,4,10,6,10,8,0,7,9]
const ORDER=[0,1,2,3,4,5,10,6,7,11,8,9,12]
const MASS=[20.,5.,3.,2.,3.,2.,7.,4.,7.,4.,14.,1.5,1.5]
const SIZES=[
	Vector3(.42,.406,.35),Vector3(.28,.35,.31),
	Vector3(.13,.28,.13),Vector3(.12,.24,.12),Vector3(.13,.28,.13),Vector3(.12,.24,.12),
	Vector3(.154,.31,.16),Vector3(.14,.26,.14),Vector3(.154,.31,.16),Vector3(.14,.26,.14),
	Vector3(.36,.215,.245),Vector3(.17,.104,.288),Vector3(.17,.104,.288)]
const TERRAIN=1<<25
class Rig:
	var ids=[]
	var joints=[]
	var local=[]
	var pose=[]
	var enabled=[]
	var pins=[]
	var shoes=[]
	var active=false
	var quiet=0

var space:RID
var shapes={}
var statics=[]
var rigs=[]
var shin
var frozen=false

func shape(size):
	if not shapes.has(size):
		var rid=PhysicsServer3D.box_shape_create()
		PhysicsServer3D.shape_set_data(rid,size*.5)
		shapes[size]=rid
	return shapes[size]

func fixed(tx,collider):
	var rid=PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(rid,PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_set_collision_layer(rid,TERRAIN)
	PhysicsServer3D.body_set_collision_mask(rid,0)
	PhysicsServer3D.body_add_shape(rid,collider)
	PhysicsServer3D.body_set_state(rid,PhysicsServer3D.BODY_STATE_TRANSFORM,tx)
	PhysicsServer3D.body_set_space(rid,space)
	statics.append(rid)

func setup(host):
	var g=host.game
	space=PhysicsServer3D.space_create()
	PhysicsServer3D.space_set_active(space,true)
	PhysicsServer3D.area_set_param(space,PhysicsServer3D.AREA_PARAM_GRAVITY,g.afm_physics.gravity)
	PhysicsServer3D.area_set_param(space,PhysicsServer3D.AREA_PARAM_GRAVITY_VECTOR,Vector3.DOWN)
	var t=g.terrain
	if t and t.heightfield:
		var h=t.heightfield
		var faces=PackedVector3Array()
		var offsets=[Vector2i.ZERO,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.ONE,Vector2i.DOWN,Vector2i.RIGHT]
		for z in h.rows-1:
			for x in h.cols-1:
				for d in offsets:
					faces.append(Vector3(h.origin.x+(x+d.x)*h.cell,h.at(x+d.x,z+d.y),h.origin.y+(z+d.y)*h.cell))
		var ground=PhysicsServer3D.concave_polygon_shape_create()
		PhysicsServer3D.shape_set_data(ground,{"faces":faces,"backface_collision":true})
		shapes["ground"]=ground
		fixed(Transform3D.IDENTITY,ground)
	else:
		fixed(Transform3D(Basis.IDENTITY,Vector3.DOWN*.25),shape(Vector3(1600,.5,1600)))
	var seen={}
	for list in [g.course.solids,t.boxes if t else []]:
		for b:AABB in list:
			if not b.has_volume() or seen.has(b):continue
			seen[b]=true
			fixed(Transform3D(Basis.IDENTITY,b.get_center()),shape(b.size))
	if t:
		for ramp in t.ramps:
			var axis=Vector3(ramp.axis.y,0,-ramp.axis.x)
			var rot=Basis(axis,-atan(ramp.grade))
			var mid=Vector3.UP*(ramp.low+ramp.high)*.5-rot.y*.06
			var size=Vector3(ramp.area.size.x,.12,ramp.area.size.y)
			size[0 if ramp.axis.x!=0. else 2]*=sqrt(1.+ramp.grade*ramp.grade)
			fixed(ramp.frame*Transform3D(rot,mid),shape(size))
		for bin in t.geo.bins.values():
			for piece in bin:
				if seen.has(piece):continue
				seen[piece]=true
				fixed(piece.frame*Transform3D(Basis.IDENTITY,piece.local.get_center()),shape(piece.local.size))
	var temp=g.art(host,"lab11/shin")
	shin=temp.mesh
	temp.queue_free()
	for row in host.slots:
		var r=Rig.new()
		rigs.append(r)
		row.sim=r
		for side in 2:
			var shoe=g.art(host,"lab11/shoe")
			shoe.hide()
			r.shoes.append(shoe)
		for i in 13:
			var b=PhysicsServer3D.body_create()
			PhysicsServer3D.body_set_collision_layer(b,1)
			PhysicsServer3D.body_set_collision_mask(b,TERRAIN)
			PhysicsServer3D.body_add_shape(b,shape(SIZES[i]))
			PhysicsServer3D.body_set_param(b,PhysicsServer3D.BODY_PARAM_MASS,MASS[i])
			# A lower bound on inertia prevents light wrists/feet from spinning
			# faster than the constraint solver can correct at 60 Hz.
			PhysicsServer3D.body_set_param(b,PhysicsServer3D.BODY_PARAM_INERTIA,Vector3.ONE*maxf(.11,MASS[i]*.035))
			PhysicsServer3D.body_set_param(b,PhysicsServer3D.BODY_PARAM_ANGULAR_DAMP,2.5)
			PhysicsServer3D.body_set_param(b,PhysicsServer3D.BODY_PARAM_LINEAR_DAMP,.32)
			r.ids.append(b)
			r.joints.append(PhysicsServer3D.joint_create())
			r.enabled.append(false)
			r.pins.append(Vector3.ZERO)
			r.pose.append(Transform3D.IDENTITY)
			r.local.append(Transform3D.IDENTITY)

func attach(r,i,point):
	var parent=PARENTS[i]
	var a=r.ids[parent]
	var b=r.ids[i]
	var rid=r.joints[i]
	var hinge=i in [3,5,7,9]
	var joint=Transform3D(r.pose[i].basis*(Basis(Vector3.UP,PI*.5) if hinge else Basis(Vector3.BACK,PI*.5)),point)
	var fa=r.pose[parent].affine_inverse()*joint
	var fb=r.pose[i].affine_inverse()*joint
	r.local[i]=Transform3D(Basis.IDENTITY,fa.origin)
	r.pins[i]=fb.origin
	if hinge:
		PhysicsServer3D.joint_make_hinge(rid,a,fa,b,fb)
		PhysicsServer3D.hinge_joint_set_param(rid,PhysicsServer3D.HINGE_JOINT_LIMIT_LOWER,-1.16)
		PhysicsServer3D.hinge_joint_set_param(rid,PhysicsServer3D.HINGE_JOINT_LIMIT_UPPER,1.08)
		PhysicsServer3D.hinge_joint_set_flag(rid,PhysicsServer3D.HINGE_JOINT_FLAG_USE_LIMIT,true)
	else:
		PhysicsServer3D.joint_make_cone_twist(rid,a,fa,b,fb)
		var swing=1.3 if i in [2,4] else (.76 if i in [6,8] else .38)
		PhysicsServer3D.cone_twist_joint_set_param(rid,PhysicsServer3D.CONE_TWIST_JOINT_SWING_SPAN,swing)
		PhysicsServer3D.cone_twist_joint_set_param(rid,PhysicsServer3D.CONE_TWIST_JOINT_TWIST_SPAN,swing*.7)
	PhysicsServer3D.joint_disable_collisions_between_bodies(rid,true)

func start(row):
	var r=row.sim
	var core=row.links[0]
	if not core.shown:return
	var root=Transform3D(Basis(core.rotation),core.pivot)
	var up=root.basis.y
	var pivot=[]
	for i in 13:
		var link=row.links[i if i<10 else [0,7,9][i-10]]
		var pos=link.pivot
		var basis=Basis(link.rotation)
		var center=Vector3.DOWN*SIZES[i].y*.5
		if i==0:center=Vector3.UP*.095
		if i==1:center=Vector3.UP*.205
		if i==10:
			pos=root.origin-up*.117
			center=Vector3.DOWN*.116
		if i>=11:
			pos=(Transform3D(basis,pos)*link.offset)*(Vector3.DOWN*.30)
			center=Vector3(0,-.055,.016)
		if i in [7,9]:link.mesh.mesh=shin
		if i>=11:
			var shoe=r.shoes[i-11]
			shoe.material_override=link.mesh.material_override
			shoe.global_transform=Transform3D(basis,pos)
			shoe.visible=link.shown
		pivot.append(pos)
		r.enabled[i]=link.shown
		r.pose[i]=Transform3D(basis,pos+basis*center)
	r.active=true
	r.quiet=0
	for i in ORDER:
		if i>0 and not r.enabled[PARENTS[i]]:
			r.enabled[i]=false
			if i>=11:r.shoes[i-11].hide()
			elif i<10:row.links[i].mesh.hide()
		if not r.enabled[i]:continue
		var b=r.ids[i]
		PhysicsServer3D.body_set_state(b,PhysicsServer3D.BODY_STATE_TRANSFORM,r.pose[i])
		PhysicsServer3D.body_set_state(b,PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY,row.speed*clampf(1.+(pivot[i]-root.origin).y,.18,1.3))
		PhysicsServer3D.body_set_state(b,PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY,row.links[i].omega.limit_length(6.) if i<10 else Vector3.ZERO)
		PhysicsServer3D.body_set_state(b,PhysicsServer3D.BODY_STATE_SLEEPING,false)
		PhysicsServer3D.body_set_space(b,space)
		if i>0:attach(r,i,pivot[i])

func update(row):
	var r=row.sim
	var motion=0.
	for i in ORDER:
		if not r.enabled[i]:continue
		var tx:Transform3D=PhysicsServer3D.body_get_state(r.ids[i],PhysicsServer3D.BODY_STATE_TRANSFORM)
		if not tx.is_finite() or tx.origin.distance_squared_to(r.pose[i].origin)>1.:
			stop(r)
			return
		motion=maxf(motion,tx.origin.distance_squared_to(r.pose[i].origin))
		if i>0:tx.origin=r.pose[PARENTS[i]]*r.local[i].origin-tx.basis*r.pins[i]
		r.pose[i]=tx
		if i<10:
			var link=row.links[i]
			link.pivot=tx.origin-tx.basis.y*.095 if i==0 else tx*r.pins[i]
			link.rotation=tx.basis.get_rotation_quaternion()
			link.mesh.global_transform=Transform3D(tx.basis,link.pivot)*link.offset
		elif i>10:r.shoes[i-11].global_transform=Transform3D(tx.basis,tx*r.pins[i])
	r.quiet=r.quiet+1 if motion<.000025 else 0
	if row.age>2.25 or (row.age>.55 and r.quiet>=8):
		stop(r)
		row.sleeping=true

func stop(r):
	if not r.active:return
	r.active=false
	for i in 13:
		if r.enabled[i]:
			if i>0:PhysicsServer3D.joint_clear(r.joints[i])
			PhysicsServer3D.body_set_space(r.ids[i],RID())

func dispose():
	for r in rigs:
		for j in r.joints:PhysicsServer3D.free_rid(j)
		for b in r.ids:PhysicsServer3D.free_rid(b)
	for b in statics:PhysicsServer3D.free_rid(b)
	for id in shapes.values():PhysicsServer3D.free_rid(id)
	if space.is_valid():PhysicsServer3D.free_rid(space)


