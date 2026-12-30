extends "res://group_ui_test.gd"
func run():
	var g=add().g
	g.home()
	g.cfg.set_value("keys","13",KEY_J)
	var pages=preload("res://guide.gd").lessons(g)
	assert("J" in pages[3][3])
	for i in pages.size():
		g.quick_guide(i)
		await process_frame
		await process_frame
		for n in 3:
			var body=g.ui.get_node("LessonText"+str(n))
			if body.size.x>634 or body.size.y>[122,65,84][n]:print("OVERFLOW ",i," ",n," ",body.size)
		if i==0 and DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("user://menu8.png")
	print("GUIDE OK ",pages.size())
	quit()
