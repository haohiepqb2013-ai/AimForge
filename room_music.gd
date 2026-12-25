extends RefCounted

const MAX_TRACK_BYTES=24*1024*1024
const CHUNK_BYTES=960
const CHUNKS_PER_TICK=8
const TRANSFER_PERIOD=.050
const STATE_PERIOD=.40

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

func _init(owner):
	owner_ref=weakref(owner)

func reset():
	stop_guest()
	subscriptions.clear()
	source_file=null
	track_key=""

func stop_guest():
	incoming=PackedByteArray()
	arrival_token=0
	arrival_size=0
	arrival_offset=0
	sample=null
	if is_instance_valid(room.g.radio):room.g.radio.stop_room_music()

func set_preference(on: bool):
	var key="share_room" if room.host else "listen_room"
	room.g.cfg.set_value("music",key,on)
	room.g.save()
	if not room.host:
		announce()
		if not on:stop_guest()

func announce():
	if room.upstream and room.uid:
		room.send(room.upstream,["music_pref",room.g.cfg.get_value("music","listen_room",true)])

func preference(peer,msg):
	if msg.size()!=2 or not msg[1] is bool:return
	if msg[1]:subscriptions[peer]=0
	else:subscriptions.erase(peer)

func send(peer,msg):
	peer.send(2,var_to_bytes(msg),ENetPacketPeer.FLAG_RELIABLE)

func update_track():
	var radio=room.g.radio
	var file=""
	if room.game and room.g.cfg.get_value("music","share_room",false) and radio.index>0 and radio.index<=radio.tracks.size() and (radio.stereo.playing or radio.paused) and radio.stereo.stream:
		file=radio.source(radio.index)
	var key=file+str(radio.stereo.stream.get_instance_id()) if file!="" else ""
	if key==track_key:return
	track_key=key
	source_file=FileAccess.open(file,FileAccess.READ) if file!="" else null
	if source_file and (source_file.get_length()<44 or source_file.get_length()>MAX_TRACK_BYTES):source_file=null
	token+=1
	for peer in subscriptions:
		subscriptions[peer]=0
		send(peer,["music_stop"])

func tick(dt: float):
	if not room.host:return
	update_track()
	if not source_file or subscriptions.is_empty():return
	var total=source_file.get_length()
	var radio=room.g.radio
	send_timer-=dt
	state_timer-=dt
	var publish_state=state_timer<=0.
	var publish_chunk=send_timer<=0.
	if publish_state:state_timer=STATE_PERIOD
	if publish_chunk:send_timer=TRANSFER_PERIOD
	for peer in subscriptions:
		var offset: int=subscriptions[peer]
		if publish_chunk and offset<total:
			if offset==0:send(peer,["music_offer",token,total])
			source_file.seek(offset)
			for i in range(CHUNKS_PER_TICK):
				if offset>=total:break
				var data=source_file.get_buffer(mini(CHUNK_BYTES,total-offset))
				if data.is_empty():break
				send(peer,["music_data",token,offset,data])
				offset+=data.size()
			subscriptions[peer]=offset
		if offset==total and publish_state:send(peer,["music_state",token,radio.stereo.get_playback_position(),radio.paused])

func receive(msg):
	if not room.g.cfg.get_value("music","listen_room",true):return
	match msg[0]:
		"music_stop":stop_guest()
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
