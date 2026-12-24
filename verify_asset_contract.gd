extends SceneTree
# Run from an EMPTY Godot project or script directory after copying this file.
# godot --headless --script verify_asset_contract.gd -- weapon original.glb candidate.glb
const SOCKETS = ["Muzzle", "EjectPort", "LeftHandIK", "Magazine"]

func _initialize() -> void:
	call_deferred("run")

func import_glb(path: String) -> Node3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path, state) != OK:
		return null
	return doc.generate_scene(state) as Node3D

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 3 or args[0] not in ["weapon", "character"]:
		push_error("Usage: -- weapon|character <reference.glb> <candidate.glb>")
		quit(2)
		return
	var a := import_glb(args[1])
	var b := import_glb(args[2])
	if a == null or b == null:
		if a: a.free()
		if b: b.free()
		push_error("GLB import failed")
		quit(1)
		return
	root.add_child(a)
	root.add_child(b)
	var ok := check_weapon(a,b) if args[0] == "weapon" else check_character(a,b)
	a.free()
	b.free()
	print("ASSET_CONTRACT_OK" if ok else "ASSET_CONTRACT_FAILED")
	quit(0 if ok else 1)

func check_weapon(a: Node3D, b: Node3D) -> bool:
	var names := SOCKETS.duplicate()
	names.append("Slide" if a.find_child("Slide",true,false) else "Bolt")
	for name in names:
		var x := a.find_child(name,true,false) as Node3D
		var y := b.find_child(name,true,false) as Node3D
		if not x or not y:
			print("Missing node ",name)
			return false
		var error: float = x.global_position.distance_to(y.global_position)
		var rotation_ok := x.global_basis.orthonormalized().is_equal_approx(y.global_basis.orthonormalized())
		print(name," position error m=",error," rotation=",rotation_ok)
		if error > .001 or not rotation_ok:
			return false
	return true

func check_character(a: Node3D, b: Node3D) -> bool:
	var aa := a.find_children("*","Skeleton3D",true,false)
	var bb := b.find_children("*","Skeleton3D",true,false)
	if aa.size()!=1 or bb.size()!=1:
		print("Expected exactly one Skeleton3D per GLB")
		return false
	var sa := aa[0] as Skeleton3D
	var sb := bb[0] as Skeleton3D
	if sa.get_bone_count()!=17 or sb.get_bone_count()!=17:
		print("Wrong bone count")
		return false
	if not sa.global_transform.is_equal_approx(sb.global_transform):
		print("Skeleton global frame changed")
		return false
	for i in sa.get_bone_count():
		var name: String = sa.get_bone_name(i)
		var j: int = sb.find_bone(name)
		if j<0:
			print("Missing bone ",name)
			return false
		var p1: int = sa.get_bone_parent(i)
		var p2: int = sb.get_bone_parent(j)
		var same_parent: bool = (p1==-1 and p2==-1) or (p1>=0 and p2>=0 and sa.get_bone_name(p1)==sb.get_bone_name(p2))
		if not same_parent or not sa.get_bone_rest(i).is_equal_approx(sb.get_bone_rest(j)):
			print("Bone rest or hierarchy changed: ",name)
			return false
		print("BONE_OK ",name)
	return true

