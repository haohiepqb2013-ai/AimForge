extends RefCounted
# Shared by portable loose files and editor-imported resources. Cache misses too.
static var scenes={}
static var libraries={}
static var compressed_textures={}
const COMPRESSED_DIR="res://art/visual_bc7/"
const BC7_SOURCE={
	"characters/operator":"3ea4cedf85bdaf1ee08812010407fc40773041b7b6bdc14886a7ff7b63731881",
	"weapons/0":"abc2cfbb2bc37fb1d6b3d05dc14b24a7c57618c3b7260f53e349aa09d9defed3",
	"weapons/1":"6ed8b5e57e7ce4680a19ce16d3853c71e7641fd56c777e60a09cce2d6f80fa26",
	"weapons/2":"56279944cc56d460ba5c6f1bbca7aa724c196b51bf5c5634fb8242d289d565fd"
}
const LIVE_MODELS=["characters/operator","weapons/0","weapons/1","weapons/2"]
const SKETCHFAB_WEAPONS = ["weapons/0", "weapons/2", "weapons/5"]
const OriginalSkinPose = preload("res://original_skin_pose.gd")
const ORIGINAL_SKINS = "characters/original_skins/"
const RIG_PROFILES = [
	"black_division", "shturman", "umbrella", "velikan",
	"polish_soldier", "swat_operator", "swat_remastered", "swat_4k_remaster",
]
static var original_skin_maps: Array = []
static var rig_profiles := {}

static func rig_profile(skin_id: int) -> Dictionary:
	if skin_id<0 or skin_id>=RIG_PROFILES.size():return {}
	if not rig_profiles.has(skin_id):
		var path := "res://art/rig_profiles/%s.json" % RIG_PROFILES[skin_id]
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		rig_profiles[skin_id]=parsed if parsed is Dictionary else {}
	return rig_profiles[skin_id]

static func character(skin_id: int) -> Node3D:
	var driver: Node3D = instance("characters/operator")
	if driver:
		driver.ready.connect(attach_original_skin.bind(driver,skin_id),CONNECT_ONE_SHOT)
	return driver

static func original_skin_path(skin_id: int) -> String:
	var path := ORIGINAL_SKINS + str(skin_id)
	for key in scenes.keys():
		if str(key).begins_with(ORIGINAL_SKINS) and key!=path:scenes.erase(key)
	return path

static func attach_original_skin(driver: Node3D, skin_id: int) -> void:
	var key := original_skin_path(skin_id)
	if not FileAccess.file_exists("res://art/"+key+".glb"):return
	if original_skin_maps.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://art/"+ORIGINAL_SKINS+"bones.json"))
		if parsed is Array:original_skin_maps=parsed
	if skin_id<0 or skin_id>=original_skin_maps.size():return
	var native := driver.find_children("*","Skeleton3D",true,false)
	if native.is_empty():return
	var meshes := driver.find_children("*","MeshInstance3D",true,false)
	var source: Node3D = instance(key)
	if not source:return
	var rigs := source.find_children("*","Skeleton3D",true,false)
	if rigs.is_empty():
		source.free()
		return
	var shell := Node3D.new()
	shell.name="OriginalSkin"
	driver.add_child(shell)
	shell.add_child(source)
	var rig: Skeleton3D = rigs[0]
	var source_bones := {}
	var aliases: Dictionary = original_skin_maps[skin_id]
	var profile := rig_profile(skin_id)
	if profile.has("aliases"):aliases=profile.aliases
	for i in rig.get_bone_count():
		var label := OriginalSkinPose.source_label(aliases,str(rig.get_bone_name(i)))
		if not label.is_empty() and not source_bones.has(label):source_bones[label]=i
	for label in ["Head","LeftFoot","RightFoot","LeftUpperArm","RightUpperArm"]:
		if not source_bones.has(label):
			push_warning("Original skin %d has no mapped %s" % [skin_id,label])
			shell.free()
			return
	var rest := func(label: String) -> Vector3:
		return driver.to_local(rig.to_global(rig.get_bone_global_rest(source_bones[label]).origin))
	var shoulders: Vector3 = rest.call("LeftUpperArm")-rest.call("RightUpperArm")
	var feet: Vector3 = (rest.call("LeftFoot")+rest.call("RightFoot"))*.5
	var height: Vector3 = rest.call("Head")-feet
	var up := Vector3.UP
	for axis in range(3):
		if absf(height[axis]) > absf(height.dot(up)):
			up=Vector3.ZERO
			up[axis]=signf(height[axis])
	if height.dot(up)<0.:up=-up
	var across := (shoulders-up*shoulders.dot(up)).normalized()
	if across.length_squared()<.9 or absf(height.dot(up))<.001:
		shell.free()
		return
	var rotation := Basis(across,up,across.cross(up)).orthonormalized().inverse()
	var ref: Skeleton3D = native[0]
	var head_height := ref.get_bone_global_rest(ref.find_bone("Head")).origin.y
	var ankle_height := ref.get_bone_global_rest(ref.find_bone("LeftFoot")).origin.y
	var scale_factor := (head_height-ankle_height)/height.dot(up)
	var reference_feet := (rotation*feet)*scale_factor
	shell.transform=Transform3D(rotation.scaled(Vector3.ONE*scale_factor),
		Vector3(-reference_feet.x,ankle_height-reference_feet.y,-reference_feet.z))
	# Disable only the clips bundled with the model. Their scene resources,
	# including binds and vertex weights, stay as authored.
	for clip in source.find_children("*","AnimationPlayer",true,false):clip.active=false
	var link := OriginalSkinPose.new()
	if not link.setup(ref,shell,rig,aliases,profile.get("markers",[])):
		link.free()
		shell.free()
		return
	driver.set_meta("original_skin_pose",link)
	ref.set_meta("original_skin_pose",link)
	for mesh in meshes:mesh.hide()
	for name in profile.get("hidden_alternatives",[]):
		var alternative := source.find_child(name,true,false) as MeshInstance3D
		if alternative:alternative.hide()

