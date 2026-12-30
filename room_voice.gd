extends Node

const RATE=16000
const SAMPLES=320
const TEAM_KEY=KEY_F9

var room
var mic: AudioStreamPlayer
var capture: AudioEffectCapture
var bus: StringName
var mic_device: String
var waiting_for_device=false
var outgoing=0
var incoming={}
var budgets={}
var samples=PackedByteArray()
var fraction=0.
var accumulator=0.
var accumulated_frames=0
var status: Label
var status_until=0
var meters={}
var last_voice=0
var next_device_check=0
var last_discarded=0
var next_hint=0
var stats={"captured":0,"discarded":0,"sent":0,"relayed":0,"received":0,"queued":0,"dropped":0,"peak_out":0.0,"peak_in":0.0,"send_errors":0}

# Return a snapshot for the HUD. Never retain microphone PCM in diagnostics.
func indicator(id:int) -> Dictionary:
	var level=meters.get(id,0.0)
	var enabled=bool(outgoing) if id==room.uid else incoming.has(id)
	return {"state":"off" if not enabled else ("talking" if level>.012 else "silent"),"level":level if enabled else 0.0}

func diagnostics():
	var result=stats.duplicate()
	result["queue_ms"]={}
	for id in incoming:
		var player=incoming[id]
		if player.playing:
			var playback=player.get_stream_playback()
			if playback:result.queue_ms[id]=maxi(0,player.get_meta("capacity",0)-playback.get_frames_available())*1000.0/RATE
	return result


func setup(owner):
	room=owner
	room.g.add_child(self)
	apply_microphone()

func microphones() -> PackedStringArray:
	var devices=AudioServer.get_input_device_list()
	if not devices.has("Default"):devices.insert(0,"Default")
	return devices

func gain_db() -> float:
	var db=room.g.cfg.get_value("voice","gain_db",0.)
	return clampf(db,-12.,30.) if (db is int or db is float) and is_finite(db) else 0.

func preferred_microphone() -> String:
	return str(room.g.cfg.get_value("voice","input_device","Default"))

func resolved_microphone() -> String:
	var device=preferred_microphone()
	return device if microphones().has(device) else "Default"

func apply_microphone():
	mic_device=resolved_microphone()
	AudioServer.input_device=mic_device
	waiting_for_device=AudioServer.input_device!=mic_device

func select_microphone(device: String):
	if not microphones().has(device):return
	finish(false)
	room.g.cfg.set_value("voice","input_device",device)
	if not room.g.settings_editing:apply_microphone()
	room.g.save()

func allows(id: int):
	if not room.members.has(id) or room.members[id].watch:return false
	if not room.game:return true
	if not room.coop:return false
	var pawn=room.game.units.get(id)
	return pawn and pawn.body.hp>0

func team_available() -> bool:
	return not room.solo and room.active() and room.uid>0 and allows(room.uid)

func input(event: InputEvent,code: int):
	var g=room.g
	if code==0 or code!=g.key(g.TEAM_RADIO_KEY) or event.is_echo():return false
	var available=team_available()
	var toggle: bool=g.latch(g.TEAM_RADIO_KEY)
	if not event.pressed:
		if outgoing and not toggle:finish(available)
		return available
	if not available:return false
	if g.get_viewport().gui_get_focus_owner() is LineEdit:return false
	if code==-MOUSE_BUTTON_LEFT and (not room.game or g.pause_game.opened):return false
	if outgoing:
		if toggle:finish(true)
		return true
	apply_microphone()
	if not mic:setup_mic()
	capture.clear_buffer()
	fraction=0.
	accumulator=0.
	accumulated_frames=0
	samples.clear()
	last_discarded=capture.get_discarded_frames()
	last_voice=Time.get_ticks_msec()
	next_device_check=last_voice+1000
	next_hint=last_voice+300
	outgoing=TEAM_KEY
	mic.play()
	var stop_hint=("Bấm lại " if toggle else "Nhả ")+g.key_label(code)
	message("Đang nói • Đội  /  "+stop_hint+" để dừng",90.)
	return true

