extends MeshInstance3D

const MAIN := Color("60e6ff")
const PASSIVE := Color("a5a6b5")
const GEAR := Color("ffaa59")
const SOLE := Color("95ef81")
const GRIP := Color("ff70d7")
const MODES = ["Tắt", "Khớp", "Đồ và điểm tiếp xúc", "Chỉ hiện rig"]
var pose: SkeletonModifier3D
var mode := 0
var lines := ImmediateMesh.new()
var hidden_meshes: Array[Node3D] = []
var marker_labels: Array[Label3D] = []

func setup(source_pose: SkeletonModifier3D) -> void:
	pose = source_pose
	mesh = lines
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.no_depth_test = true
	material.render_priority = 100
	material_override = material
	visible = false
	for point: Dictionary in pose.markers:
		var caption := Label3D.new()
		caption.text = point.name
		caption.pixel_size = .0025
		caption.font_size = 22
		caption.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		caption.no_depth_test = true
		caption.modulate = marker_color(point.group)
		caption.visible = false
		add_child(caption)
		marker_labels.append(caption)
	pose.modification_processed.connect(redraw)

func advance() -> void:
	for model in hidden_meshes:
		if is_instance_valid(model):model.show()
	hidden_meshes.clear()
	mode = (mode+1)%MODES.size()
	if mode==3:
		for model in pose.shell.find_children("*","MeshInstance3D",true,false):
			if model.visible:
				hidden_meshes.append(model)
				model.hide()
	visible = mode!=0
	redraw()

func marker_color(group: String) -> Color:
	match group:
		"sole":return SOLE
		"hand":return GRIP
		_:return GEAR

func redraw() -> void:
	lines.clear_surfaces()
	var show_markers := is_visible_in_tree() and mode==2
	for label in marker_labels:label.visible=show_markers
	if not is_visible_in_tree() or not is_instance_valid(pose):return
	var rig: Skeleton3D = pose.target
	lines.surface_begin(Mesh.PRIMITIVE_LINES)
	if mode!=2:
		var mapped: Array = pose.target_bones.values()
		for bone in rig.get_bone_count():
			var parent := rig.get_bone_parent(bone)
			var point := rig.to_global(rig.get_bone_global_pose(bone).origin)
			var active_joint := bone in mapped
			if parent>=0 and (mode==3 or rig.get_bone_parent(parent)>=0):
				var base := rig.to_global(rig.get_bone_global_pose(parent).origin)
				if point.distance_squared_to(base)>.000001:
					segment(base,point,MAIN if active_joint else PASSIVE)
			if active_joint:cross(point,.012,MAIN)
	else:
		var camera := get_viewport().get_camera_3d()
		var right := camera.global_basis.x.normalized() if camera else Vector3.RIGHT
		var center: Vector3 = pose.bone_point("Hips")
		var top: float = pose.bone_point("Head").y+.14
		for i in pose.markers.size():
			var marker: Dictionary = pose.markers[i]
			var point: Vector3 = pose.marker_point(marker)
			var color := marker_color(marker.group)
			cross(point,.018,color)
			var edge := -1.0 if i%2==0 else 1.0
			var caption := center+right*edge*.78
			caption.y=top-.23*floorf(i/2.0)
			var leader := caption-right*edge*.22
			segment(point,leader,color)
			marker_labels[i].global_position=caption
		if is_instance_valid(pose.gun) and pose.gun.visible:
			cross(pose.grip_point(true),.022,Color.YELLOW)
			cross(pose.grip_point(false),.022,Color.YELLOW)
	lines.surface_end()

func cross(p: Vector3, radius: float, color: Color) -> void:
	for axis in [Vector3.RIGHT,Vector3.UP,Vector3.BACK]:
		segment(p-axis*radius,p+axis*radius,color)

func segment(a: Vector3, b: Vector3, color: Color) -> void:
	lines.surface_set_color(color)
	lines.surface_add_vertex(to_local(a))
	lines.surface_set_color(color)
	lines.surface_add_vertex(to_local(b))
