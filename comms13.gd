extends "res://voice_test.gd"

func check_comms(tag):
	var sender=stations[1].room
	var v=sender.voice
	var tone=AudioStreamWAV.new()
	var pcm=PackedByteArray()
	pcm.resize(640)
	for i in 320:pcm.encode_s16(i*2,int(10000*sin(i*.15707963)))
	tone.format=AudioStreamWAV.FORMAT_16_BITS
	tone.mix_rate=16000
	tone.data=pcm
	tone.loop_mode=AudioStreamWAV.LOOP_FORWARD
	tone.loop_end=320
	if not v.mic:v.setup_mic()
	v.mic.stream=tone
	var counts=[]
	for station in stations:counts.append(station.room.voice.stats.queued)
	sender.chat.submit(tag)
	key_event(sender.g,KEY_F9,true)
	assert(v.outgoing)
	pump(12)
	key_event(sender.g,KEY_F9,false)
	pump(16)
	assert(not v.outgoing and v.stats.captured>0)
	for i in stations.size():
		var r=stations[i].room
		assert(" ".join(r.chat.history).contains(tag))
		if i!=1:assert(r.voice.stats.queued>counts[i] and r.voice.stats.peak_out>.01)
		else:assert(not r.voice.incoming.has(r.uid))
	print("COMMS ",tag)