func setup_mic():
	bus=StringName("RadioMic"+str(get_instance_id()))
	AudioServer.add_bus()
	var index=AudioServer.bus_count-1
	AudioServer.set_bus_name(index,bus)
	capture=AudioEffectCapture.new()
	capture.buffer_length=.25
	AudioServer.add_bus_effect(index,capture)
	AudioServer.set_bus_mute(index,true)
	mic=AudioStreamPlayer.new()
	mic.stream=AudioStreamMicrophone.new()
	mic.bus=bus
	add_child(mic)

func finish(submit: bool):
	if not outgoing:return
	if submit:drain()
	outgoing=0
	meters.erase(room.uid)
	mic.stop()
	capture.clear_buffer()
	samples.clear()
	if is_instance_valid(status):status.hide()

func drain():
	# WASAPI switches devices on the audio thread after capture starts.
	if AudioServer.input_device!=mic_device:
		waiting_for_device=true
		capture.clear_buffer()
		return
	if waiting_for_device:
		waiting_for_device=false
		capture.clear_buffer()
		return
	var discarded=capture.get_discarded_frames()
	stats.discarded+=maxi(0,discarded-last_discarded)
	last_discarded=discarded
	var n=capture.get_frames_available()
	if n<=0:return
	encode(capture.get_buffer(n),AudioServer.get_mix_rate())

func encode(frames:PackedVector2Array,mix_rate:float):
	if not outgoing or not team_available():return
	stats.captured+=frames.size()
	var gain=db_to_linear(gain_db())
	var step=mix_rate/float(RATE)
	var peak=0.
	for frame in frames:
		accumulator+=(frame.x+frame.y)*.5
		accumulated_frames+=1
		fraction+=1.
		if fraction<step:continue
		fraction-=step
		var amplitude=accumulator/accumulated_frames*gain
		# Leave unity gain bit-compatible. Taper loud boosted samples before clipping.
		if gain>1. and absf(amplitude)>.8:
			amplitude=signf(amplitude)*(.8+.2*tanh((absf(amplitude)-.8)*5.))
		var value=roundi(clampf(amplitude,-1.,1.)*32767.)
		peak=maxf(peak,absf(value)/32768.)
		accumulator=0.
		accumulated_frames=0
		samples.append(value&255)
		samples.append((value>>8)&255)
		if samples.size()==SAMPLES*2:
			send_team(samples)
			samples=PackedByteArray()

	meters[room.uid]=peak
	stats.peak_in=maxf(peak,stats.peak_in)
	if peak>.012:last_voice=Time.get_ticks_msec()

func send_team(chunk: PackedByteArray):
	if not outgoing or not team_available():return
	stats.sent+=1
	if room.host:host_team(room.uid,room.epoch,chunk)
	elif room.upstream:packet(room.upstream,["ptt",room.epoch,chunk])

func packet(peer,data):
	# Keep ordered voice on its own ENet channel, independent of music and control.
	if peer.send(3,var_to_bytes(data),ENetPacketPeer.FLAG_RELIABLE)!=OK:stats.send_errors+=1

func host_team(sender: int,epoch: int,chunk: PackedByteArray):
	if epoch!=room.epoch or not allows(sender) or chunk.size()!=SAMPLES*2:return
	var allowance=budgets.get(sender,Vector2(room.age,18.))
	allowance.y=minf(18.,allowance.y+maxf(0.,room.age-allowance.x)*56.)
	allowance.x=room.age
	if allowance.y<1.:
		budgets[sender]=allowance
		return
	allowance.y-=1.
	budgets[sender]=allowance
	if not room.server_only and sender!=room.uid and allows(room.uid):play_team(sender,chunk)
	for peer in room.peers:
		var peer_id=room.peers[peer]
		if peer_id!=sender and allows(peer_id):
			stats.relayed+=1
			packet(peer,["voice",epoch,sender,chunk])

