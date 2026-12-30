extends RefCounted

const MAX_TRACK_BYTES=24*1024*1024
const CHUNK_BYTES=960
const CHUNKS_PER_TICK=24
const TRANSFER_PERIOD=.050
const STATE_PERIOD=.40
const LIVE_RATE=16000
const LIVE_FRAMES=320

var owner_ref: WeakRef
var room:
	get:return owner_ref.get_ref()
var subscriptions={}
var source_file: FileAccess
var track_key=""
var token=0
var send_timer=0.
var state_timer=0.
var incoming=PackedByteArray()
var arrival_token=0
var arrival_size=0
var arrival_offset=0
var sample: AudioStream
var tap: AudioStreamPlayer
var tap_capture: AudioEffectCapture
var tap_bus: StringName
var live_source=false
var live_muted=false
var live_packet=PackedByteArray()
var live_sequence=0
var received_sequence=-1
var live_fraction=0.
var live_sum=0.
var live_input_frames=0

func _init(owner):
	owner_ref=weakref(owner)

func reset():
	stop_guest()
	stop_tap()
	subscriptions.clear()
	source_file=null
	track_key=""

func stop_guest():
	incoming=PackedByteArray()
	arrival_token=0
	arrival_size=0
	arrival_offset=0
	sample=null
	received_sequence=-1
	if is_instance_valid(room.g.radio):room.g.radio.stop_room_music()

func set_preference(on: bool):
	var key="share_room" if room.leader() else "listen_room"
	room.g.cfg.set_value("music",key,on)
	room.g.save()
	if not room.leader():
		announce()
		if not on:stop_guest()

func announce():
	if room.upstream and room.uid and not room.leader():
		room.send(room.upstream,["music_pref",room.g.cfg.get_value("music","listen_room",true)])

func preference(peer,msg):
	if msg.size()!=2 or not msg[1] is bool:return
	if msg[1]:subscriptions[peer]=0
	else:subscriptions.erase(peer)

# Only the dedicated owner needs the relay. Send each slice once per cursor.
func distribute(targets:Array,msg:Array,flags=ENetPacketPeer.FLAG_RELIABLE):
	if targets.is_empty():return
	if not room.host:
		room.upstream.send(2,var_to_bytes(["dj",targets,msg]),flags)
		return
	var payload=var_to_bytes(msg)
	for peer in targets:peer.send(2,payload,flags)

func send(peer,msg):
	distribute([peer],msg)

func update_track():
	var radio=room.g.radio
	var file=""
	if room.g.cfg.get_value("music","share_room",false) and radio.index>=0 and radio.index<=radio.tracks.size() and (radio.stereo.playing or radio.paused) and radio.stereo.stream:
		file=radio.source(radio.index)
	var key=file+str(radio.stereo.stream.get_instance_id()) if file!="" else ""
	if key==track_key:return
	track_key=key
	stop_tap()
	source_file=FileAccess.open(file,FileAccess.READ) if file!="" else null
	if source_file and source_file.get_length()>MAX_TRACK_BYTES:
		source_file=null
		live_source=true
	elif source_file and source_file.get_length()<44:source_file=null
	token+=1
	for peer in subscriptions:
		subscriptions[peer]=0
		send(peer,["music_stop"])

func tick(dt: float):
	if room.server_only or not room.leader():return
	update_track()
	if live_source:
		tick_live()
		return
	if not source_file or subscriptions.is_empty():return
	var total=source_file.get_length()
	var radio=room.g.radio
	send_timer-=dt
	state_timer-=dt
	var publish_state=state_timer<=0.
	var publish_chunk=send_timer<=0.
	if publish_state:state_timer=STATE_PERIOD
	if publish_chunk:send_timer=TRANSFER_PERIOD
	if not publish_state and not publish_chunk:return
	var groups={}
	for peer in subscriptions:
		var cursor=subscriptions[peer]
		if not groups.has(cursor):groups[cursor]=[]
		groups[cursor].append(peer)
	for cursor in groups:
		var targets=groups[cursor]
		var offset: int=cursor
		if publish_chunk and offset<total:
			if offset==0:distribute(targets,["music_offer",token,total])
			source_file.seek(offset)
			for i in range(CHUNKS_PER_TICK):
				if offset>=total:break
				var data=source_file.get_buffer(mini(CHUNK_BYTES,total-offset))
				if data.is_empty():break
				distribute(targets,["music_data",token,offset,data])
				offset+=data.size()
			for peer in targets:subscriptions[peer]=offset
		if offset==total and publish_state:distribute(targets,["music_state",token,radio.stereo.get_playback_position(),radio.paused])

