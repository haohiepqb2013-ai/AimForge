extends SceneTree
class Station extends "res://main.gd":
	func smoke():pass

func _initialize():
	if not OS.get_cmdline_user_args().has("--test") or not OS.is_debug_build():
		quit(2)
		return
	call_deferred("run")

func run():
	var g=Station.new()
	root.add_child(g)
	g.set_process(false)
	g.show_visuals()
	for key in g.VisualOptions.ITEMS:
		for i in g.VisualOptions.ITEMS[key].size()-2:
			g.cfg.set_value("visuals",key,i)
			assert(g.visual(key)==i)
			g.show_visuals()
	g.start(4)
	var c=g.course
	c.drive_rig()
	var rig=c.visual_rig
	assert(rig and rig.tree and rig.skeleton and rig.hand)
	assert(rig.helmet and rig.parts.size()==5)
	for id in 6:
		g.gear.equip(id)
		g.pose_weapon(.01)
		assert(g.gear.visual_weapon and g.gear.visual_weapon.socket().z<0)
	for skin in 4:
		c.fight.enemy.dress(skin)
		c.drive_rig()
		assert(rig.current_skin==skin and rig.helmet.visible==c.fight.enemy.has_helmet)
		await process_frame
	for key in rig.STATES:
		var playback=rig.tree.get("parameters/Motion/playback")
		playback.start(key)
		rig.tree.advance(.05)
		assert(playback.get_current_node()==key)
	c.fight.enemy.dress(0)
	c.drive_rig()
	var p=c.actor.position
	var body=c.fight.enemy
	var damage=body.hurt(4,5,55)
	c.fight.confirmed(c,4,5,damage,55,[p-Vector3.UP,Vector3.BACK])
	assert(body.injury==2 and body.severed==16)
	assert(not (body.confirm(4,5,55,55)[0]&2))
	damage=body.hurt(0,4)
	c.fight.confirmed(c,0,4,damage,0,[p,Vector3.BACK])
	assert(not body.has_helmet and not rig.helmet.visible and body.fatal_parts==1)
	var fx=g.effects_pool
	assert(fx and fx.debris.size()==3)
	for i in 120:
		fx.stain([Vector3.ZERO,Vector3.UP],.15)
		fx.throw_piece(c,-1,p,Vector3.FORWARD)
	assert(fx.marks.size()==100 and fx.debris.size()==16)
	for i in 4:await physics_frame
	fx._process(8.)
	for row in fx.debris:assert(row.body.freeze and not row.body.visible)
	print("VISUAL_TREE_SKIN_FX_CAPS_OK")
	for key in g.VisualOptions.ITEMS:g.cfg.set_value("visuals",key,0)
	g.start(4)
	c=g.course
	c.drive_rig()
	assert(not c.visual_rig and not g.gear.visual_weapon)
	c.fight.strike(c,false,1)
	assert(not g.effects_pool)
	g.cfg.set_value("visuals","Weapons",1)
	g.start(4)
	c=g.course
	c.drive_rig()
	assert(c.accessory and not c.visual_rig)
	g.cfg.set_value("visuals","Models",1)
	g.start(4)
	c=g.course
	c.drive_rig()
	assert(c.visual_rig and not c.visual_rig.tree)
	var cache=preload("res://visual_assets.gd").scenes
	cache["characters/operator"]=null
	cache["weapons/2"]=null
	g.cfg.set_value("visuals","Weapons",1)
	g.start(4)
	g.gear.equip(2)
	g.course.drive_rig()
	assert(not g.course.visual_rig and not g.gear.visual_weapon)
	print("VISUAL_OFF_SIMPLE_MISSING_OK")
	await g.close_cleanly()
