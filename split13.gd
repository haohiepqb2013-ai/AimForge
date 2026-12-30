extends "res://group_ui_test.gd"
# Three independent processes, loopback only. The guest drives the sample window.
func run():
	seed(915220)
	var guest=OS.get_cmdline_user_args().has("--guest13")
	var n=int(OS.get_environment("AF_LOAD13"))
	assert(n in [10,15])
	var r=add()
	r.g.put("Quality",1)
	r.g.put("Enemy quality",1)
	r.g.mission.trials=preload("res://load13.gd").setup(r.g)
	r.open("",guest,not guest)
	r.fields.nick.text="Guest" if guest else "Owner"
	r.fields.ip.text="127.0.0.1"
	r.fields.port.text="49738"
	r.fields.tag.text="Forge13"
	r.fields.secret.text="localtest"
	if guest:r.connect_room(false)
	else:r.create_separate()
	for frame in 4000:
		pump(1)
		if r.grouped() or not r.active():break
	assert(r.grouped())
	print("JOIN13 ",r.uid)
	if not guest:
		var args=PackedStringArray(["--headless","--path",ProjectSettings.globalize_path("res://").trim_suffix("/"),"--log-file",ProjectSettings.globalize_path("user://guest13.log"),"--script","res://split13.gd","--","--test","--guest13"])
		var pid=OS.create_process(OS.get_executable_path(),args,false)
		assert(pid>0)
		for i in 5000:
			pump(1)
			if r.members.size()==2:break
		assert(r.members.size()==2)
		r.select_trial(0)
		pump(60)
		r.request_start()
	for i in 3200:
		pump(1)
		if r.game and r.game.received and r.game.elapsed>.1:break
	assert(r.game and r.game.elapsed>0 and r.g.squad.units.size()==n)
	print("MATCH13 ",n)
	var frames=clampi(int(OS.get_environment("AF_FRAMES13")),1200,7200)
	var arrivals=[]
	var trace=[]
	r.game.poll_probe=arrivals
	var prev=Time.get_ticks_usec()
	for i in frames+1200:
		var now=Time.get_ticks_usec()
		r.tick(clampf((now-prev)*.000001,.001,.1))
		prev=now
		if not r.game:
			print("EARLY_END ",i)
			quit(4)
			return
		trace.append([now,now,Time.get_ticks_usec(),r.game.last_bots])
		if guest and i+1==frames:r.send(r.upstream,["pause_request",r.epoch,0,true])
		if not guest and not r.g.pause_game.requests.is_empty():r.g.pause_game.decide(true)
		if r.g.pause_game.frozen:break
		OS.delay_usec(maxi(0,16667-(Time.get_ticks_usec()-now)))
	assert(r.g.pause_game.frozen)
	print("CLIENT13 ",JSON.stringify([trace,arrivals]))
	print("END13 ",trace.size())
	if not guest:pump(150)
	r.close()
	quit()
