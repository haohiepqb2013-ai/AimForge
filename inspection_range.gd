extends RefCounted

const Assets = preload("res://visual_assets.gd")
const Geometry = preload("res://combat.gd")
const GunRig = preload("res://weapon_rig.gd")
const WeaponIK = preload("res://character_weapon_ik.gd")
const SketchfabPreview = preload("res://sketchfab_preview.gd")
const RigOverlay = preload("res://inspection_rig_overlay.gd")
const FOOT_BONES = ["LeftToeBase", "RightToeBase"]
const VIEW_NAMES = ["Góc qua vai", "Góc trước", "Góc nhìn thứ nhất"]
const MAX_TARGETS = 5
const TARGET_SPACING = 2.1
const ZONES = ["đầu", "thân", "tay phải", "tay trái", "chân phải", "chân trái"]

var game
var camera: Camera3D
var player: Node3D
var animation: AnimationPlayer
var skeleton: Skeleton3D
var weapon_ik: SkeletonModifier3D
var gun
var muzzle_flash: Node3D
var rest_toe_height := 0.0
var ground_offset := 0.0
var targets: Array[Node3D] = []
var target_skeletons: Array[Skeleton3D] = []
var view := 0
var motion := "idle"
var feedback := ""
var feedback_time := 0.0
var preview: Control
var rig_overlay: MeshInstance3D
var rig_feedback: Label

func _init(host):
	game = host

func make_actor() -> Node3D:
	var model = Assets.character(game.visual("GLB skin"))
	if not model:return null
	var rigs: Array[Node] = model.find_children("*", "Skeleton3D", true, false)
	if rigs.is_empty() or rigs[0].get_bone_count() != 78 or not model.find_child("SWAT_Body", true, false):
		model.free()
		return null
	var rig: Skeleton3D = rigs[0]
	for old in model.find_children("*", "AnimationPlayer", true, false):
		old.active = false
	var clips = AnimationPlayer.new()
	model.add_child(clips)
	clips.add_animation_library("", Assets.clips(model.get_path_to(rig)))
	if clips.has_animation("idle"):
		clips.play("idle")
		clips.advance(0.0)
	model.set_meta("inspection_skeleton", rig)
	model.set_meta("inspection_animation", clips)
	game.arena.add_child(model)
	return model

func begin() -> void:
	player = make_actor()
	if player:
		animation = player.get_meta("inspection_animation")
		animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		skeleton = player.get_meta("inspection_skeleton")
		rest_toe_height = INF
		for name in FOOT_BONES:
			var toe := skeleton.find_bone(name)
			var rest_point := skeleton.to_global(skeleton.get_bone_global_rest(toe).origin)
			rest_toe_height = minf(rest_toe_height, player.to_local(rest_point).y)
		weapon_ik = WeaponIK.new()
		weapon_ik.character = self
		weapon_ik.align_wrist = true
		skeleton.add_child(weapon_ik)
		if player.has_meta("original_skin_pose"):
			var original = player.get_meta("original_skin_pose")
			skeleton.move_child(original,-1)
			if not original.markers.is_empty():
				rig_overlay = RigOverlay.new()
				player.add_child(rig_overlay)
				rig_overlay.setup(original)
	camera = Camera3D.new()
	camera.environment = game.cam.environment
	camera.far = game.cam.far
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	game.arena.add_child(camera)
	camera.make_current()
	game.panel(12, 85, 820, 38, Color(0.03, 0.06, 0.1, .85)).z_index = 2
	game.label("F3 Xem mẫu Sketchfab    •    F4 Đổi góc    •    F6 Thêm địch    •    F5 Xóa địch    •    Esc Thoát", 20, 92, 17).z_index = 3
	if rig_overlay:
		game.panel(12, 127, 820, 35, Color(.03,.06,.10,.85)).z_index=2
		rig_feedback=game.label("",20,133,16)
		rig_feedback.z_index=3
	preview = SketchfabPreview.new()
	game.ui.add_child(preview)
	add_target()
	update(0.0)

