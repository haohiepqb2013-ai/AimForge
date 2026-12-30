extends "res://group_ui_test.gd"

func run():
	var r=add()
	var g=r.g
	g.start(4)
	var hud=g.field_hud
	var body=g.course.fight.player
	for hp in [100,4,67,0,100]:
		body.hp=hp
		g.update_body_status(body)
		hud.refresh()
		assert(g.body_status.health==hp and hud.display_body)
	assert(not g.hud.visible and hud.objective=="")
	g.cfg.set_value("keys",str(g.INSPECT_KEY),KEY_Y)
	hud.refresh()
	assert(hud.hint.contains("Y"))
	var gun=g.active_weapon
	var other=g.gear.neighbor(gun,1)
	body.missing=1<<other
	assert(g.gear.neighbor(gun,1)!=other)
	body.missing=0
	g.gear.ammo[gun]=0
	hud.refresh()
	assert(hud.hint.contains("Nạp"))
	g.gear.ammo[gun]=18
	body.hp=67
	body.damage[2]=20
	g.update_body_status(body)
	g.performance_hud.change_look(2,"font")
	g.performance_hud.tick()
	g.room.chat.publish("Đồng đội","Đợi cả nhóm ở cổng nhé.")
	hud.refresh()
	hud.next=Time.get_ticks_msec()+15000
	for i in 5:
		hud.roster.append(["Đồng đội số "+str(i+1),{"state":["talking","silent","off"][i%3],"level":.35}])
	hud.queue_redraw()
	for frame in 5:await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://wide6.png")
	g.quick_settings()
	g.performance_settings()
	for frame in 5:await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://wide_fps6.png")
	g.close_quick()
	print("HUD6_OK")
	quit()
