extends Control

const MODELS = [
	["9mm Pistol", 0],
	["Colt M4A1 Carbine", 2],
	["Mossberg 590 Mariner", 5],
]
const Assets = preload("res://visual_assets.gd")

var panel_title: Label
var viewer: SubViewport
var camera: Camera3D
var pivot: Node3D
var active_model: Node3D
var index := -1
var request := 0
var loading := false

func _ready() -> void:
	z_index = 20
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var container := SubViewportContainer.new()
	add_child(container)
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	container.stretch = true
	viewer = SubViewport.new()
	viewer.own_world_3d = true
	container.add_child(viewer)
	camera = Camera3D.new()
	camera.fov = 42.0
	viewer.add_child(camera)
	camera.make_current()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("151e29")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("dce8f2")
	environment.ambient_light_energy = .8
	camera.environment = environment
	var lamp := DirectionalLight3D.new()
	lamp.rotation_degrees = Vector3(-40.0, -30.0, 0.0)
	lamp.light_energy = 1.2
	viewer.add_child(lamp)
	pivot = Node3D.new()
	viewer.add_child(pivot)
	panel_title = Label.new()
	panel_title.position = Vector2(28.0, 24.0)
	panel_title.add_theme_font_size_override("font_size", 26)
	add_child(panel_title)
	var help := Label.new()
	help.position = Vector2(28.0, 64.0)
	help.text = "F3 Mẫu kế tiếp    •    F4 hoặc Esc Quay lại khu Kiểm tra"
	add_child(help)
	visible = false

func next_model() -> void:
	if loading:return
	visible = true
	viewer.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	index = (index + 1) % MODELS.size()
	var spec: Array = MODELS[index]
	panel_title.text = "Đang mở %s…" % spec[0]
	loading = true
	request += 1
	var ticket := request
	if is_instance_valid(active_model):
		active_model.free()
		active_model = null
	# Let the title draw before instantiating the model.
	await get_tree().process_frame
	await get_tree().process_frame
	if ticket != request:return
	active_model = Assets.instance("weapons/sketchfab/%d" % spec[1])
	if active_model:
		pivot.rotation = Vector3.ZERO
		pivot.add_child(active_model)
		var bounds := bounds_of(active_model)
		active_model.position -= bounds.get_center()
		var radius := maxf(.05, bounds.size.length() * .5)
		var direction := Vector3(.18, .29, 1.0) if bounds.size.x > bounds.size.z else Vector3(1.0, .29, .18)
		camera.near = maxf(.001, radius * .015)
		camera.far = maxf(20.0, radius * 12.0)
		camera.position = direction.normalized() * radius * 3.5
		camera.look_at(Vector3.ZERO)
		panel_title.text = "%s    •    %d/%d" % [spec[0], index + 1, MODELS.size()]
	else:
		panel_title.text = "Không mở được %s" % spec[0]
	loading = false

func bounds_of(model: Node3D) -> AABB:
	var bounds := AABB()
	var have_mesh := false
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if not mesh.mesh:continue
		var surface_bounds := (pivot.global_transform.affine_inverse() * mesh.global_transform) * mesh.get_aabb()
		bounds = bounds.merge(surface_bounds) if have_mesh else surface_bounds
		have_mesh = true
	return bounds

func close_preview() -> void:
	request += 1
	loading = false
	visible = false
	viewer.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if is_instance_valid(active_model):
		active_model.free()
		active_model = null
	index = -1

func _process(dt: float) -> void:
	if visible and is_instance_valid(active_model):pivot.rotate_y(dt * .32)
