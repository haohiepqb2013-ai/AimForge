extends "res://group_ui_test.gd"

class VoiceStation extends Station:
	func write_settings(profile:ConfigFile) -> bool:
		return profile.save("user://voice_stage4_test.cfg")==OK

func key_event(g,code,down):
	var e
	if code<0:
		e=InputEventMouseButton.new()
		e.button_index=-code
	else:
		e=InputEventKey.new()
		e.keycode=code
	e.pressed=down
	g._input(e)

func run():
	if OS.get_cmdline_user_args().has("--reload-voice"):
		var check=add().g
		assert(check.cfg.load("user://voice_stage4_test.cfg")==OK)
		assert(check.key(check.TEAM_RADIO_KEY)==-8 and check.latch(check.TEAM_RADIO_KEY))
		assert(check.room.voice.gain_db()==24.)
		print("VOICE_RELOAD_OK")
		quit()
		return
	port=49761
	var h=add()
	var station=VoiceStation.new()
	root.add_child(station)
	station.set_process(false)
	stations.append(station)
	var a=station.room
	h.epoch=7
	connect_test(h,true)
	connect_test(a)
	pump()
	var chunk=PackedByteArray()
	chunk.resize(640)
	for i in 320:chunk.encode_s16(i*2,int(sin(i*.18)*13000))
	var b=add()
	connect_test(b)
	pump()
	assert(h.epoch==a.epoch and a.epoch==b.epoch)
	var tone=AudioStreamWAV.new()
	tone.format=AudioStreamWAV.FORMAT_16_BITS
	tone.mix_rate=16000
	tone.data=chunk
	tone.loop_mode=AudioStreamWAV.LOOP_FORWARD
	tone.loop_end=320
	for r in [a,h,b]:
		r.voice.setup_mic()
		r.voice.mic.stream=tone
	var v=a.voice
	key_event(a.g,KEY_F9,true)
	assert(v.outgoing)
	var data=PackedVector2Array()
	for i in 960:data.append(Vector2.ONE*sin(i*.14)*.4)
	for i in 24:
		pump(1)
		if b.voice.stats.peak_out>.01:break
	assert(v.stats.captured>0 and b.voice.stats.peak_out>.01)
	print("CAPTURE_BUS_OK ",v.diagnostics())
	print("LOBBY ",h.voice.diagnostics()," ",b.voice.diagnostics())
	assert(h.voice.stats.queued>=320 and b.voice.stats.queued>=320 and not v.incoming.has(a.uid))
	key_event(a.g,KEY_F9,false)
	assert(not v.outgoing)
	pump(32)
	assert(b.voice.indicator(a.uid).state=="off")
	h.g.choose("Zone",1)
	pump(10)
	h.request_start()
	pump(230)
	assert(a.game and b.game)
	key_event(a.g,KEY_F9,true)
	assert(v.outgoing and not a.net_trace.active)
	key_event(h.g,KEY_F9,true)
	h.voice.encode(data,48000)
	v.encode(data,48000)
	var simultaneous=false
	for i in 12:
		pump(1)
		if b.voice.incoming.has(a.uid) and b.voice.incoming.has(h.uid):simultaneous=true
	print("BOTH ",v.diagnostics())
	assert(v.stats.queued>=320 and simultaneous and not h.voice.incoming.has(h.uid))
	key_event(h.g,KEY_F9,false)
	key_event(a.g,KEY_F9,false)
	h.g.pause_game.change(true)
	pump()
	assert(a.g.pause_game.frozen)
	key_event(a.g,KEY_F9,true)
	var count=h.voice.stats.received
	v.encode(data,48000)
	pump(5)
	assert(h.voice.stats.received>count)
	a.g._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert(not v.outgoing)
	var sent=v.stats.sent
	v.encode(data,48000)
	assert(v.stats.sent==sent)
	a.g.quick_settings()
	a.g.radio_controls()
	var boost=a.g.ui.find_child("VoiceGain",true,false)
	assert(boost and boost.value==0.)
	boost.value=24
	a.g.listen(a.g.TEAM_RADIO_KEY)
	key_event(a.g,-8,true)
	a.g.set_latch(true,a.g.TEAM_RADIO_KEY)
	a.g.save_settings_and_done()
	assert(a.g.key(7)==KEY_F9)
	key_event(a.g,KEY_F9,true)
	assert(not v.outgoing)
	key_event(a.g,-8,true)
	key_event(a.g,-8,false)
	assert(v.outgoing)
	key_event(a.g,-8,true)
	assert(not v.outgoing)
	a.g.quick_settings()
	a.g.radio_controls()
	a.g.listen(a.g.TEAM_RADIO_KEY)
	key_event(a.g,KEY_Y,true)
	a.g.close_quick()
	assert(a.g.key(a.g.TEAM_RADIO_KEY)==-8)
	pump(32)
	assert(v.incoming.is_empty())
	var fresh=Station.new()
	root.add_child(fresh)
	fresh.set_process(false)
	assert(fresh.cfg.load("user://voice_stage4_test.cfg")==OK)
	assert(fresh.room.voice.gain_db()==24.)
	assert(fresh.key(fresh.TEAM_RADIO_KEY)==-8 and fresh.latch(fresh.TEAM_RADIO_KEY))
	print("VOICE4_OK")
	for s in stations:s.room.close()
	quit()
