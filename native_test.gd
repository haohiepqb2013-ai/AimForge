extends SceneTree
class Station extends "res://main.gd":
	func smoke(): pass
func _initialize():
	call_deferred("run")
func run():
	var g=Station.new()
	root.add_child(g)
	g.set_process(false)
	g.cfg.set_value("visuals","Models",1)
	g.cfg.set_value("visuals","Weapons",1)
	g.start(4)
	var c=g.course
	c.drive_rig()
	print("RIG ",c.visual_rig," model ",c.visual_rig.model.name if c.visual_rig else "")
	assert(c.visual_rig and c.visual_rig.model.find_child("SWAT_Body",true,false))
	for n in c.visual_rig.legacy_nodes:assert(not n.visible)
	var first=g.gear.first_person
	assert(first and first.arm_nodes.size()==2)
	var sk=first.sk
	print("BONES ",sk.get_bone_count())
	assert(sk.get_bone_count()>=65)
	for side in ["Left","Right"]:
		for digit in ["Thumb","Index","Middle","Ring","Pinky"]:
			assert(sk.find_bone(side+"Hand"+digit+"3")>=0)
	for state in ["walk","run","crouch","low","idle"]:
		var tree=c.visual_rig.tree
		tree.get("parameters/Motion/playback").start(state)
		for frame in 30:tree.advance(.016)
		print("MOTION ",state)
	for id in 3:
		g.gear.equip(id)
		g.pose_weapon(.016)
		assert(g.gear.visual_weapon and g.gear.embedded_sights() and g.last_scope==0)
		assert(not g.hands.visible and not g.gear.support.visible)
		assert(first.arm_nodes["Right"].visible and first.arm_nodes["Left"].visible)
		for side in ["Left","Right"]:
			var hand=sk.find_bone(side+"Hand")
			var got=first.to_local(sk.to_global(sk.get_bone_global_pose(hand).origin))
			var spec=preload("res://native_grip.gd")
			var target=spec.PRIMARY[id] if side=="Right" else spec.SUPPORT[id]
			assert(got.distance_to(target)<.002)
			print("WRIST ",side," ",id," err ",got.distance_to(target))
		print("SWAP_OK ",id, " pool=",g.gear.visual_weapon.get_instance_id())
		var node=g.gear.visual_weapon
		g.gear.equip((id+1)%3)
		g.gear.equip(id)
		assert(g.gear.visual_weapon==node)
		g.zoomed=true
		g.pose_weapon(.5)
		print("ADS ",id," ",g.weapon.position," ",g.weapon.rotation)
		await process_frame
	var assets=g.VisualAssets
	var compressed={}
	for file in assets.LIVE_MODELS:
		var model=assets.instance(file)
		for node in model.find_children("*","MeshInstance3D",true,false):
			for index in node.mesh.get_surface_count():
				var mat=node.mesh.surface_get_material(index)
				for prop in ["albedo_texture","normal_texture","metallic_texture","roughness_texture","ao_texture","emission_texture"]:
					var tex=mat.get(prop)
					if tex:
						assert(tex is PortableCompressedTexture2D and tex.get_compression_mode()==PortableCompressedTexture2D.COMPRESSION_MODE_BPTC)
						assert(tex.get_width()<=2048 and tex.get_height()<=2048)
						compressed[tex.resource_name]=true
		model.free()
	assert(compressed.size()==19)
	print("BC7_ACTIVE ",compressed.size())
	g.cfg.set_value("options","Target",1)
	g.start(0)
	assert(g.target_visual and g.target_visual.find_child("SWAT_Body",true,false))
	print("VISUAL_FIX_OK")
	quit(0)
