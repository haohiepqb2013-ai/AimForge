extends Node3D
# First-person hands/forearms are triangle subsets of the *same* SWAT body.
# Keep skin, materials, vertex weights and skeleton; do not instantiate AFM visuals.
const Assets=preload("res://visual_assets.gd")
const Solver=preload("res://support_hand_ik.gd")
static var arm_meshes={}
static var cached_skin=-1
var model
var sk
var solver
var arm_nodes={}

static func create(parent, skin_id: int):
	var actor=Assets.character(skin_id)
	if not actor:return null
	var rigs=actor.find_children("*","Skeleton3D",true,false)
	var body=actor.find_child("SWAT_Body",true,false)
	if rigs.is_empty() or not body is MeshInstance3D or not body.skin:
		actor.free()
		return null
	var view=new()
	view.name="SWAT_ViewArms"
	view.model=actor
	view.sk=rigs[0]
	if cached_skin!=skin_id:
		arm_meshes.clear()
		cached_skin=skin_id
	if arm_meshes.is_empty():
		for side in ["Right","Left"]:
			var mesh=extract_arm(body,view.sk,side)
			if mesh.get_surface_count()>0:arm_meshes[side]=mesh
	if arm_meshes.size()!=2:
		actor.free()
		view.free()
		return null
	for node in actor.find_children("*","MeshInstance3D",true,false):node.visible=false
	for side in ["Right","Left"]:
		var node=MeshInstance3D.new()
		node.name=side+"SWATArm"
		body.get_parent().add_child(node)
		node.transform=body.transform
		node.mesh=arm_meshes[side]
		node.skin=body.skin
		node.skeleton=body.skeleton
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		view.arm_nodes[side]=node
	view.add_child(actor)
	actor.rotation.y=PI
	actor.position=Vector3(0,-1.61,.045)
	view.solver=Solver.new()
	view.solver.elbow_pole_right=Vector3(-.44,1.09,-.42)
	view.solver.elbow_pole_left=Vector3(.47,1.06,-.24)
	view.solver.active=false
	view.solver.align_wrist=true
	view.sk.add_child(view.solver)
	parent.add_child(view)
	return view

static func extract_arm(body, skeleton, side):
	var result=ArrayMesh.new()
	var arm_ids=[]
	for bind in body.skin.get_bind_count():
		var bone=body.skin.get_bind_bone(bind)
		if bone<0:
			bone=skeleton.find_bone(body.skin.get_bind_name(bind))
		if bone>=0 and (skeleton.get_bone_name(bone) in [side+"UpperArm",side+"LowerArm"] or str(skeleton.get_bone_name(bone)).begins_with(side+"Hand")):
			arm_ids.append(bind)
	for surface in body.mesh.get_surface_count():
		var arrays=body.mesh.surface_get_arrays(surface)
		var verts=arrays[Mesh.ARRAY_VERTEX]
		var bones=arrays[Mesh.ARRAY_BONES]
		var weights=arrays[Mesh.ARRAY_WEIGHTS]
		var indices=arrays[Mesh.ARRAY_INDEX]
		if verts.is_empty() or not bones or not weights:continue
		var stride=int(bones.size()/verts.size())
		var scores=PackedFloat32Array()
		scores.resize(verts.size())
		for v in verts.size():
			for k in stride:
				if bones[v*stride+k] in arm_ids:scores[v]+=weights[v*stride+k]
		var keep=PackedInt32Array()
		for i in range(0,indices.size(),3):
			var a=indices[i]
			var b=indices[i+1]
			var c=indices[i+2]
			# Include the sleeve seam where vertices blend from arm to torso.
			# Requiring a high average leaves holes at those material boundaries.
			if (scores[a]+scores[b]+scores[c])/3.>.32 and maxf(scores[a],maxf(scores[b],scores[c]))>.54:
				keep.append_array(PackedInt32Array([a,b,c]))
		if keep.is_empty():continue
		arrays[Mesh.ARRAY_INDEX]=keep
		var flags=body.mesh.surface_get_format(surface) if body.mesh is ArrayMesh else 0
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},flags)
		var material=body.mesh.surface_get_material(surface)
		if material is BaseMaterial3D:
			material=material.duplicate()
			material.cull_mode=BaseMaterial3D.CULL_DISABLED
		result.surface_set_material(result.get_surface_count()-1,material)
	return result

func drive(id,primary,support,gun):
	if not is_instance_valid(sk):return
	# Keep the old nodes as invisible pose/visibility anchors for reload and injury.
	for side in ["Right","Left"]:
		for part in ["UpperArm","LowerArm","Hand"]:
			sk.reset_bone_pose(sk.find_bone(side+part))
	sk.force_update_all_bone_transforms()
	var frame=gun if is_instance_valid(gun) else self
	preload("res://native_grip.gd").pose(sk,solver,frame,"Right",true,id,primary.position)
	if support.visible:
		preload("res://native_grip.gd").pose(sk,solver,frame,"Left",false,id,support.position)
	arm_nodes["Right"].visible=primary.visible
	arm_nodes["Left"].visible=support.visible