static func active_model_key(file: String) -> String:
	if file in SKETCHFAB_WEAPONS:
		var replacement := file.replace("weapons/", "weapons/sketchfab/")
		if FileAccess.file_exists("res://art/" + replacement + ".glb"):return replacement
	return file

# Imported .scn files in portable installations can be older than the loose GLB.
# Read the actual loose source first, including the updated embedded textures.
static func apply_compressed(root):
	for mesh_node in root.find_children("*","MeshInstance3D",true,false):
		if not mesh_node.mesh:continue
		for i in mesh_node.mesh.get_surface_count():
			var mat=mesh_node.mesh.surface_get_material(i)
			if not mat is BaseMaterial3D:continue
			for prop in ["albedo_texture","normal_texture","metallic_texture","roughness_texture","ao_texture","emission_texture"]:
				var old=mat.get(prop)
				if not old:continue
				var key=str(old.resource_name)
				if key.is_empty():continue
				var path=COMPRESSED_DIR+key+".res"
				if not compressed_textures.has(key):
					compressed_textures[key]=ResourceLoader.load(path,"Texture2D") if ResourceLoader.exists(path,"Texture2D") else null
				if compressed_textures[key]:mat.set(prop,compressed_textures[key])

static func prewarm():
	for file in LIVE_MODELS+["weapons/3","weapons/4","weapons/5","animations/tactical"]:
		scene(active_model_key(file))

# The models must actually render; merely loading a PackedScene does not
# exercise the mesh/material draw programs. Skip the draw pass on headless CI.
static func warm_render(host):
	if DisplayServer.get_name()=="headless":return
	var view=SubViewport.new()
	view.size=Vector2i(320,240)
	view.own_world_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	host.add_child(view)
	var camera=Camera3D.new()
	view.add_child(camera)
	camera.position=Vector3(0,0,3.2)
	camera.current=true
	var lamp=DirectionalLight3D.new()
	view.add_child(lamp)
	lamp.rotation_degrees=Vector3(-35,-40,0)
	lamp.shadow_enabled=true
	for file in LIVE_MODELS+["weapons/3","weapons/4","weapons/5"]:
		var model=character(host.visual("GLB skin")) if file=="characters/operator" and host.visual("Models") else instance(active_model_key(file))
		if not model:continue
		view.add_child(model)
		if file=="characters/operator":model.position.y=-.85
		else:
			model.rotation.y=PI*.5
			model.scale=Vector3.ONE*1.8
		await host.get_tree().process_frame
		RenderingServer.force_draw(false)
		# Exercise both the shadow and non-shadow uses of the same materials.
		for mesh in model.find_children("*","MeshInstance3D",true,false):
			mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		await host.get_tree().process_frame
		RenderingServer.force_draw(false)
		model.queue_free()
	view.queue_free()


static func scene(file):
	if scenes.has(file):return scenes[file]
	var packed=null
	var path="res://art/"+file+".glb"
	if ResourceLoader.exists(path,"PackedScene") and not FileAccess.file_exists(path):
		packed=ResourceLoader.load(path,"PackedScene")
	if not packed and FileAccess.file_exists(path):
		var doc=GLTFDocument.new()
		var state=GLTFState.new()
		if doc.append_from_file(path,state)==OK:
			var root=doc.generate_scene(state)
			if root:
				if BC7_SOURCE.has(file) and FileAccess.get_sha256(path)==BC7_SOURCE[file]:apply_compressed(root)
				packed=PackedScene.new()
				if packed.pack(root)!=OK:packed=null
				root.free()
	scenes[file]=packed
	return packed

