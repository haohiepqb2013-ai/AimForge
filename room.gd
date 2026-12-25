extends RefCounted
# ENet channels: ordered room/actions and unreliable sequenced controls/state.
const MatchScript=preload("res://net_match.gd")
const LIMIT=5
const VERSION=27
const DRILLS=["Flick / Chuyển tâm","Tracking / Bám mục tiêu","Peek / Giữ góc","Duel / Đấu phản xạ"]
var drill=-1
var drill_players=0
const Coop=preload("res://coop.gd")
var coop=false
var stage_index=0
var level=2
var revision=0
var result={}
var replay_requested=false
var previous_stage=-1
var g
var wire
var host=false
var upstream
var uid=0
var serial=1
var peers={}
var pending={}
var members={}
var game
var layout
var scene=0
var source=""
var title=""
var allow=true
var watching=false
var nickname="Player"
var address="127.0.0.1"
var port=27711
var tag="Forge"
var secret=""
var notice
var fields={}
var age=0.
var epoch=0
var duration=60
var selection=0
var crypto=Crypto.new()
var music
var voice

func _init(owner):
	g=owner
	music=preload("res://room_music.gd").new(self)
	voice=preload("res://room_voice.gd").new()
	voice.setup(self)

func active():
	return wire!=null

func close():
	voice.reset()
	music.reset()
	if wire:
		if host:broadcast(["bye","Chủ phòng đã đóng phòng."])
		elif upstream and uid:send(upstream,["leave"])
		wire.flush()
		wire.destroy()
	wire=null
	game=null
	end_trial()
	coop=false
	drill=-1
	result.clear()
	replay_requested=false
	revision=0
	upstream=null
	members.clear()
	pending.clear()
	peers.clear()
	layout=null
	source=""
	secret=""
	uid=0
	host=false
	age=0.
	fields.clear()

func send(peer,msg,fast=false):
	peer.send(int(fast),var_to_bytes(msg),0 if fast else ENetPacketPeer.FLAG_RELIABLE)

func broadcast(msg,fast=false):
	for peer in peers:send(peer,msg,fast)

func proof(salt):
	return crypto.hmac_digest(HashingContext.HASH_SHA256,("AF11/"+secret).to_utf8_buffer(),salt)

func field(key,caption,value,x,y,w,limit):
	g.label(caption,x,y,16,g.DIM)
	var node=LineEdit.new()
	node.position=Vector2(x,y+28)
	node.size=Vector2(w,42)
	node.max_length=limit
	node.text=str(value)
	node.secret=key=="secret"
	node.add_theme_font_size_override("font_size",18)
	g.ui.add_child(node)
	fields[key]=node

func check(caption,x,y,on):
	var b=CheckButton.new()
	b.position=Vector2(x,y)
	b.size=Vector2(418,46)
	b.button_pressed=on
	b.text=caption
	b.add_theme_font_size_override("font_size",17)
	g.ui.add_child(b)
	return b

func open(message=""):
	close()
	g.shell(7,"")
	g.label("Phòng Online",62,102,32)
	g.label("DUEL  +  CO-OP     /     LAN",917,117,16,g.accent)
	g.panel(62,172,544,431)
	g.panel(626,172,592,431)
	g.label("01    Thông tin phòng",90,196,21,g.accent)
	field("nick","Tên của bạn",nickname,90,252,484,18)
	field("tag","ID phòng",tag,90,343,484,32)
	field("secret","Mật khẩu  •  có thể để trống","",90,434,484,64)
	field("port","Cổng UDP",port,90,517,145,5)
	g.label("Dùng cùng cổng trên các máy",254,552,16,g.DIM)
	g.label("02    Tạo phòng     /     2–5 người",656,196,21,g.accent)
	fields.allow=check("Cho phép tối đa 5 khán giả",656,240,allow)
	g.btn("Tạo phòng",656,290,530,connect_room.bind(true),true)
	g.panel(656,357,530,1,g.DIM)
	field("ip","Hoặc nhập IPv4 máy chủ để tham gia",address,656,381,530,45)
	fields.watch=check("Tham gia với vai trò khán giả",656,458,watching)
	g.btn("Vào phòng",656,519,530,connect_room.bind(false))
	notice=g.label(message,64,623,17,Color("ffc17e"))
	g.hint_line.text="Chỉ kết nối với bạn bè tin cậy. Dùng IP LAN hoặc IP mạng ảo của chủ phòng. 127.0.0.1 chỉ dùng trên cùng máy."

