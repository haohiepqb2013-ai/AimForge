extends SceneTree
class Station extends "res://main.gd":
	func smoke():pass

func _initialize():
	if not OS.is_debug_build() or not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	call_deferred("run")

func run():
	seed(5512)
	var g=Station.new()
	root.add_child(g)
	g.set_process(false)
	for k in ["Quality","Enemy quality"]:g.put(k,1)
	g.put("Volume",0.)
	g.put("Weapon",2)
	g.training.screen()
	var a=g.training.academy
	for i in 7:
		a.menu(i)
		a.begin(0)
		if i==5:
			a.choose(a.choice)
			assert(a.r.ok)
			continue
		g.entry_pose(1.)
		g.elapsed=1.
		g.cooldown=0.
		g._process(.016)
		a.step(.85)
		assert(a.ready and a.r.first<0)
		if i==4:
			a.step(.9)
		else:
			g.base_pos.x=2.7 if i!=3 else 1.1
			g.cam.position.x=g.base_pos.x
		g.cam.look_at(g.bot.position)
		g.velocity=Vector3.RIGHT*3.
		a.step(.02)
		assert(a.r.first>=0)
		g.velocity=Vector3.ZERO
		a.mouse()
		a.step(.02)
		if i==2:
			g.cam.position.x=0.
			a.step(.1)
			assert(a.r.ok)
		elif i==3:
			assert(a.r.peak==1)
			a.timeout()
			assert(a.r.missed==2)
		elif i==6:
			for j in 12:
				if not a.ready:break
				a.step(.12)
			assert(a.r.damage>=100)
		else:
			g.fire()
			a.step(.02)
			assert(a.r.ok and a.r.aimed>=0 and a.r.mouse>=a.r.first)
		assert(not g.playing and g.active_weapon==2)
		print("PEEK_CASE_OK ",i+1)
	a.menu(5)
	g.cfg.set_value("peek_school","tier",6)
	a.begin(2)
	for j in 5:
		if j:a.next()
		a.choose(a.choice)
	assert(a.tier()==7)
	a.menu(4)
	a.begin(0)
	g.entry_pose(1.)
	g.elapsed=1.
	a.shot(false)
	a.step(.02)
	assert(a.r.early and not a.r.ok)
	a.next()
	g.entry_pose(1.)
	g.elapsed=1.
	a.step(.85)
	a.step(1.)
	a.shot(true)
	a.step(.02)
	assert(a.r.bait and not a.r.ok)
	a.menu(6)
	a.gun=0
	a.begin(1)
	g.pause_game.confirming=true
	g.pause_game.restart()
	assert(g.playing and g.training.drill=="academy" and g.active_weapon==0)
	g.entry_pose(1.)
	g.elapsed=1.
	g._process(.02)
	a.timeout()
	assert(g.active_weapon==2)
	a.menu(2)
	a.begin(0)
	a.round_id=1
	a.next()
	g.entry_pose(1.)
	g.elapsed=1.
	a.step(.9)
	g.cam.position.x=1.36
	a.step(.12)
	assert(a.r.first<0 and a.r.exposed>0.)
	g.cam.position.x=0.
	a.step(.12)
	assert(a.r.ok and not a.r.info)
	a.next()
	g.entry_pose(1.)
	g.elapsed=1.
	a.step(.9)
	g.base_pos.x=2.7
	g.cam.position.x=2.7
	g.cam.look_at(g.bot.position)
	a.step(.02)
	g.fire()
	a.step(.01)
	assert(a.r.ok)
	print("PEEK_SHOULDER_WIDE_OK")
	a.menu(6)
	a.begin(0)
	g.entry_pose(1.)
	g.elapsed=1.
	for j in 180:a.step(1./60.)
	assert(a.r.damage==0 and a.r.first<0 and a.contact<0)
	a.timeout()
	print("PEEK_WALL_OK")
	print("PEEK_ACADEMY_OK")
	g.home()
	await g.close_cleanly()
