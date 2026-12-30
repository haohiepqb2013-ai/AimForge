extends "res://group_ui_test.gd"

func esc(g):
	var e=InputEventKey.new()
	e.keycode=KEY_ESCAPE
	e.physical_keycode=KEY_ESCAPE
	e.pressed=true
	g._input(e)

func sample(r):
	var u=r.game.me
	return [r.game.elapsed,u.body.hp,u.base,u.clip,u.snapshot().duplicate()]

func run():
	port=49732
	var h=add()
	var a=add()
	var b=add()
	var g=h.g
	g.start(4)
	esc(g)
	assert(g.pause_game.frozen)
	var t=g.elapsed
	for i in 1500:g._process(.02)
	assert(g.elapsed==t)
	g.pause_game.settings_button.pressed.emit()
	assert(g.quick_open())
	esc(g)
	g.pause_game.ask_reset()
	esc(g)
	assert(g.pause_game.frozen)
	g.pause_game.ask_reset()
	g.round_settings["Seconds"]=87
	g.pause_game.restart()
	assert(g.opt("Seconds")==87)
	assert(g.playing and not g.pause_game.frozen)
	esc(g)
	g.pause_game.leave()
	for mode in [0,1,2]:
		g.start(mode)
		esc(g)
		assert(g.pause_game.frozen)
		g.pause_game.primary_action()
		assert(not g.pause_game.frozen)
		g.home()
	print("SOLO_OK")
	connect_test(h,true)
	connect_test(a)
	connect_test(b)
	pump()
	g.choose("Zone",1)
	pump(10)
	h.request_start()
	pump(160)
	assert(h.game and a.game and b.game)
	var host=g.pause_game
	var guest=a.g.pause_game
	esc(a.g)
	guest.primary_action()
	pump()
	assert(host.requests.size()==1 and not host.frozen)
	host.decide(false)
	pump()
	assert(not guest.sent)
	guest.primary_action()
	esc(b.g)
	b.g.pause_game.primary_action()
	pump()
	assert(host.requests.size()==2)
	host.decide(true)
	pump()
	assert(host.frozen and guest.frozen and b.g.pause_game.frozen)
	var watcher=add()
	connect_test(watcher,false,true)
	pump(35)
	assert(watcher.game and watcher.g.pause_game.frozen)
	print("WATCHER_PAUSED_OK")
	var old=host.sync_packet()
	var before=[sample(h),sample(a),sample(b)]
	print("FREEZE_START")
	var start=Time.get_ticks_msec()
	while Time.get_ticks_msec()-start<30000:
		for station in stations:station._process(.02)
		await process_frame
		OS.delay_msec(15)
	assert(before==[sample(h),sample(a),sample(b)])
	print("FREEZE_30_OK")
	guest.primary_action()
	pump()
	guest.settings_button.pressed.emit()
	host.decide(true)
	pump()
	assert(not watcher.g.pause_game.frozen and not guest.frozen and a.g.quick_open() and h.game.elapsed>before[0][0])
	guest.receive(old)
	assert(not guest.frozen)
	esc(a.g)
	esc(g)
	pump()
	var epoch=h.epoch
	host.ask_reset()
	host.restart()
	pump(80)
	assert(h.epoch==epoch+1 and a.epoch==h.epoch and not guest.frozen and a.game)
	esc(g)
	host.leave()
	pump()
	assert(not a.game and not guest.frozen)
	for s in stations:s.room.close()
	print("PAUSE_NET_OK")
	quit()