func connect_room(as_host):
	nickname=fields.nick.text.strip_edges()
	tag=fields.tag.text.strip_edges()
	secret=fields.secret.text
	port=int(fields.port.text) if fields.port.text.is_valid_int() else 0
	address=fields.ip.text.strip_edges()
	allow=fields.allow.button_pressed
	watching=fields.watch.button_pressed
	if nickname=="" or tag=="" or port<1024 or port>65535 or (not as_host and (not address.is_valid_ip_address() or ":" in address)):
		notice.text="Kiểm tra tên, ID phòng, địa chỉ IP và cổng từ 1024 đến 65535."
		return
	host=as_host
	wire=ENetConnection.new()
	if host:
		if wire.create_host_bound("127.0.0.1" if g.testing else "0.0.0.0",port,14,4)!=OK:
			wire=null
			open("Không mở được cổng UDP. Thử cổng khác.")
			return
		uid=1
		serial=1
		members[1]={"name":nickname,"skin":g.visual("Skin"),"watch":false,"ready":true}
		duration=int(g.opt("Seconds"))
		select_map(int(g.opt("Scene")))
	else:
		if wire.create_host(1,4)==OK:upstream=wire.connect_to_host(address,port,4)
		if not upstream:
			wire=null
			open("Không thể tạo kết nối.")
			return
		g.shell(7,"")
		g.label("Đang kết nối tới %s  •  %s"%[address,port],180,275,24)
		g.btn("Hủy",180,352,220,open)
	fields.clear()

func select_map(i,practice: int=-1):
	if game or not host:return
	var data=null
	var raw=""
	if i>=g.MAPS.size():
		raw=FileAccess.get_file_as_string("res://examples/harbor.json") if i==g.MAPS.size() else g.maps.read_entry(i-g.MAPS.size()-1)
		data=g.maps.parse(raw)
		if data and data.terrain and practice<0:
			lobby("Chọn Vượt ải Co-op để dùng Nhà xe 07.")
			return
		if not data:
			lobby("Map không hợp lệ. Hãy kiểm tra lại trong Kho map.")
			return
	drill=practice
	coop=drill>=0
	layout=data
	source=raw
	scene=data.theme if data else i
	title=data.doc.name if data else g.MAPS[i]
	selection=i
	reset_ready()

func reset_ready():
	revision+=1
	replay_requested=false
	for id in members:members[id].ready=id==1
	update_room()

func count_role(watch):
	var n=0
	for m in members.values():
		if m.watch==watch:n+=1
	return n

func can_start():
	if not host or game or count_role(false)<2 or count_role(false)>LIMIT:return false
	for m in members.values():
		if not m.watch and not m.ready:return false
	return true

func ready_up():
	send(upstream,["ready",not members[uid].ready,revision])

func update_room():
	broadcast(["list",members,title,allow,duration,settings(),revision])
	if not game:
		if not result.is_empty():summary()
		else:lobby()
		if replay_requested and can_start():launch()

