extends RefCounted

# Local monotonic timestamps. Link the two endpoints by epoch, peer and sequence.
const WIDTH=15
const LIMIT=120000
var data=PackedFloat64Array()
var active=false
var count=0
var filename=""
var next_ping=0
var previous_frame=0
var last_seq={}

func begin(room):
	if active or not room.game or room.solo:return
	data.resize(WIDTH*LIMIT)
	count=0
	next_ping=0
	previous_frame=0
	last_seq.clear()
	filename="user://network_%s_%d_%d_%d.csv"%["host" if room.host else "client",room.uid,room.epoch,Time.get_ticks_usec()]
	active=true

func record(kind,peer,seq,a=0.,b=0.,c=0.,pos=Vector3.ZERO,target=Vector3.ZERO,pose=0.,phase=0.):
	if count>=LIMIT:return
	var offset=count*WIDTH
	data[offset]=Time.get_ticks_usec()
	data[offset+1]=kind
	data[offset+2]=peer
	data[offset+3]=seq
	data[offset+4]=a
	data[offset+5]=b
	data[offset+6]=c
	data[offset+7]=pos.x
	data[offset+8]=pos.y
	data[offset+9]=pos.z
	data[offset+10]=target.x
	data[offset+11]=target.y
	data[offset+12]=target.z
	data[offset+13]=pose
	data[offset+14]=phase
	count+=1

func packet(room,peer,msg,sending,size):
	if not msg is Array or msg.size()<3 or not msg[0] is String or not msg[1] is int or msg[1]!=room.epoch:return
	if msg[0]=="play_control":
		if msg.size()!=4 or not msg[3] is Array or msg[3].size()<3 or msg[3][0]!="control" or msg[3][1]!=room.epoch:return
		msg=msg[3]
	var index=["control","state","bots"].find(msg[0])
	if index<0 or (index==1 and msg.size()!=7):return
	var seq=msg[6] if index==1 else msg[2]
	if not seq is int:return
	var id=room.peers.get(peer,0) if room.host else room.uid
	var kind=10+2*index+int(sending)
	var key=kind*100+id
	var prior=last_seq.get(key,seq-1)
	last_seq[key]=maxi(prior,seq)
	record(kind,id,seq,size,seq-prior,room.epoch)

func frame(room,start):
	if count>=LIMIT:
		stop()
		return
	var now=Time.get_ticks_usec()
	var game=room.game
	var seq=game.host_tick if room.host else game.last_tick
	record(1,room.uid,seq,now-start,start-previous_frame if previous_frame else 0,Engine.max_fps)
	previous_frame=start
	if now>=next_ping:
		next_ping=now+500000
		for peer in room.peers.keys() if room.host else [room.upstream]:
			if peer and peer.get_state()==ENetPacketPeer.STATE_CONNECTED:
				record(2,room.peers.get(peer,room.uid),seq,peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME),peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME_VARIANCE))
	for pawn in game.units.values():
		var m=pawn.render_motion
		var goal=pawn.base if room.host else pawn.dest
		record(3,pawn.id,seq,m.times.size(),pawn.base.distance_to(goal),pawn.jump,pawn.base,goal,pawn.crouch,pawn.body.hp)
	if room.coop and room.g.squad:
		for i in room.g.squad.units.size():
			var bot=room.g.squad.units[i]
			var m=null if room.host else game.bot_motion[i]
			var pos=bot.actor.position
			var goal=pos if not m or m.positions.is_empty() else m.positions.back()
			record(4,-i-1,seq if room.host else game.last_bots,0 if not m else m.times.size(),pos.distance_to(goal),bot.visual_jump,pos,goal,bot.crouched,bot.phase)

func stop():
	if not active and count==0:return ""
	active=false
	var file=FileAccess.open(filename,FileAccess.WRITE)
	if not file:
		push_error("Không ghi được báo cáo mạng "+filename)
		return ""
	file.store_line("us,kind,peer,seq,a,b,c,x,y,z,target_x,target_y,target_z,pose,phase")
	for i in count:
		var row=PackedStringArray()
		for j in WIDTH:row.append(str(data[i*WIDTH+j]))
		file.store_csv_line(row)
	file.close()
	data.clear()
	count=0
	var path=ProjectSettings.globalize_path(filename)
	print("NETWORK_TRACE ",path)
	return path