func run():
	var legacy=OS.get_cmdline_user_args().has("--legacy")
	for i in 5:
		var r=add()
		r.g.put("Quality",1)
		r.g.put("Enemy quality",1)
		r.open("",i!=0,not legacy and i==0)
		r.fields.tag.text="Test13"
		r.fields.port.text="49739"
		r.fields.nick.text="Member"+str(i)
		r.fields.ip.text="127.0.0.1"
		r.fields.secret.text="loop"
	var h=stations[0].room
	var a=stations[1].room
	if legacy:h.connect_room(true)
	else:h.create_separate()
	for i in 3600:
		pump(1)
		if h.grouped() or not h.active():break
	assert(h.grouped() and h.leader())
	for i in range(1,5):
		stations[i].room.connect_room(false)
		pump(24)
	for s in stations:assert(s.room.members.size()==5 and s.room.leader()==(s.room==h))
	assert(h.music.subscriptions.size()==4)
	print("FIVE_OK ",legacy)
	check_comms("Lobby13")
	var radio=h.g.radio
	# A generated test signal, never use a track from the player's library.
	var file="af_probe13_"+str(OS.get_process_id())+".wav"
	var path="res://music/"+file
	assert(not FileAccess.file_exists(path))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://music"))
	var signal_wav=AudioStreamWAV.new()
	signal_wav.format=AudioStreamWAV.FORMAT_16_BITS
	signal_wav.mix_rate=16000
	var samples=PackedByteArray()
	samples.resize(192000)
	for i in 96000:samples.encode_s16(i*2,int(4000*sin(i*.15)))
	signal_wav.data=samples
	assert(signal_wav.save_to_wav(path)==OK)
	radio.tracks.append({"file":file,"title":"Signal test"})
	radio.index=radio.tracks.size()
	var wav=radio.decode(FileAccess.get_file_as_bytes(radio.source(radio.index)))
	assert(wav)
	wav.loop_mode=AudioStreamWAV.LOOP_FORWARD
	wav.loop_end=wav.data.size()/2
	radio.stereo.stream=wav
	radio.stereo.play()
	h.music.set_preference(true)
	# Synthetic voice at 50 packets/s while four listeners receive the same track.
	var chunk=wav.data.slice(0,640)
	var prior=[]
	var drops=[]
	for s in stations:drops.append(s.room.voice.stats.dropped)
	for station in stations:prior.append(station.room.voice.stats.received)
	var origin=Time.get_ticks_usec()
	for seq in 320:
		a.voice.packet(a.upstream,["ptt",a.epoch,chunk])
		pump(1)
		OS.delay_usec(maxi(0,origin+(seq+1)*20000-Time.get_ticks_usec()))
	pump(28)
	var received=[]
	for i in 5:
		var amount=stations[i].room.voice.stats.received-prior[i]
		received.append(amount)
		if i==1:assert(amount==0)
	for i in 5:drops[i]=stations[i].room.voice.stats.dropped-drops[i]
	print("MIXED_320 ",received," playback_drops ",drops)
	assert(received==[320,0,320,320,320] and drops==[0,0,0,0,0])
	for i in range(1,5):
		var r=stations[i].room
		assert(r.music.sample and r.music.sample.data==wav.data and r.g.radio.room_stereo.playing)
	print("WAV_OK")
	a.music.set_preference(false)
	pump(22)
	assert(h.music.subscriptions.size()==3 and not a.g.radio.room_stereo.stream)
	assert(stations[2].radio.room_stereo.stream!=null)
	a.music.set_preference(true)
	pump(100)
	assert(a.g.radio.room_stereo.playing and h.music.subscriptions.size()==4)
	h.music.set_preference(false)
	pump(32)
	for i in range(1,5):assert(not stations[i].radio.room_stereo.stream)
	print("OPT_OK")
	# Exercise the live capture path with the same short looping WAV fixture.
	h.music.set_preference(true)
	h.music.update_track()
	h.music.source_file=null
	h.music.live_source=true
	pump(70)
	for i in range(1,5):
		var r=stations[i].room
		assert(r.music.received_sequence>0 and r.g.radio.room_live and r.g.radio.room_stereo.playing)
	radio.paused=true
	pump(20)
	assert(a.g.radio.room_music_paused)
	radio.paused=false
	pump(25)
	assert(not a.g.radio.room_music_paused and a.g.radio.room_stereo.playing)
	h.music.set_preference(false)
	pump(18)
	print("LIVE_OK")
	assert(DirAccess.remove_absolute(ProjectSettings.globalize_path(path))==OK)
	h.select_map(1,3)
	pump(40)
	a.send(a.upstream,["leader",a.epoch,"map",2,[0,false]])
	pump(22)
	assert(h.drill==3 and a.drill==3)
	h.request_start()
	for i in 1200:
		pump(1)
		if a.game and a.game.elapsed>.1:break
	for s in stations:assert(s.room.game and s.room.game.units.size()==5)
	check_comms("Match13")
	h.chat.submit("@1 giữ góc trái")
	pump(15)
	for s in stations:
		assert(s.room.chat.history.back()==a.chat.history.back() and not s.room.chat.history.back().contains("@1"))
	print("BOT_CHAT_OK")
	a.send(a.upstream,["leader",a.epoch,"pause",true,0])
	pump(8)
	assert(not h.g.pause_game.frozen)
	a.send(a.upstream,["pause_request",a.epoch,0,true])
	pump(10)
	assert(h.g.pause_game.requests.has(a.uid))
	h.g.pause_game.decide(false)
	pump(12)
	assert(not a.g.pause_game.frozen and not a.g.pause_game.sent and h.g.pause_game.requests.is_empty())
	a.send(a.upstream,["pause_request",a.epoch,0,true])
	pump(12)
	assert(h.g.pause_game.requests.has(a.uid))
	h.g.pause_game.decide(true)
	pump(12)
	for s in stations:assert(s.pause_game.frozen)
	check_comms("Paused13")
	h.g.pause_game.change(false)
	pump(12)
	for s in stations:assert(not s.pause_game.frozen)
	print("LEADER_OK")
	var quiet=PackedVector2Array()
	quiet.resize(960)
	quiet.fill(Vector2.ONE*.000824)
	var v=a.voice
	v.outgoing=KEY_F9
	v.encode(quiet,48000)
	assert(v.meters[a.uid]<.001)
	a.g.cfg.set_value("voice","gain_db",24.)
	v.encode(quiet,48000)
	assert(v.indicator(a.uid).state=="talking")
	v.finish(false)
	pump(12)
	print("GAIN_OK")
	var departing=stations[4].room
	var uid=departing.uid
	departing.send(departing.upstream,["pause_request",departing.epoch,departing.g.pause_game.serial,true])
	pump(10)
	assert(h.g.pause_game.requests.has(uid))
	departing.close()
	pump(24)
	assert(not h.g.pause_game.requests.has(uid))
	assert(h.members.size()==4 and h.music.subscriptions.size()==3)
	h.close()
	pump(100)
	for s in stations:assert(not s.room.active())
	print("DONE13")
	quit()

