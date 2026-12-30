extends "res://group_ui_test.gd"

func relay(h,a,tag):
	var pcm=PackedByteArray()
	pcm.resize(640)
	for i in 320:pcm.encode_s16(i*2,roundi(1000*sin(i*.21)))
	var h0=h.voice.stats.received
	var a0=a.voice.stats.received
	h.chat.submit(tag+"Owner")
	a.chat.submit(tag+"Guest")
	for r in [h,a]:
		if r.host:r.voice.host_team(r.uid,r.epoch,pcm)
		else:r.voice.packet(r.upstream,["ptt",r.epoch,pcm])
	pump(30)
	for r in [h,a]:
		var log=" ".join(r.chat.history)
		assert(log.contains(tag+"Owner") and log.contains(tag+"Guest"))
	assert(h.voice.stats.received>h0 and a.voice.stats.received>a0)
	print("RELAY_OK ",tag)

func run():
	seed(915220)
	var count=int(OS.get_environment("AF_LOAD13"))
	assert(count in [0,10,15])
	var legacy=OS.get_cmdline_user_args().has("--legacy")
	var h=add()
	h.g.put("Quality",1)
	h.g.put("Enemy quality",1)
	h.g.put("Bots",3)
	if count:h.g.mission.trials=preload("res://load13.gd").setup(h.g)
	h.choose()
	h.sheet.get_child(1 if legacy else 3).pressed.emit()
	h.fields.nick.text="Owner"
	h.fields.tag.text="Forge13"
	h.fields.port.text="49738"
	h.fields.secret.text="localtest"
	if legacy:h.connect_room(true)
	else:h.create_separate()
	var pid=h.server_pid
	print("START ",pid)
	for i in 3200:
		pump(1)
		if h.grouped() or not h.active():break
	print("OWNER ",h.uid," active ",h.active())
	if not h.grouped() or not h.leader():
		quit(2)
		return
	var a=add()
	a.g.put("Quality",1)
	a.g.put("Enemy quality",1)
	if count:a.g.mission.trials=preload("res://load13.gd").setup(a.g)
	a.open("",true)
	a.fields.tag.text="Forge13"
	a.fields.port.text="49738"
	a.fields.nick.text="Guest"
	a.fields.ip.text="127.0.0.1"
	a.fields.secret.text="localtest"
	a.connect_room(false)
	pump(120)
	assert(a.grouped() and h.members.size()==2 and not a.leader())
	assert(h.music.subscriptions.size()==1)
	a.send(a.upstream,["music_pref",false])
	pump(24)
	assert(h.music.subscriptions.is_empty())
	if count:h.select_trial(0)
	else:h.select_map(1,3)
	pump(60)
	if count:assert(a.drill==-1 and a.coop)
	else:assert(a.drill==3 and a.title==h.g.MAPS[1])
	print("GROUP_OK")
	if not count:relay(h,a,"Lobby")
	h.request_start()
	for i in 1200:
		pump(1)
		if h.game and a.game and h.game.received and a.game.received and h.game.elapsed>.1:break
	assert(h.game and a.game and h.game.elapsed>0. and a.game.elapsed>0.)
	print("MATCH_OK ",h.game.elapsed," ",a.game.elapsed)
	if not count:relay(h,a,"Match")
	var samples=[]
	var t0=h.game.elapsed
	var gaps=[]
	var last=Time.get_ticks_usec()
	if count:assert(a.g.squad.units.size()==count and a.game.last_bots>=0)
	var trace=[]
	var arrivals=[]
	if count:a.game.poll_probe=arrivals
	var frames=clampi(int(OS.get_environment("AF_FRAMES13")),1200,7200) if count else 120
	for frame in frames:
		var before=a.game.last_bots
		var start=Time.get_ticks_usec()
		h.tick(1./60.)
		samples.append((Time.get_ticks_usec()-start)/1000.)
		var poll=Time.get_ticks_usec()
		a.tick(1./60.)
		if not a.game or not h.game:
			print('EARLY_END ',frame)
			quit(4)
			return
		if count:trace.append([start,poll,Time.get_ticks_usec(),a.game.last_bots])
		if a.game.last_bots!=before:
			var now=Time.get_ticks_usec()
			gaps.append((now-last)*.001)
			last=now
		OS.delay_usec(maxi(0,16667-(Time.get_ticks_usec()-start)))
	samples.sort()
	if count:
		gaps.sort()
		print("CLIENT13 ",JSON.stringify([trace,arrivals]))
		print("LOAD ",count," samples=",samples.size()," owner_p95=",samples[ceili(frames*.95)-1]," arrivals=",gaps.size()," gap_p95=",gaps[ceili(gaps.size()*.95)-1]," gap_max=",gaps[-1])
	else:
		print("OWNER_TICK_MS legacy=",legacy," median=",samples[59]," p95=",samples[113]," max=",samples[-1]," elapsed=",h.game.elapsed-t0)
	a.send(a.upstream,["pause_request",a.epoch,0,true])
	pump(25)
	assert(h.g.pause_game.requests.has(a.uid))
	h.g.pause_game.decide(true)
	pump(30)
	assert(h.g.pause_game.frozen and a.g.pause_game.frozen)
	if not count:relay(h,a,"Paused")
	h.g.pause_game.change(false)
	pump(30)
	assert(not h.g.pause_game.frozen and not a.g.pause_game.frozen)
	print("PAUSE_OK")
	if not count:
		var previous=h.epoch
		h.restart_round()
		for i in 1200:
			pump(1)
			if h.epoch>previous and a.epoch==h.epoch and h.game and a.game and a.game.elapsed>0:break
		assert(h.epoch==previous+1 and a.epoch==h.epoch and a.game.elapsed>0)
		print("RESET_OK")
	h.close()
	pump(150)
	if not legacy:assert(not OS.is_process_running(pid))
	print("STOP_OK")
	quit()
