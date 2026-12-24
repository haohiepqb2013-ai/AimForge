extends SkeletonModifier3D
# Two segment visual IK. Skeleton space only, no camera or combat body writes.
var mount: BoneAttachment3D
var primary_enabled: bool = true
var support_enabled: bool = true
var align_wrist: bool = false
var primary_left: bool = false
var elbow_pole_right := Vector3(-0.75, 0.86, 0.12)
var elbow_pole_left := Vector3(0.75, 0.86, 0.12)

func _process_modification() -> void:
	# 4.4 callback. Later Godot releases can enter through the delta callback.
	solve()

func _process_modification_with_delta(_delta: float) -> void:
	solve()

func solve() -> void:
	var sk := get_skeleton()
	if not is_instance_valid(mount) or not is_instance_valid(sk):
		return
	if not mount.ready_for_ik():
		return
	var model_root: Transform3D = mount.weapon_frame(sk)
	var primary: String = "Left" if primary_left else "Right"
	var support: String = "Right" if primary_left else "Left"
	if primary_enabled and mount.uses_anchor():
		var grip: Transform3D = mount.primary_grip(primary_left)
		arm(sk, primary, sk.global_transform.affine_inverse() * model_root * grip)
	# Backup pistol in the left hand is deliberately one-handed.
	if support_enabled and not primary_left:
		arm(sk, support, sk.global_transform.affine_inverse() * model_root * mount.support_grip())
	mount.sync_anchor()

func rotate_segment(sk: Skeleton3D, bone: int, before: Vector3, after: Vector3) -> void:
	if before.length_squared() < 1e-10 or after.length_squared() < 1e-10:
		return
	var pose: Transform3D = sk.get_bone_global_pose(bone)
	var turn := Basis(Quaternion(before.normalized(), after.normalized()))
	pose.basis = turn * pose.basis
	sk.set_bone_global_pose(bone, pose)

func arm(sk: Skeleton3D, side: String, target: Transform3D) -> void:
	var upper: int = sk.find_bone(side + "UpperArm")
	var lower: int = sk.find_bone(side + "LowerArm")
	var hand: int = sk.find_bone(side + "Hand")
	if mini(upper, mini(lower, hand)) < 0:
		return
	if sk.get_bone_parent(lower) != upper or sk.get_bone_parent(hand) != lower:
		return
	# Respect hidden/disabled limb poses. Use actual current measured lengths,
	# never change rest length or scale bones to cover an unreachable target.
	if sk.get_bone_pose_scale(upper).length() < 0.02:
		return
	var shoulder: Vector3 = sk.get_bone_global_pose(upper).origin
	var elbow: Vector3 = sk.get_bone_global_pose(lower).origin
	var wrist: Vector3 = sk.get_bone_global_pose(hand).origin
	var a: float = shoulder.distance_to(elbow)
	var b: float = elbow.distance_to(wrist)
	if minf(a, b) < 0.005:
		return
	var ray: Vector3 = target.origin - shoulder
	if ray.length_squared() < 1e-8:
		return
	var axis: Vector3 = ray.normalized()
	var reach: float = clampf(ray.length(), absf(a - b) + 0.001, a + b - 0.001)
	var goal: Vector3 = shoulder + axis * reach
	var pole: Vector3 = (elbow_pole_left if side == "Left" else elbow_pole_right) - shoulder
	pole -= axis * pole.dot(axis)
	if pole.length_squared() < 1e-8:
		pole = elbow - shoulder
		pole -= axis * pole.dot(axis)
	if pole.length_squared() < 1e-8:
		pole = axis.cross(Vector3.FORWARD if absf(axis.z) < 0.9 else Vector3.RIGHT)
	var along: float = (a * a + reach * reach - b * b) / (2.0 * reach)
	var bend: float = sqrt(maxf(0.0, a * a - along * along))
	var wanted_elbow: Vector3 = shoulder + axis * along + pole.normalized() * bend
	rotate_segment(sk, upper, elbow - shoulder, wanted_elbow - shoulder)
	var moved_elbow: Vector3 = sk.get_bone_global_pose(lower).origin
	var moved_wrist: Vector3 = sk.get_bone_global_pose(hand).origin
	rotate_segment(sk, lower, moved_wrist - moved_elbow, goal - moved_elbow)
	if align_wrist:
		var pose: Transform3D = sk.get_bone_global_pose(hand)
		pose.basis = target.basis.orthonormalized() * Basis.from_scale(pose.basis.get_scale())
		sk.set_bone_global_pose(hand, pose)