func play_team(sender: int,chunk: PackedByteArray):
	if sender==room.uid or not allows(room.uid) or not allows(sender) or chunk.size()!=SAMPLES*2:return
	stats.received+=1
	var stream=incoming.get(sender)
	if not is_instance_valid(stream):
		stream=AudioStreamPlayer.new()
		var generator=AudioStreamGenerator.new()
		generator.mix_rate=RATE
		# Reserve space for a short retransmission burst. Prefill stays at 40 ms.
		generator.buffer_length=.26
		stream.stream=generator
		stream.volume_db=-4.
		add_child(stream)
		incoming[sender]=stream
	stream.set_meta("last_packet",Time.get_ticks_msec())
	if not stream.playing:
		stream.play()
		var silence=PackedVector2Array()
		silence.resize(SAMPLES*2)
		var initial=stream.get_stream_playback()
		if not initial:
			stats.dropped+=1
			return
		stream.set_meta("capacity",initial.get_frames_available())
		initial.push_buffer(silence)
	var playback=stream.get_stream_playback()
	if not playback or not playback.can_push_buffer(SAMPLES):
		stats.dropped+=1
		return
	var peak=0.
	var frames=PackedVector2Array()
	frames.resize(SAMPLES)
	for i in SAMPLES:
		var level=chunk.decode_s16(i*2)/32768.
		peak=maxf(peak,absf(level))
		frames[i]=Vector2(level,level)
	if playback.push_buffer(frames):
		meters[sender]=peak
		stats.queued+=SAMPLES
		stats.peak_out=maxf(stats.peak_out,peak)
	else:stats.dropped+=1

func message(value: String,seconds: float=3.):
	var g=room.g
	if not is_instance_valid(status) or not status.is_inside_tree():
		status=g.label("",348,46,15)
		status.size.x=584
		status.clip_text=true
		status.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		status.add_theme_constant_override("outline_size",7)
		status.add_theme_color_override("font_outline_color",Color("101619"))
		status.z_index=10
	status.text=value
	status.show()
	status_until=Time.get_ticks_msec()+roundi(seconds*1000.)

func tick():
	if outgoing and not team_available():finish(false)
	if outgoing:drain()
	var now=Time.get_ticks_msec()
	if outgoing and now>=next_device_check:
		next_device_check=now+1000
		if not microphones().has(mic_device) or AudioServer.input_device!=mic_device:
			finish(false)
			message("Mất micro • Chọn lại thiết bị trong Cài đặt")
	if outgoing and now>=next_hint:
		next_hint=now+250
		var peak=meters.get(room.uid,0.)
		var text="Đang nói" if peak>.012 else "Mic bật • Im lặng"
		if now-last_voice>3000:
			text="Mic nhỏ • Tăng khuếch đại trong Cài đặt" if peak>0. else "Không có tín hiệu • Kiểm tra micro và quyền Windows"
		message(text+"   /   "+("Bấm lại " if room.g.latch(room.g.TEAM_RADIO_KEY) else "Nhả ")+room.g.key_label(room.g.key(room.g.TEAM_RADIO_KEY)),1.)
	for id in incoming.keys():
		var stream=incoming[id]
		if not allows(id) or not allows(room.uid) or now-int(stream.get_meta("last_packet"))>230:
			stream.stop()
			meters.erase(id)
			stream.queue_free()
			incoming.erase(id)
	if is_instance_valid(status) and now>=status_until:status.hide()

func reset():
	finish(false)
	meters.clear()
	for stream in incoming.values():
		stream.stop()
		stream.queue_free()
	incoming.clear()
	budgets.clear()
	if is_instance_valid(status):status.hide()

func _exit_tree():
	var index=AudioServer.get_bus_index(bus)
	if index>0:AudioServer.remove_bus(index)