func add_target() -> void:
	if targets.size() >= MAX_TARGETS:return
	var model = make_actor()
	if not model:
		feedback = "Cần tài nguyên SWAT NativeRig 78 xương"
		feedback_time = 3.0
		return
	var slots := [0, -1, 1, -2, 2]
	model.position = Vector3(slots[targets.size()] * TARGET_SPACING, 0.0, -8.0)
	targets.append(model)
	target_skeletons.append(model.get_meta("inspection_skeleton"))

func clear_targets() -> void:
	for model in targets:model.queue_free()
	targets.clear()
	target_skeletons.clear()

func handle(code: int) -> bool:
	if code == KEY_F3:
		game.actions.clear()
		game.locked.clear()
		preview.next_model()
		return true
	if preview_open():
		if code in [KEY_ESCAPE, KEY_F4]:preview.close_preview()
		return true
	match code:
		KEY_F2:
			if not rig_overlay:return false
			if view==2:
				view=1
				game.reticle.queue_redraw()
			rig_overlay.advance()
		KEY_F4:
			view = (view + 1) % VIEW_NAMES.size()
			game.reticle.queue_redraw()
		KEY_F5: clear_targets()
		KEY_F6: add_target()
		_: return false
	return true

func preview_open() -> bool:
	return is_instance_valid(preview) and preview.visible

func trace(dir: Vector3) -> Vector2:
	var closest := INF
	var zone := -1
	for skeleton in target_skeletons:
		for part in Geometry.rig_volumes(skeleton):
			var distance = Geometry.capsule(game.cam.global_position, dir, part[1], part[2], part[3])
			if distance < closest:
				closest = distance
				zone = part[0]
	return Vector2(zone, closest)

func record_hit() -> bool:
	var forward: Vector3 = -game.cam.global_basis.z
	var hit := Vector2(-1, INF)
	var directions: Array = game.gear.pattern(forward) if game.active_weapon == 5 else [forward]
	for direction in directions:
		var result := trace(direction)
		if result.y < hit.y:hit = result
	feedback = "Trúng %s" % ZONES[int(hit.x)] if hit.x >= 0.0 else "Trượt"
	feedback_time = 1.4
	return hit.x >= 0.0

func ground_player(dt: float) -> void:
	var desired := 0.0
	if game.jump_y <= .01:
		var lowest := INF
		for name in FOOT_BONES:
			var toe := skeleton.find_bone(name)
			var point := skeleton.to_global(skeleton.get_bone_global_pose(toe).origin)
			lowest = minf(lowest, player.to_local(point).y)
		desired = clampf(rest_toe_height - lowest, -.65, .24)
	ground_offset = move_toward(ground_offset, desired, dt * 4.5)
	player.position.y += ground_offset if game.jump_y <= .01 else 0.0

func pose_gun(aim: Vector3, flat_forward: Vector3, right: Vector3) -> void:
	var id: int = game.active_weapon
	if not is_instance_valid(gun) or gun.gun != id:
		if is_instance_valid(gun):gun.free()
		gun = GunRig.mount(player, id)
		muzzle_flash = null
		if gun:
			muzzle_flash = game.art(gun, "flash")
	weapon_ik.active = is_instance_valid(gun) and view != 2
	if not gun:return
	var shoulder := Geometry.rig_point(skeleton, "RightUpperArm")
	var direction := flat_forward.lerp(aim, .85 if game.zoomed else .6).normalized()
	var age: float = game.fx_age
	var recoil := maxf(0.0, 1.0 - age / .11)
	var reload := sin(PI * clampf(game.gear.loading / game.gear.SECS[id], 0.0, 1.0))
	gun.global_position = shoulder - right * .09 + flat_forward * (.24 - .027 * recoil)
	gun.global_position.y -= .17 + .09 * reload
	gun.look_at(gun.global_position + direction)
	gun.rotate_object_local(Vector3.FORWARD, .26 * reload)
	gun.pose(age, game.gear.loading, game.opt("Flash"))
	if player.has_meta("original_skin_pose"):
		var original = player.get_meta("original_skin_pose")
		original.gun=gun
		if not original.markers.is_empty():
			original.use_inspection_gun_frame=true
			original.inspection_gun_frame=gun.global_transform
	muzzle_flash.position = gun.socket()
	muzzle_flash.visible = game.opt("Flash") and age < .034

