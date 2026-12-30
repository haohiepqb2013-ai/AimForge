extends SceneTree
class Station extends "res://main.gd":
	var file="user://settings_test_"+str(Time.get_ticks_usec())+".cfg"
	var fail_write=false
	func write_settings(profile:ConfigFile) -> bool:
		return not fail_write and profile.save(file)==OK
	func smoke():pass

func _initialize():
	if not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	call_deferred("run")

func run():
	var g=Station.new()
	root.add_child(g)
	g.set_process(false)
	var initial=g.opt("Sensitivity")
	var signature=[]
	for context in 3:
		if context==1:
			g.maps.open()
			g.maps.edit.text="untouched"
			g.maps.edit.grab_focus()
		if context==2:g.start(4)
		var original=g.ui
		var elapsed=g.elapsed
		for attempt in 10:
			g.quick_settings()
			assert(g.quick_open())
			for id in [0,3,4,1,6,2,7,5]:
				g.tab(id)
				var scroll=g.ui.get_node("SettingsScroll")
				assert(scroll.get_child_count()==1)
				var count=scroll.get_child(0).get_child_count()
				if context==0 and attempt==0:signature.append(count)
				else:assert(signature[[0,3,4,1,6,2,7,5].find(id)]==count)
				if id==6:assert(g.ui.find_child("InitialBotCount",true,false)!=null)
			for term in ["sen","mic","bo dam","ĐỘ NHẠY","FPS"]:
				var search=g.ui.get_node("SettingsSearch")
				search.text_changed.emit(term)
				search.text_submitted.emit(term)
				if term in ["mic","bo dam"]:assert(g.active_tab==5 and not g.ui.has_node("SettingsSearch"))
				elif term=="FPS":assert(g.active_tab==2)
				else:assert(g.active_tab==0)
				g.settings()
			g.tab(0)
			g.put("Sensitivity",initial+.125)
			g._process(.1)
			var escape=InputEventKey.new()
			escape.keycode=KEY_ESCAPE
			escape.pressed=true
			g._input(escape)
			assert(g.opt("Sensitivity")==initial and g.ui==original)
			if context==1:assert(g.maps.edit.text=="untouched")
			if context==2:assert(g.playing and g.elapsed==elapsed)
			await process_frame
		print("CONTEXT_10_OK ",context)
	g.home()
	g.quick_settings()
	g.tab(6)
	g.put("Bots",8)
	g.restore_tab({"Bots":[1,10,1]})
	assert(g.opt("Bots")==1)
	g.close_quick()
	g.quick_settings()
	g.tab(0)
	var dpi=g.ui.find_child("Option_DPI",true,false)
	dpi.get_line_edit().text="1650"
	dpi.get_line_edit().text_changed.emit("1650")
	g.tab(5)
	g.radio_controls()
	g.listen(g.TEAM_RADIO_KEY)
	var ev=InputEventKey.new()
	ev.keycode=KEY_F6
	ev.pressed=true
	g._input(ev)
	g.settings()
	g.fail_write=true
	g.save_settings_and_done()
	assert(g.quick_open() and not g.save_ok)
	g.fail_write=false
	g.save_settings_and_done()
	assert(g.opt("DPI")==1650 and g.key(g.TEAM_RADIO_KEY)==KEY_F6)
	var path=g.file
	var checked=ConfigFile.new()
	assert(checked.load(path)==OK and checked.get_value("options","DPI")==1650)
	assert(checked.get_value("keys",str(g.TEAM_RADIO_KEY))==KEY_F6)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("SETTINGS_STAGE2_OK ",signature)
	quit()

