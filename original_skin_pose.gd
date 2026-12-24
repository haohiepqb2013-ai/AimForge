extends SkeletonModifier3D
## Copies motion onto the selected model's own skeleton without replacing its bind pose.

const LIMB_DIRECTIONS = {
	"UpperArm":"LowerArm", "LowerArm":"Hand", "Hand":"HandMiddle2",
	"UpperLeg":"LowerLeg", "LowerLeg":"Foot", "Foot":"ToeBase",
}
const SIDES = ["Left", "Right"]
const NativeGrip = preload("res://native_grip.gd")
var target: Skeleton3D
var target_bones := {}
var bindings: Array[Dictionary] = []
var shell: Node3D
var floor_at_rest := 0.0
var floor_offset := 0.0
var feet: Array[String] = []
var gun: Node3D
var support_hand := true
var primary_left := false
var crouch_relaxation := 0.0
var crouch_plant := 0.0
const CROUCH_RELAXATION := .30

func update_crouch(delta: float, crouching: bool, walking: bool) -> void:
	var relaxed := (.20 if walking else CROUCH_RELAXATION) if crouching else 0.0
	var planted := 1.0 if crouching and not walking else 0.0
	crouch_relaxation = move_toward(crouch_relaxation, relaxed, delta * 3.5)
	crouch_plant = move_toward(crouch_plant, planted, delta * 7.0)

func _process_modification() -> void:
	copy_pose()

func _process_modification_with_delta(_delta: float) -> void:
	copy_pose()

func setup(source: Skeleton3D, skin_shell: Node3D, rig: Skeleton3D, aliases: Dictionary) -> bool:
	target = rig
	shell = skin_shell
	for bone in target.get_bone_count():
		var label: String = aliases.get(str(target.get_bone_name(bone)), "")
		if not label.is_empty() and not target_bones.has(label):
			target_bones[label] = bone
	for key in ["Hips","Head","Neck","Chest","LeftUpperLeg","RightUpperLeg","LeftLowerLeg","RightLowerLeg","LeftUpperArm","RightUpperArm","LeftLowerArm","RightLowerArm","LeftHand","RightHand","LeftFoot","RightFoot"]:
		if not target_bones.has(key):return false
	for side in ["Left","Right"]:
		feet.append(side + ("ToeBase" if target_bones.has(side+"ToeBase") else "Foot"))
	var skin_space := target.global_basis.orthonormalized().inverse() * source.global_basis.orthonormalized()
	for label: String in target_bones:
		var native := source.find_bone(label)
		if native < 0:continue
		var bone: int = target_bones[label]
		var target_rest := target.get_bone_global_rest(bone)
		var native_rest := source.get_bone_global_rest(native)
		var alignment := Basis.IDENTITY
		for side in ["Left","Right"]:
			if not label.begins_with(side):continue
			var limb := label.trim_prefix(side)
			var child: String = side + str(LIMB_DIRECTIONS.get(limb, ""))
			var native_child := source.find_bone(child)
			if not target_bones.has(child) or native_child < 0:continue
			var original_direction := target.get_bone_global_rest(target_bones[child]).origin - target_rest.origin
			var native_direction := source.get_bone_global_rest(native_child).origin - native_rest.origin
			if minf(original_direction.length_squared(), native_direction.length_squared()) > .000001:
				alignment = Basis(Quaternion(original_direction.normalized(), (skin_space * native_direction).normalized()))
		bindings.append({
			"target":bone, "native":native, "rest_inverse":native_rest.basis.orthonormalized().inverse(),
			"rest_basis":alignment * target_rest.basis.orthonormalized()
		})
	bindings.sort_custom(func(a,b):return a.target<b.target)
	floor_at_rest = foot_height(true)
	source.add_child(self)
	return true

func foot_height(rest := false) -> float:
	var lowest := INF
	for label in feet:
		var bone: int = target_bones[label]
		var pose := target.get_bone_global_rest(bone) if rest else target.get_bone_global_pose(bone)
		var carrier: Node3D = shell.get_parent()
		lowest = minf(lowest, carrier.to_local(target.to_global(pose.origin)).y-shell.position.y)
	return lowest