static func instance(file):
	if file=="characters/operator":
		var native=scene("characters/native")
		if native:
			var result=native.instantiate()
			var original=scene(file).instantiate()
			for m in result.find_children("*","MeshInstance3D",true,false):
				var ref=original.find_child(str(m.name),true,false)
				if ref:m.mesh.surface_set_material(0,ref.mesh.surface_get_material(0))
			original.free()
			return result
	var source=scene(file)
	return source.instantiate() if source else null

static func clips(path):
	if libraries.has(path):return libraries[path]
	var lib=AnimationLibrary.new()
	for file in ["tactical","quaternius","mixamo","cosindra"]:
		var source=instance("animations/"+file)
		if not source:continue
		var map_file="res://art/animations/"+file+"_map.tres"
		var mapping=ResourceLoader.load(map_file) if ResourceLoader.exists(map_file) else null
		var players=source.find_children("*","AnimationPlayer",true,false)
		if players.size():
			var player=players[0]
			for key in player.get_animation_list():
				if file!="tactical" and not lib.has_animation(key):continue
				var clip=player.get_animation(key).duplicate()
				for i in range(clip.get_track_count()-1,-1,-1):
					var track=clip.track_get_path(i)
					if clip.track_get_type(i)!=Animation.TYPE_ROTATION_3D or track.get_subname_count()!=1:
						clip.remove_track(i)
					else:
						var bone=track.get_subname(0)
						if mapping is BoneMap:
							bone=mapping.find_profile_bone_name(bone)
							if bone==&"":
								clip.remove_track(i)
								continue
						clip.track_set_path(i,NodePath(str(path)+":"+str(bone)))
				if not clip.get_track_count():continue
				if file=="tactical" and scene("characters/native"):
					retarget(clip,key,path)
				clip.loop_mode=Animation.LOOP_NONE if key in ["hit_l","hit_r","hit_b","hit_f","kick","death","land","vault","mantle"] else Animation.LOOP_LINEAR
				if lib.has_animation(key):lib.remove_animation(key)
				lib.add_animation(key,clip)
		source.free()
	libraries[path]=lib
	return lib

static func retarget(clip,key,path):
	# Bind axes were normalized on export. Preserve native segment lengths.
	var gait=str(key).begins_with("walk") or str(key).begins_with("low") or key=="run"
	var rest_arms=key in ["idle","crouch","run"] or gait
	for side in ["Left","Right"]:
		var sign_x=1. if side=="Left" else -1.
		var arm=NodePath(str(path)+":"+side+"UpperArm")
		var t=clip.find_track(arm,Animation.TYPE_ROTATION_3D)
		var correction=Quaternion(Vector3.BACK,-sign_x*1.08)
		if t>=0 and not str(key).begins_with("hit") and key!="kick":
			for i in clip.track_get_key_count(t):
				clip.track_set_key_value(t,i,clip.track_get_key_value(t,i)*correction)
		elif t<0 and rest_arms:
			t=clip.add_track(Animation.TYPE_ROTATION_3D)
			clip.track_set_path(t,arm)
			for i in 17:
				var phase=TAU*i/16.
				clip.rotation_track_insert_key(t,clip.length*i/16.,Quaternion(Vector3.RIGHT,-.12+(.24*sign_x*sin(phase) if gait else 0.))*correction)
		if gait:
			for part in ["UpperLeg","LowerLeg"]:
				t=clip.find_track(NodePath(str(path)+":"+side+part),Animation.TYPE_ROTATION_3D)
				if t<0:continue
				for i in clip.track_get_key_count(t):
					var q=clip.track_get_key_value(t,i)
					clip.track_set_key_value(t,i,Quaternion.IDENTITY.slerp(q,.89 if key=="run" else .84))
				clip.track_set_interpolation_type(t,Animation.INTERPOLATION_CUBIC)
	if gait or key in ["idle","crouch"]:
		var t=clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(t,NodePath(str(path)+":Hips"))
		for i in 25:
			var phase=TAU*i/24.
			var yaw=.102 if key=="run" else .066
			clip.rotation_track_insert_key(t,clip.length*i/24.,Quaternion(Vector3.UP,sin(phase)*yaw if gait else 0.)*Quaternion(Vector3.BACK,.036*cos(phase) if gait else 0.))