func start_tap(radio):
	if not is_instance_valid(tap):
		tap_bus=StringName("SharedMusic"+str(room.g.get_instance_id()))
		AudioServer.add_bus()
		var index=AudioServer.bus_count-1
		AudioServer.set_bus_name(index,tap_bus)
		tap_capture=AudioEffectCapture.new()
		tap_capture.buffer_length=.25
		AudioServer.add_bus_effect(index,tap_capture)
		AudioServer.set_bus_volume_db(index,-80.)
		tap=AudioStreamPlayer.new()
		tap.bus=tap_bus
		radio.add_child(tap)
	tap.stream=radio.stereo.stream
	tap.play(radio.stereo.get_playback_position())

func stop_tap():
	live_source=false
	live_muted=false
	live_sequence=0
	live_fraction=0.
	live_sum=0.
	live_input_frames=0
	live_packet.clear()
	if is_instance_valid(tap):
		tap.stop()
		tap.queue_free()
		tap=null
		var index=AudioServer.get_bus_index(tap_bus)
		if index>0:AudioServer.remove_bus(index)

func tick_live():
	if subscriptions.is_empty():
		if is_instance_valid(tap):
			tap.stop()
			tap_capture.clear_buffer()
		return
	var radio=room.g.radio
	for peer in subscriptions:
		if subscriptions[peer]!=0:continue
		send(peer,["music_live",token,radio.paused])
		subscriptions[peer]=-1
	if radio.paused!=live_muted:
		live_muted=radio.paused
		for peer in subscriptions:send(peer,["music_live_pause",token,live_muted])
	if live_muted:
		if is_instance_valid(tap):
			tap.stream_paused=true
			tap_capture.clear_buffer()
		live_packet.clear()
		return
	if not is_instance_valid(tap) or not tap.playing:start_tap(radio)
	if tap.stream_paused:tap.stream_paused=false
	var position=radio.stereo.get_playback_position()
	if absf(tap.get_playback_position()-position)>.35:
		tap.seek(position)
		tap_capture.clear_buffer()
		live_packet.clear()
	var available=tap_capture.get_frames_available()
	if available<=0:return
	var frames=tap_capture.get_buffer(available)
	var step=AudioServer.get_mix_rate()/float(LIVE_RATE)
	for frame in frames:
		live_sum+=(frame.x+frame.y)*.5
		live_input_frames+=1
		live_fraction+=1.
		if live_fraction<step:continue
		live_fraction-=step
		var value=roundi(clampf(live_sum/live_input_frames,-1.,1.)*32767.)
		live_sum=0.
		live_input_frames=0
		live_packet.append(value&255)
		live_packet.append((value>>8)&255)
		if live_packet.size()!=LIVE_FRAMES*2:continue
		distribute(subscriptions.keys(),["music_pcm",token,live_sequence,live_packet],0)
		live_sequence+=1
		live_packet=PackedByteArray()

func receive(msg):
	if not room.g.cfg.get_value("music","listen_room",true):return
	match msg[0]:
		"music_stop":stop_guest()
		"music_live":
			if msg.size()!=3 or not msg[1] is int or msg[1]<=0 or not msg[2] is bool:return
			stop_guest()
			arrival_token=msg[1]
			room.g.radio.start_live_room_music(LIVE_RATE,msg[2])
		"music_live_pause":
			if msg.size()!=3 or msg[1]!=arrival_token or not msg[2] is bool:return
			room.g.radio.pause_live_room_music(msg[2])
		"music_pcm":
			if msg.size()!=4 or msg[1]!=arrival_token or not msg[2] is int or msg[2]<=received_sequence or not msg[3] is PackedByteArray or msg[3].size()!=LIVE_FRAMES*2:return
			received_sequence=msg[2]
			room.g.radio.feed_live_room_music(msg[3])
		"music_offer":
			if msg.size()!=3 or not msg[1] is int or msg[1]<=0 or not msg[2] is int or msg[2]<44 or msg[2]>MAX_TRACK_BYTES:return
			stop_guest()
			arrival_token=msg[1]
			arrival_size=msg[2]
		"music_data":
			if msg.size()!=4 or arrival_size==0 or msg[1]!=arrival_token or msg[2]!=arrival_offset or not msg[3] is PackedByteArray:return
			var data: PackedByteArray=msg[3]
			if data.is_empty() or data.size()>CHUNK_BYTES or arrival_offset+data.size()>arrival_size:return
			incoming.append_array(data)
			arrival_offset+=data.size()
			if arrival_offset==arrival_size:
				sample=room.g.radio.decode(incoming)
				incoming=PackedByteArray()
		"music_state":
			if msg.size()!=4 or msg[1]!=arrival_token or not sample or not msg[2] is float or not is_finite(msg[2]) or not msg[3] is bool:return
			room.g.radio.sync_room_music(sample,msg[2],msg[3])