func copy_pose() -> void:
	var driver := get_skeleton()
	if not is_instance_valid(driver) or not is_instance_valid(target) or not shell.is_visible_in_tree():return
	var skin_space := target.global_basis.orthonormalized().inverse() * driver.global_basis.orthonormalized()
	var native_space := skin_space.inverse()
	for binding in bindings:
		var bone: int = binding.target
		var native_pose := driver.get_bone_global_pose(binding.native).basis.orthonormalized()
		var desired: Basis = skin_space * native_pose * binding.rest_inverse * native_space * binding.rest_basis
		var label: String = driver.get_bone_name(binding.native)
		if label.ends_with("UpperLeg") or label.ends_with("LowerLeg"):
			desired = desired.slerp(binding.rest_basis, crouch_relaxation)
		elif label.ends_with("Foot") or label.ends_with("ToeBase"):
			desired = desired.slerp(target.get_bone_global_rest(bone).basis.orthonormalized(), crouch_plant)
		var parent := target.get_bone_parent(bone)
		if parent >= 0:
			desired = target.get_bone_global_pose(parent).basis.orthonormalized().inverse() * desired
		target.set_bone_pose_rotation(bone, desired.orthonormalized().get_rotation_quaternion())
	var driver_rest := INF
	var driver_feet := INF
	for side in ["Left","Right"]:
		var toe := driver.find_bone(side+"ToeBase")
		driver_rest=minf(driver_rest,driver.get_bone_global_rest(toe).origin.y)
		driver_feet=minf(driver_feet,driver.get_bone_global_pose(toe).origin.y)
	var next_offset := clampf(driver_feet-driver_rest+floor_at_rest-foot_height(), -.35, .6)
	shell.position.y += next_offset - floor_offset
	floor_offset = next_offset
	if crouch_plant > .001:
		plant_crouch_feet()
	if is_instance_valid(gun) and gun.visible:
		var primary := "Left" if primary_left else "Right"
		var support := "Right" if primary_left else "Left"
		solve_hand(primary,true)
		if support_hand:solve_hand(support,false)

func solve_hand(side: String, primary: bool) -> void:
	var upper: int = target_bones[side+"UpperArm"]
	var lower: int = target_bones[side+"LowerArm"]
	var hand: int = target_bones[side+"Hand"]
	var frame := target.global_transform.affine_inverse()*gun.global_transform
	var id: int = gun.get("gun")
	var grip: Vector3 = NativeGrip.PRIMARY[mini(id,2)] if primary else NativeGrip.SUPPORT[id]
	if primary_left:grip.x*=-1
	var down := target.global_basis.inverse()*Vector3.DOWN
	solve_chain(upper,lower,hand,frame*grip,down)

func plant_crouch_feet() -> void:
	var lowest := minf(bone_point(feet[0]).y,bone_point(feet[1]).y)
	var carrier := shell.get_parent() as Node3D
	var forward := target.global_basis.inverse()*carrier.global_basis.z.normalized()
	for i in SIDES.size():
		var side: String = SIDES[i]
		var upper: int = target_bones[side+"UpperLeg"]
		var lower: int = target_bones[side+"LowerLeg"]
		var ankle: int = target_bones[side+"Foot"]
		var ankle_pose := target.get_bone_global_pose(ankle)
		var point := bone_point(feet[i])
		var drop := (point.y-lowest)*crouch_plant
		if drop<.001:continue
		var goal := target.to_local(target.to_global(ankle_pose.origin)-Vector3.UP*drop)
		solve_chain(upper,lower,ankle,goal,forward)
		set_global_orientation(ankle,ankle_pose.basis)

func solve_chain(upper: int, lower: int, end: int, goal: Vector3, pole: Vector3) -> void:
	var shoulder := target.get_bone_global_pose(upper).origin
	var elbow := target.get_bone_global_pose(lower).origin
	var wrist := target.get_bone_global_pose(end).origin
	var reach := goal-shoulder
	var upper_length := shoulder.distance_to(elbow)
	var lower_length := elbow.distance_to(wrist)
	if minf(upper_length,lower_length)<.001 or reach.length_squared()<.000001:return
	var direction := reach.normalized()
	var distance := clampf(reach.length(),absf(upper_length-lower_length)+.0001,upper_length+lower_length-.0001)
	var along := (upper_length*upper_length-lower_length*lower_length+distance*distance)/(2.*distance)
	var sideways := elbow-shoulder
	sideways -= direction*sideways.dot(direction)
	if sideways.length_squared()<.000001:
		sideways=pole-direction*pole.dot(direction)
	if sideways.length_squared()<.000001:return
	var wanted_elbow := shoulder+direction*along+sideways.normalized()*sqrt(maxf(0.,upper_length*upper_length-along*along))
	rotate_bone(upper,elbow-shoulder,wanted_elbow-shoulder)
	var moved_elbow := target.get_bone_global_pose(lower).origin
	var moved_wrist := target.get_bone_global_pose(end).origin
	rotate_bone(lower,moved_wrist-moved_elbow,shoulder+direction*distance-moved_elbow)

func rotate_bone(bone: int, previous: Vector3, desired: Vector3) -> void:
	if minf(previous.length_squared(),desired.length_squared())<.000001:return
	var pose := target.get_bone_global_pose(bone)
	set_global_orientation(bone,Basis(Quaternion(previous.normalized(),desired.normalized()))*pose.basis)

func set_global_orientation(bone: int, basis: Basis) -> void:
	var parent := target.get_bone_parent(bone)
	if parent>=0:basis=target.get_bone_global_pose(parent).basis.inverse()*basis
	target.set_bone_pose_rotation(bone,basis.orthonormalized().get_rotation_quaternion())

func bone_point(label: String) -> Vector3:
	if not target_bones.has(label):label=label.replace("ToeBase","Foot")
	var bone: int = target_bones[label]
	return target.to_global(target.get_bone_global_pose(bone).origin)
