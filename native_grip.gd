extends RefCounted
const Solver=preload("res://support_hand_ik.gd")
const SUPPORT=[Vector3(-.065,-.105,.044),Vector3(-.062,-.066,-.258),Vector3(-.061,-.062,-.307),Vector3(-.06,-.07,-.32),Vector3(-.06,-.07,-.34),Vector3(-.06,-.07,-.32)]
const PRIMARY=[Vector3(.049,-.069,.075),Vector3(.063,-.052,.087),Vector3(.066,-.055,.09)]
static func point(sk,key):
	return sk.get_bone_global_rest(sk.find_bone(key)).origin
static func frame(forward,across):
	var x=forward.normalized()
	var z=x.cross(across).normalized()
	return Basis(x,z.cross(x),z)
static func pose(sk,solver,gun,side,primary,id,offset=Vector3.ZERO):
	var key=side+"Hand"
	var hand=sk.find_bone(key)
	var origin=point(sk,key)
	var source=frame(point(sk,key+"Middle1")-origin,point(sk,key+"Index1")-point(sk,key+"Pinky1"))
	var pistol=id==0
	var shift=PRIMARY[mini(id,2)] if primary else SUPPORT[id]
	var forward=Vector3(-.45,-.13,-1) if primary else (Vector3(.46,-.08,-1) if pistol else Vector3(.85,.05,-.58))
	var across=Vector3.UP if primary or pistol else Vector3(-.58,0,-.85)
	if (side=="Left")==primary:
		shift.x*=-1
		forward.x*=-1
		across.x*=-1
	var local=sk.global_transform.affine_inverse()*gun.global_transform
	var desired=local.basis.orthonormalized()*frame(forward,across)*source.inverse()
	var target=local*(shift+offset)
	solver.arm(sk,side,Transform3D(desired,target))
	var inward=Vector3.LEFT if primary else (Vector3.RIGHT if pistol else Vector3.UP)
	if (side=="Left")==primary:inward.x*=-1
	# Distribute roll along the forearm without moving the wrist endpoint.
	var lower=sk.find_bone(side+"LowerArm")
	var fore=sk.get_bone_global_pose(lower)
	var wrist=sk.get_bone_global_pose(hand)
	var ray=(wrist.origin-fore.origin).normalized()
	var delta=(desired*fore.basis.inverse()).get_rotation_quaternion()
	if delta.w<0:delta=-delta
	var angle=2.*atan2(Vector3(delta.x,delta.y,delta.z).dot(ray),delta.w)
	fore.basis=Basis(ray,clampf(angle*.68,-1.35,1.35))*fore.basis
	sk.set_bone_global_pose(lower,fore)
	sk.set_bone_global_pose(hand,wrist)
	var axis=(desired.inverse()*local.basis.orthonormalized()*(forward.cross(inward))).normalized()
	for digit in ["Index","Middle","Ring","Pinky","Thumb"]:
		var curl=[.75,.98,.52] if primary else [.58,.87,.48]
		if digit=="Index" and primary:curl=[.15,.37,.38]
		if not primary and pistol:curl=[.88,1.03,.55]
		if digit=="Thumb":curl=[.38,.42,.24]
		for i in 3:
			var b=sk.find_bone(key+digit+str(i+1))
			if b>=0:sk.set_bone_pose_rotation(b,Quaternion(-axis if digit=="Thumb" else axis,curl[i]))

		if primary and digit=="Index" and id<3:
			var trigger=[Vector3(.006,-.035,-.087),Vector3(.006,-.066,-.091),Vector3(.008,-.06,-.085)][id]
			if side=="Left":trigger.x*=-1
			fit_index(sk,key,local*(trigger+offset))

static func fit_index(sk,key,goal):
	var tip=sk.find_bone(key+"Index4")
	for iteration in 3:
		for n in [3,2,1]:
			var joint=sk.find_bone(key+"Index"+str(n))
			var pose=sk.get_bone_global_pose(joint)
			var ray=sk.get_bone_global_pose(tip).origin-pose.origin
			var want=goal-pose.origin
			if ray.length()<.001 or want.length()<.001:continue
			var turn=Quaternion(ray.normalized(),want.normalized())
			var angle=turn.get_angle()
			if angle<.001:continue
			pose.basis=Basis(turn.get_axis(),minf(.16,angle))*pose.basis
			sk.set_bone_global_pose(joint,pose)
