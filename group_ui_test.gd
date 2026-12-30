extends SceneTree
# Explicit --test isolates profiles, audio and network bindings. Use a debug Godot build.
class Station extends "res://main.gd":
	func smoke():pass

var stations=[]
var port=49673
var clients=[]
func _initialize():
	if not OS.get_cmdline_user_args().has("--test") or not OS.is_debug_build():
		quit(2)
		return
	call_deferred("run")

func add():
	var station=Station.new()
	root.add_child(station)
	station.set_process(false)
	station.put("Quality",0)
	station.put("Enemy quality",0)
	station.put("Seconds",60)
	stations.append(station)
	return station.room

func connect_test(r,hosting=false,watch=false,passw="abc"):
	r.choose()
	assert(r.sheet_type=="drop")
	r.sheet.get_child(1 if hosting else 2).pressed.emit()
	assert(r.sheet_type=="form")
	assert(r.fields.ip.visible!=hosting and r.fields.allow.visible==hosting)
	r.fields.port.text=str(port)
	r.fields.secret.text=passw
	r.fields.nick.text="Guest"+str(stations.find(r.g))
	r.fields.watch.button_pressed=watch
	r.connect_room(hosting)

func pump(n=20):
	for i in n:
		for s in stations:
			if s.room.active():s.room.tick(.02)
		for r in clients:
			if r.active():r.tick(.02)
		OS.delay_msec(9)

func run():
	var h=add()
	var a=add()
	var g=h.g
	g.quick_guide()
	g.maps.open()
	g.maps.edit.text="unsaved"
	g.quick_settings()
	assert(g.quick_open())
	for b in g.quick_panel.get_children():
		if b is Button and b.text=="Xong và lưu":b.pressed.emit()
	assert(not g.quick_open() and g.maps.edit.text=="unsaved")
	g.start(4)
	g.quick_settings()
	assert(g.playing and g.quick_open())
	g.close_quick()
	assert(g.playing)
	g.home()
	print("QUICK_OK")
	connect_test(h,true)
	connect_test(a)
	pump()
	assert(h.grouped() and a.grouped() and not a.host)
	var button=h.group_button
	for i in 4:
		h.select_map(i,i)
		pump(6)
		assert(a.drill==i and a.title==h.title and h.group_button==button)
	g.training.screen()
	pump(6)
	assert(a.personal)
	g.training.start_drill("stop")
	pump(6)
	assert(a.g.playing and a.g.training.drill=="stop")
	g.home()
	pump(6)
	assert(a.home_visible and not a.personal)
	g.finder()
	pump(6)
	assert(a.personal)
	g.home()
	pump(6)
	assert(a.home_visible)
	print("GROUP_PERSONAL_OK")
	g.choose("Zone",1)
	pump(8)
	assert(a.around and a.drill==0)
	h.request_start()
	pump(24)
	assert(h.game and a.game and a.game.practice)
	h.finish("test")
	pump(12)
	assert(h.home_visible and a.home_visible)
	print("GROUP_DRILL_RETURN_OK")
	h.practice_rules()
	assert(h.sheet_type=="rules")
	h.dismiss()
	h.roster()
	assert(h.sheet_type=="roster")
	h.dismiss()
	h.stages(true)
	pump(160)
	assert(h.stage_index==g.mission.stages.size())
	h.dismiss()
	h.start_button.pressed.emit()
	pump(320)
	for endpoint in [h,a]:
		assert(endpoint.game!=null)
		endpoint.game.blur()
		var options=endpoint.g.pause_game.settings_button
		assert(options is Button and options.text=="Cài đặt")
		options.pressed.emit()
		assert(endpoint.g.quick_open())
		endpoint.g.tab(6)
		assert(endpoint.g.ui.find_child("InitialBotCount",true,false)!=null)
		for frame in 8:
			h.g._process(.02)
			a.g._process(.02)
			OS.delay_msec(9)
		assert(endpoint.game and endpoint.g.quick_open())
		endpoint.g.close_quick()
		endpoint.game.resume()
	for i in 75:
		pump(1)
		for endpoint in [h,a]:
			assert(not endpoint.g.hud.text.contains("ONLINE"))
	a.g.field_hud.refresh()
	assert(a.g.field_hud.objective.contains("Hồ sơ"))
	for r in [h,a]:
		var page=InputEventKey.new()
		page.keycode=KEY_PAGEDOWN
		page.pressed=true
		r.g._input(page)
		assert(r.g.field_hud.objective.contains("Thu hồ sơ"))
		page.keycode=KEY_PAGEUP
		r.g._input(page)
		assert(not r.g.field_hud.expanded)
	print("GROUP_HUD_OK ",a.g.field_hud.objective)
	var key=InputEventKey.new()
	key.keycode=KEY_F9
	key.ctrl_pressed=true
	key.pressed=true
	for endpoint in [h,a]:endpoint.g._input(key)
	a.g.actions[0]=true
	pump(80)
	a.g.actions.clear()
	pump(40)
	for endpoint in [h,a]:endpoint.g._input(key)
	print("TRACE_CHECK_END")
	a.close()
	h.close()
	quit()