func lobby(note=""):
	g.shell(7,"")
	g.label("Phòng  /  "+tag,60,101,27)
	g.label("UDP  %d     •     "%port+("Tập chung Co-op" if drill>=0 else ("Vượt ải Co-op" if coop else "%d giây     •     Duel Online"%duration)),841,111,17,g.accent)
	g.panel(60,165,636,490)
	g.panel(716,165,504,490)
	g.label("NGƯỜI CHƠI   %d / 5          KHÁN GIẢ   %d / %d"%[count_role(false),count_role(true),5 if allow else 0],88,192,16,g.accent)
	var y=238
	for id in members:
		var m=members[id]
		g.label("#%d   %s%s"%[id,m.name,"  (bạn)" if uid==id else ""],88,y,17)
		g.label("Chủ phòng" if id==1 else ("Khán giả" if m.watch else ("Sẵn sàng" if m.ready else "Đang chờ")),523,y,16,g.accent if m.ready else g.DIM)
		y+=40
	if host:
		g.btn("Duel Online",747,185,136,select_map.bind(selection),not coop,39)
		g.btn("Tập chung",892,185,143,select_map.bind(selection,maxi(0,drill)),drill>=0,39)
		g.btn("Vượt ải Co-op",1044,185,143,select_trial.bind(stage_index),coop and drill<0,39)
	else:g.label("BÀI TẬP" if drill>=0 else ("NHIỆM VỤ" if coop else "BẢN ĐỒ"),747,193,16,g.accent)
	if coop and drill<0:trial_picker()
	elif host:
		var picker=OptionButton.new()
		for n in g.MAPS:picker.add_item(n)
		picker.add_item("JSON   /   Harbor")
		for m in g.maps.entries:picker.add_item("JSON   /   "+m.name)
		picker.fit_to_longest_item=false
		picker.clip_text=true
		picker.select(selection)
		picker.position=Vector2(747,236)
		picker.size=Vector2(440,49)
		picker.item_selected.connect(select_map.bind(drill))
		g.ui.add_child(picker)
	else:g.label(title.left(32),747,236,20)
	if host:
		var ips=[]
		for ip in IP.get_local_addresses():
			if ":" not in ip and ip!="127.0.0.1" and not ip.begins_with("169.254."):ips.append(ip)
		if not ips.is_empty():
			var ip_line=g.label("IPv4   •   "+", ".join(ips).left(48),747,447,14,g.accent)
			ip_line.mouse_filter=Control.MOUSE_FILTER_STOP
			ip_line.tooltip_text="\n".join(ips)
	if drill>=0:practice_picker()
	elif not coop:g.label("Người sống cuối cùng thắng.
Khi bị hạ, dùng Q / E để theo dõi
hoặc V để chuyển sang bay tự do.",747,325,18,g.DIM)
	if host:
		var b=g.btn("Bắt đầu" if can_start() else "Chờ đủ người sẵn sàng",747,484,440,launch,true)
		b.disabled=not can_start()
	elif not members[uid].watch:
		g.btn("Hủy sẵn sàng" if members[uid].ready else "Sẵn sàng",747,484,440,ready_up,true)
	else:g.label("Bạn sẽ vào xem khi trận bắt đầu.",747,488,18,g.accent)
	g.btn("Đóng phòng" if host else "Rời phòng",747,548,440,open)
	var music_key="share_room" if host else "listen_room"
	var music_toggle=check("Chia sẻ bài đang phát" if host else "Nghe nhạc của chủ phòng",747,599,g.cfg.get_value("music",music_key,not host))
	if host:
		music_toggle.size.x=287.
		g.btn("Phát / dừng",1045,600,141,g.radio.toggle,false,42)
		g.tip(music_toggle,"Chia sẻ bài có sẵn hoặc tệp đã nhập trong sảnh và trong trận. Bài lớn phát trực tiếp. F7 phát hoặc tạm dừng.")
	music_toggle.toggled.connect(music.set_preference)
	notice=g.label(note,747,417,15,Color("ffc17e"))
	g.hint_line.text="%s để nói với đội trong sảnh và trận co-op."%g.radio_key_hint(g.TEAM_RADIO_KEY)

func load_msg():
	return ["load",epoch,scene,source,duration,settings()]

func launch():
	if not can_start():return
	result.clear()
	replay_requested=false
	drill_players=count_role(false)
	epoch+=1
	broadcast(load_msg())
	wire.flush()
	begin()

func begin():
	if coop and drill<0:
		previous_stage=g.mission.selected
		g.mission.selected=stage_index
		g.mission.prepare()
		g.mission.options["Bot level"]=level-1
	game=Coop.new(g) if coop else MatchScript.new(g)
	g.start(4)
	if not host:send(upstream,["loaded",epoch])

func finish(note):
	game=null
	end_trial()
	if host:
		broadcast(["end",note])
		reset_ready()
	lobby(note)

func refuse(peer,why):
	pending.erase(peer)
	send(peer,["bye",why])
	peer.peer_disconnect_later()

func remove_peer(peer):
	music.subscriptions.erase(peer)
	pending.erase(peer)
	if not peers.has(peer):return
	var id=peers[peer]
	peers.erase(peer)
	members.erase(id)
	if game:game.depart(id)
	update_room()

func accept_join(peer,p):
	if not pending.has(peer):return
	if p.size()!=7 or not p[6] is int or p[0]!="join" or p[1]!=VERSION or not p[2] is String or not p[3] is PackedByteArray or not p[4] is String or not p[5] is bool:
		refuse(peer,"Cần cùng bản AimForge (giao thức %d)."%VERSION)
		return
	if p[2]!=tag or p[3].size()!=32 or not crypto.constant_time_compare(proof(pending[peer][0]),p[3]):
		refuse(peer,"Sai ID phòng hoặc mật khẩu.")
		return
	var nick=p[4].strip_edges()
	var watch=p[5]
	if nick=="" or nick.length()>18 or "\n" in nick or "\r" in nick:
		refuse(peer,"Tên người chơi không hợp lệ.")
		return
	if watch and not allow:
		refuse(peer,"Phòng tắt khán giả.")
		return
	if game and not watch:
		refuse(peer,"Trận đã bắt đầu. Hãy vào xem hoặc chờ lượt sau.")
		return
	if count_role(watch)>=LIMIT:
		refuse(peer,"Đã đủ 5 khán giả." if watch else "Đã đủ 5 người chơi.")
		return
	pending.erase(peer)
	serial+=1
	peers[peer]=serial
	members[serial]={"name":nick,"skin":clampi(p[6],0,3),"watch":watch,"ready":false}
	send(peer,["ok",serial])
	update_room()
	if game:
		send(peer,load_msg())
		if coop:game.sync_floor(peer)
		game.sync_loose_weapons(peer)

func receive(peer,p):
	if not p is Array or p.is_empty() or not p[0] is String:return
	if host:
		if not peers.has(peer):
			accept_join(peer,p)
			return
		var id=peers[peer]
		if p[0]=="ptt":
			if p.size()==3 and p[1] is int and p[2] is PackedByteArray:voice.host_team(id,p[1],p[2])

		elif p[0]=="music_pref":music.preference(peer,p)
		elif p[0]=="leave":
			remove_peer(peer)
			peer.peer_disconnect_later()
		elif not members[id].watch:
			if game:
				if p.size()>=2 and p[1]==epoch:game.receive_input(id,p)
			elif p.size()==3 and p[0]=="ready" and p[1] is bool and p[2]==revision:
				members[id].ready=p[1]
				update_room()
		return
	match p[0]:
		"salt":
			if uid==0 and p.size()==2 and p[1] is PackedByteArray:
				send(upstream,["join",VERSION,tag,proof(p[1]),nickname,watching,g.visual("Skin")])
				secret=""
		"bye":open(p[1])
		"ok":
			uid=p[1]
			music.announce()
		"voice":
			if p.size()==4 and p[1]==epoch and p[2] is int and p[3] is PackedByteArray:voice.play_team(p[2],p[3])
		"music_offer","music_data","music_state","music_stop","music_live","music_live_pause","music_pcm":
			if uid and peer==upstream:music.receive(p)
		"list":
			members=p[1]
			title=p[2]
			allow=p[3]
			duration=p[4]
			revision=p[6]
			if not apply_settings(p[5]):
				open("Cấu hình ải hoặc sân khác Host. Cập nhật cùng bản.")
				return
			if game:
				for id in game.units.keys():
					if not members.has(id):game.depart(id)
			elif result.is_empty():lobby()
			else:summary()
		"load":
			result.clear()
			epoch=p[1]
			scene=p[2]
			source=p[3]
			duration=p[4]
			if not apply_settings(p[5]):
				open("Không tải được cấu hình ải.")
				return
			if not coop or drill>=0:layout=null if source=="" else g.maps.parse(source)
			if (source!="" and (not layout or (layout.terrain and drill<0))) or scene<0 or scene>=g.MAPS.size():
				open("Không đọc được map của chủ phòng.")
			else:begin()
		"end":finish(p[1])
		"result":
			if game and coop and p[1]==epoch:complete(p[2])
		"lobby":
			if not game and p[1]==epoch:
				result.clear()
				lobby()
		"state","fx","visual_hit","bots","blast","impact","floor","cue","loose","taunt","drill","intel":
			if game and p[1]==epoch:game.receive_state(p)

func tick(dt):
	if not wire:return
	age+=dt
	if not host and not uid and age>12.:
		open("Hết thời gian kết nối. Kiểm tra IP, UDP, mạng ảo và tường lửa.")
		return
	for i in 128:
		var ev=wire.service(0)
		if ev[0]==ENetConnection.EVENT_NONE:break
		var peer=ev[1]
		match ev[0]:
			ENetConnection.EVENT_CONNECT:
				if host:
					var salt=crypto.generate_random_bytes(24)
					pending[peer]=[salt,age+10.]
					send(peer,["salt",salt])
			ENetConnection.EVENT_RECEIVE:
				var raw=peer.get_packet()
				if raw.size()<=(2048 if host else 2200000):receive(peer,bytes_to_var(raw))
			ENetConnection.EVENT_DISCONNECT:
				if host:remove_peer(peer)
				else:open("Đã mất kết nối tới chủ phòng.")
			ENetConnection.EVENT_ERROR:
				open("Kết nối UDP gặp lỗi.")
		if not active():return
	for peer in pending.keys():
		if pending[peer][1]<age:refuse(peer,"Hết hạn đăng nhập.")
	if game:game.tick(dt)
	if active():
		music.tick(dt)
		voice.tick()
	if active():wire.flush()

func end_trial():
	if previous_stage>=0:
		g.mission.leave()
		g.mission.selected=previous_stage
		previous_stage=-1

func ensure_trial(stage):
	if stage.map is String and not g.mission.maps.has(stage.map):
		var data=g.maps.mission_map(stage.map)
		if not data:return false
		g.mission.maps[stage.map]=data
	return true

func configure_trial(index,lv):
	var stage=g.mission.trials[index]
	if not ensure_trial(stage):return
	coop=true
	drill=-1
	level=lv
	stage_index=index
	layout=g.mission.maps.get(stage.map)
	source=""
	scene=layout.theme if layout else int(stage.map)
	title=g.mission.map_name(stage)

func select_trial(index):
	if not host or game or index<0 or index>=g.mission.trials.size():return
	configure_trial(index,level)
	reset_ready()

func choose_level(lv):
	if not host or game or not coop or lv<1 or lv>5:return
	level=lv
	reset_ready()

# Peers use the same built-in mission and collision data, never a remote file path.
var signatures={}
func signature(stage):
	if not ensure_trial(stage):return ""
	if not signatures.has(stage.id):
		var data=g.mission.maps.get(stage.map)
		var geometry=data.doc if data else JSON.parse_string(FileAccess.get_file_as_string("res://art/routes.json"))[int(stage.map)]
		signatures[stage.id]=JSON.stringify([stage,geometry]).sha256_text()
	return signatures[stage.id]

func settings():
	if drill>=0:return ["practice",drill,drill_players]
	if not coop:return []
	var stage=g.mission.trials[stage_index]
	return [stage.id,stage.map,level,signature(stage)]

func apply_settings(spec):
	if not spec is Array:return false
	drill=-1
	if spec.size()==3 and spec[0]=="practice" and spec[1] is int and spec[1]>=0 and spec[1]<DRILLS.size() and spec[2] is int and spec[2]>=0 and spec[2]<=LIMIT:
		drill=spec[1]
		drill_players=spec[2]
		coop=true
		return true
	if spec.is_empty():
		coop=false
		return true
	if spec.size()!=4 or not spec[2] is int or spec[2]<1 or spec[2]>5:return false
	for i in g.mission.trials.size():
		var stage=g.mission.trials[i]
		if stage.id==spec[0] and stage.map==spec[1] and signature(stage)==spec[3]:
			configure_trial(i,spec[2])
			return true
	return false

func best_key():
	return "best_%s_lv%d_ms"%[g.mission.trials[stage_index].id,level]

func best():
	var n=g.cfg.get_value("coop",best_key(),0)
	return n if n is int and n>0 else 0

func practice_picker():
	if host:
		var picker=OptionButton.new()
		for name in DRILLS:picker.add_item(name)
		picker.select(drill)
		picker.position=Vector2(747,294)
		picker.size=Vector2(440,42)
		picker.item_selected.connect(select_drill)
		g.ui.add_child(picker)
	else:g.label(DRILLS[drill],747,294,20,g.accent)
	g.label("Đạn trúng đồng đội • Hồi sinh sau 3 giây",747,355,16,g.DIM)

func select_drill(index):
	if not host or game or not coop or drill<0 or index<0 or index>=DRILLS.size():return
	drill=index
	reset_ready()

func trial_picker():
	var stage=g.mission.trials[stage_index]
	if host:
		var picker=OptionButton.new()
		for i in g.mission.trials.size():
			picker.add_item("%02d    /    %s"%[i+1,g.mission.trials[i].name])
		picker.select(stage_index)
		picker.position=Vector2(747,236)
		picker.size=Vector2(440,42)
		picker.item_selected.connect(select_trial)
		g.ui.add_child(picker)
	else:g.label(stage.name,747,237,21)
	g.label("%s    /    %d địch    /    AI Lv %d"%[title,stage.enemies.count,level],747,289,17,g.accent)
	if host:
		for i in 5:
			g.btn("Lv %d"%(i+1),747+i*89,324,82,choose_level.bind(i+1),level==i+1,37)
	else:g.label("Một mạng mỗi người    •    Q / E theo dõi",747,329,16,g.DIM)
	g.label("Kỷ lục đội   /   "+(g.mission.stamp(best()) if best() else "Chưa hoàn thành"),747,378,16,g.DIM)
	g.label("Hạ hết địch • Thu 2 hồ sơ trong lều • Có đạn lạc" if stage.objective.type=="intel" else "Đạn có thể trúng đồng đội",747,399,13,g.DIM)

func complete(report):
	if host:broadcast(["result",epoch,report])
	game=null
	end_trial()
	result=report
	if report.won and report.scores.has(uid) and (not best() or report.ms<best()):
		g.cfg.set_value("coop",best_key(),report.ms)
		g.save()
	if host:reset_ready()
	else:summary()

func replay():
	if host:
		replay_requested=true
		if can_start():launch()
		else:summary()
	else:ready_up()

func return_lobby():
	result.clear()
	if host:
		broadcast(["lobby",epoch])
		reset_ready()
	else:
		if members[uid].ready:ready_up()
		lobby()

func summary():
	g.shell(7,"")
	var stage=g.mission.trials[stage_index]
	g.label("VƯỢT ẢI CO-OP     /     %s     /     AI Lv %d"%[stage.name,level],150,108,19,g.accent)
	g.label("Qua ải" if result.won else "Thất bại",148,154,42,g.accent if result.won else Color("ffbc78"))
	g.label("%s    •    %s    •    Hạ %d / %d địch"%[title,g.mission.stamp(result.ms),result.cleared,stage.enemies.count],151,222,19)
	g.panel(150,280,980,251,g.PANEL)
	g.label("THÀNH VIÊN",180,295,15,g.DIM)
	g.label("HẠ GỤC",960,295,15,g.DIM)
	var y=334
	for id in result.scores:
		var row=result.scores[id]
		g.label(row[0]+("    (bạn)" if uid==id else ""),180,y,18)
		g.label(str(row[1]),984,y,19,g.accent)
		y+=37
	if host:
		g.btn("Chờ đồng đội" if replay_requested else "Chơi lại",150,570,232,replay,true)
		g.btn("Host đổi ải",400,570,233,return_lobby)
	elif not members[uid].watch:
		g.btn("Hủy sẵn sàng" if members[uid].ready else "Chơi lại",150,570,232,replay,true)
	g.btn("Về phòng",900,570,230,return_lobby)
	g.hint_line.text="Chơi lại khi chủ phòng và tất cả thành viên cùng xác nhận. Khán giả không cần xác nhận."
