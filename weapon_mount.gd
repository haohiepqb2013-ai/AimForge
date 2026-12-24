extends BoneAttachment3D
# Attach a visual model to a humanoid rig. Optional authoritative visual anchor:
# for AimForge this is the existing gun_holder, after its procedural pose.
const Solver = preload("res://support_hand_ik.gd")
static var packed_cache: Dictionary = {}
var model: Node3D
var modifier: SkeletonModifier3D
var muzzle: Node3D
var eject_port: Node3D
var left_ik: Node3D
var anchor: Node3D
var anchor_required: bool = false
var hand_to_weapon := Transform3D.IDENTITY
var right_grip_frame := Transform3D.IDENTITY
var left_grip_frame := Transform3D.IDENTITY
var support_frame := Transform3D.IDENTITY
var left_primary: bool = false
var use_calibrated_grip: bool = false

static func cached(path: String) -> PackedScene:
	if path.begins_with("res://art/") and path.ends_with(".glb"):
		return preload("res://visual_assets.gd").scene(path.trim_prefix("res://art/").trim_suffix(".glb"))
	if packed_cache.has(path):
		return packed_cache[path]
	var result: PackedScene
	if ResourceLoader.exists(path, "PackedScene"):
		result = ResourceLoader.load(path, "PackedScene") as PackedScene
	elif FileAccess.file_exists(path) and path.get_extension().to_lower() == "glb":
		# Loose-file portable build.
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(path, state) == OK:
			var imported: Node = doc.generate_scene(state)
			if imported:
				var candidate := PackedScene.new()
				if candidate.pack(imported) == OK:
					result = candidate
				imported.free()
	packed_cache[path] = result
	return result

# Returns null for missing/incompatible assets; caller keeps its old weapon.
static func attach(sk: Skeleton3D, path: String, aim_anchor: Node3D = null,
		align: Transform3D = Transform3D.IDENTITY) -> BoneAttachment3D:
	if not is_instance_valid(sk) or not sk.is_inside_tree():
		return null
	for bone in ["RightUpperArm", "RightLowerArm", "RightHand",
				"LeftUpperArm", "LeftLowerArm", "LeftHand"]:
		if sk.find_bone(bone) < 0:
			return null
	var resource: PackedScene = cached(path)
	if resource == null:
		return null
	var node: Node = resource.instantiate()
	if not node is Node3D:
		node.free()
		return null
	var root := node as Node3D
	var socket: Node3D = root.find_child("Muzzle", true, false) as Node3D
	var port: Node3D = root.find_child("EjectPort", true, false) as Node3D
	var support: Node3D = root.find_child("LeftHandIK", true, false) as Node3D
	if socket == null or port == null or support == null:
		root.free()
		return null
	var item = new()
	item.anchor = aim_anchor
	item.anchor_required = is_instance_valid(aim_anchor)
	item.hand_to_weapon = align
	item.bone_name = "RightHand"
	sk.add_child(item)
	item.model = root
	item.add_child(root)
	item.muzzle = socket
	item.eject_port = port
	item.left_ik = support
	item.support_frame = item.relative_to_model(support)
	var right: Node3D = root.find_child("RightGrip", true, false) as Node3D
	var left: Node3D = root.find_child("LeftGrip", true, false) as Node3D
	if right:
		item.right_grip_frame = item.relative_to_model(right)
		item.use_calibrated_grip = true
	if left:
		item.left_grip_frame = item.relative_to_model(left)
	else:
		item.left_grip_frame = item.right_grip_frame
	item.update_mount()
	item.modifier = Solver.new()
	item.modifier.mount = item
	sk.add_child(item.modifier)
	item.sync_anchor()
	return item

func relative_to_model(marker: Node3D) -> Transform3D:
	return model.global_transform.affine_inverse() * marker.global_transform

func uses_anchor() -> bool:
	return is_instance_valid(anchor)

func ready_for_ik() -> bool:
	return is_instance_valid(model) and is_instance_valid(left_ik) and is_visible_in_tree() and (not anchor_required or (uses_anchor() and anchor.is_visible_in_tree()))

func primary_grip(is_left: bool) -> Transform3D:
	return left_grip_frame if is_left else right_grip_frame

func support_grip() -> Transform3D:
	# Read live marker in case an animation moves the foregrip.
	return relative_to_model(left_ik)

func update_mount() -> void:
	bone_name = "LeftHand" if left_primary else "RightHand"
	model.top_level = uses_anchor()
	if not uses_anchor():
		model.transform = primary_grip(left_primary).affine_inverse() if use_calibrated_grip else hand_to_weapon

func weapon_frame(sk: Skeleton3D) -> Transform3D:
	if uses_anchor():
		return anchor.global_transform
	var index: int = sk.find_bone(bone_name)
	return sk.global_transform * sk.get_bone_global_pose(index) * model.transform

func sync_anchor() -> void:
	if not is_instance_valid(model):
		return
	if anchor_required and not uses_anchor():
		model.visible = false
		return
	if uses_anchor():
		model.global_transform = anchor.global_transform
		model.visible = anchor.is_visible_in_tree()

func _process(_dt: float) -> void:
	sync_anchor()

# Call AFTER gameplay has resolved the drop/reload/hand-over state.
# use_primary_ik=false allows the original wounded-arm animation to play.
func set_pose_state(use_left: bool, use_primary_ik: bool, use_support_ik: bool) -> void:
	if use_left != left_primary:
		left_primary = use_left
		update_mount()
	if is_instance_valid(modifier):
		modifier.primary_left = use_left
		modifier.primary_enabled = use_primary_ik
		modifier.support_enabled = use_support_ik and not use_left
		modifier.active = (use_primary_ik and uses_anchor()) or modifier.support_enabled
	sync_anchor()

func unmount() -> void:
	if is_instance_valid(modifier):
		modifier.queue_free()
	queue_free()

func _exit_tree() -> void:
	if is_instance_valid(modifier) and not modifier.is_queued_for_deletion():
		modifier.active = false
		modifier.queue_free()