func update(dt: float) -> void:
	var eye: Vector3 = game.cam.global_position
	var aim: Vector3 = -game.cam.global_basis.z
	var flat_forward := Vector3.FORWARD.rotated(Vector3.UP, game.cam.rotation.y)
	var right := flat_forward.cross(Vector3.UP)
	if player:
		player.position = game.base_pos + Vector3.UP * game.jump_y
		player.rotation.y = game.cam.rotation.y + PI
		var local_speed := Vector2(game.velocity.x, game.velocity.z).length()
		var low: bool = game.crouch > .3
		var next := "idle"
		if game.travel.remaining > 0.0:next = "slide"
		elif game.jump_y > .01:next = "jump" if game.vy > 0.0 else "fall"
		elif game.gear.loading > 0.0 and local_speed < .2:next = "reload"
		elif local_speed > .15:
			if not low and game.held(14):next = "run"
			else:
				var movement: Vector3 = game.velocity
				var angle := atan2(movement.dot(right), movement.dot(flat_forward))
				next = ("low" if low else "walk") + str(posmod(roundi(angle / (PI / 4.0)), 8))
		elif low:next = "crouch"
		if not animation.has_animation(next):next = "idle"
		if motion != next:
			motion = next
			animation.play(next, .12)
		var walking := next.begins_with("walk") or next.begins_with("low") or next == "run"
		var reference := 5.05 if next == "run" else (1.05 if low else 2.1)
		animation.speed_scale = clampf(local_speed / reference, .3, 1.5) if walking else 1.0
		animation.advance(dt)
		ground_player(dt)
		if player.has_meta("original_skin_pose"):
			var is_low_walk := next.begins_with("low")
			var original = player.get_meta("original_skin_pose")
			original.update_crouch(dt,next=="crouch" or is_low_walk,is_low_walk)
			var stationary := next in ["idle","crouch","reload"]
			original.inspection_ground=game.base_pos.y if game.jump_y<=.01 and (stationary or is_low_walk) else INF
			original.inspection_plant_both=stationary
		player.visible = view != 2
		pose_gun(aim, flat_forward, right)
	camera.fov = game.hip_fov()
	if view == 2:
		if not game.cam.current:game.cam.make_current()
	elif view == 1:
		if not camera.current:camera.make_current()
		# Inspect body proportions from near torso height in both stances.
		var focus: Vector3 = game.base_pos+Vector3.UP*(game.jump_y+1.0-.38*clampf(game.crouch/.62,0.,1.))
		camera.global_position = focus+flat_forward*3.2+right*.55+Vector3.UP*.15
		camera.look_at(focus)
	else:
		if not camera.current:camera.make_current()
		camera.global_position = eye - flat_forward * 3.0 + right * .82 + Vector3.UP * .62
		camera.look_at(eye + aim * 16.0)
	if view != 2:game.weapon.visible = false
	game.reticle.visible = view != 1
	game.reticle.position = Vector2(640, 360)
	if view == 0:
		var hit := trace(aim)
		var depth := hit.y if is_finite(hit.y) else 16.0
		game.reticle.position = camera.unproject_position(eye + aim * depth)
	feedback_time = maxf(0.0, feedback_time - dt)
	var status: String = feedback if feedback_time > 0.0 else VIEW_NAMES[view]
	game.hud.text = "KIỂM TRA    •    %d/%d địch    •    %s" % [targets.size(), MAX_TARGETS, status]
	if rig_feedback:
		var stance := "Đi ngồi" if motion.begins_with("low") else ("Ngồi" if motion=="crouch" else "Đứng" if motion=="idle" else motion)
		var legend := "  •  Cam: đồ / lục: đế / hồng: tay / vàng: điểm cầm" if rig_overlay.mode==2 else ""
		var skin: String = game.VisualOptions.ITEMS["GLB skin"][2+game.visual("GLB skin")]
		rig_feedback.text="F2 %s: %s  •  %s%s" % [skin,RigOverlay.MODES[rig_overlay.mode],stance,legend]
