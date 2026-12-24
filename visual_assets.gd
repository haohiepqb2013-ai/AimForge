extends RefCounted
# Shared by portable loose files and editor-imported resources. Cache misses too.
static var scenes={}
static var libraries={}

static func scene(file):
	if scenes.has(file):return scenes[file]
	var packed=null
	var path="res://art/"+file+".glb"
	if ResourceLoader.exists(path,"PackedScene"):
		packed=ResourceLoader.load(path,"PackedScene")
	elif FileAccess.file_exists(path):
		var doc=GLTFDocument.new()
		var state=GLTFState.new()
		if doc.append_from_file(path,state)==OK:
			var root=doc.generate_scene(state)
			if root:
				packed=PackedScene.new()
				if packed.pack(root)!=OK:packed=null
				root.free()
	scenes[file]=packed
	return packed

static func instance(file):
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
				clip.loop_mode=Animation.LOOP_NONE if key in ["hit_l","hit_r","hit_b","hit_f","kick","death","land","vault","mantle"] else Animation.LOOP_LINEAR
				if lib.has_animation(key):lib.remove_animation(key)
				lib.add_animation(key,clip)
		source.free()
	libraries[path]=lib
	return lib
