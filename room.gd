extends RefCounted
# ENet channels: ordered room/actions and unreliable sequenced controls/state.
const MatchScript=preload("res://net_match.gd")
const LIMIT=5
const VERSION=13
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

func _init(owner):
	g=owner

func active():
	return wire!=null

func close():
	if wire:
		if host:broadcast(["bye","Chủ phòng đã đóng phòng."])
		elif upstream and uid:send(upstream,["leave"])
		wire.flush()
		wire.destroy()
	wire=null
	game=null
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
	g.label("ĐẤU TỰ DO     /     LAN  +  VPN",917,117,16,g.accent)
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
		if wire.create_host_bound("127.0.0.1" if g.testing else "0.0.0.0",port,14,2)!=OK:
			wire=null
			open("Không mở được cổng UDP. Thử cổng khác.")
			return
		uid=1
		serial=1
		members[1]={"name":nickname,"watch":false,"ready":true}
		duration=int(g.opt("Seconds"))
		select_map(int(g.opt("Scene")))
	else:
		if wire.create_host(1,2)==OK:upstream=wire.connect_to_host(address,port,2)
		if not upstream:
			wire=null
			open("Không thể tạo kết nối.")
			return
		g.shell(7,"")
		g.label("Đang kết nối tới %s  •  %s"%[address,port],180,275,24)
		g.btn("Hủy",180,352,220,open)
	fields.clear()

func select_map(i):
	var data=null
	var raw=""
	if i>=g.MAPS.size():
		raw=FileAccess.get_file_as_string("res://examples/harbor.json") if i==g.MAPS.size() else g.maps.read_entry(i-g.MAPS.size()-1)
		data=g.maps.parse(raw)
		if data and data.terrain:
			lobby("Map địa hình hiện dùng trong Duel ngoại tuyến và Vượt ải.")
			return
		if not data:
			lobby("Map không hợp lệ. Hãy kiểm tra lại trong Kho map.")
			return
	layout=data
	source=raw
	scene=data.theme if data else i
	title=data.doc.name if data else g.MAPS[i]
	selection=i
	reset_ready()

func reset_ready():
	for id in members:members[id].ready=id==1
	update_room()

func count_role(watch):
	var n=0
	for m in members.values():
		if m.watch==watch:n+=1
	return n

func can_start():
	if not host or game or count_role(false)<2:return false
	for m in members.values():
		if not m.watch and not m.ready:return false
	return true

func ready_up():
	send(upstream,["ready",not members[uid].ready])

func update_room():
	broadcast(["list",members,title,allow,duration])
	if not game:lobby()

func lobby(note=""):
	g.shell(7,"")
	g.label("Phòng  /  "+tag,60,101,27)
	g.label("UDP  %d     •     %d giây     •     Đấu tự do"%[port,duration],841,111,17,g.accent)
	g.panel(60,165,636,490)
	g.panel(716,165,504,490)
	g.label("NGƯỜI CHƠI   %d / 5          KHÁN GIẢ   %d / %d"%[count_role(false),count_role(true),5 if allow else 0],88,192,16,g.accent)
	var y=238
	for id in members:
		var m=members[id]
		g.label("#%d   %s%s"%[id,m.name,"  (bạn)" if uid==id else ""],88,y,17)
		g.label("Chủ phòng" if id==1 else ("Khán giả" if m.watch else ("Sẵn sàng" if m.ready else "Đang chờ")),523,y,16,g.accent if m.ready else g.DIM)
		y+=40
	g.label("BẢN ĐỒ",747,197,16,g.accent)
	if host:
		var picker=OptionButton.new()
		for n in g.MAPS:picker.add_item(n)
		picker.add_item("JSON   /   Harbor")
		for m in g.maps.entries:picker.add_item("JSON   /   "+m.name)
		picker.fit_to_longest_item=false
		picker.clip_text=true
		picker.select(selection)
		picker.position=Vector2(747,236)
		picker.size=Vector2(440,49)
		picker.item_selected.connect(select_map)
		g.ui.add_child(picker)
	else:g.label(title.left(32),747,236,20)
	if host:
		var ips=[]
		for ip in IP.get_local_addresses():
			if ":" not in ip and ip!="127.0.0.1" and not ip.begins_with("169.254."):ips.append(ip)
		if not ips.is_empty():
			var ip_line=g.label("IPv4   •   "+", ".join(ips).left(48),747,294,14,g.accent)
			ip_line.mouse_filter=Control.MOUSE_FILTER_STOP
			ip_line.tooltip_text="\n".join(ips)
	g.label("Người sống cuối cùng thắng.
Khi bị hạ, dùng Q / E để theo dõi
hoặc V để chuyển sang bay tự do.",747,325,18,g.DIM)
	if host:
		var b=g.btn("Bắt đầu" if can_start() else "Chờ đủ người sẵn sàng",747,484,440,launch,true)
		b.disabled=not can_start()
	elif not members[uid].watch:
		g.btn("Hủy sẵn sàng" if members[uid].ready else "Sẵn sàng",747,484,440,ready_up,true)
	else:g.label("Bạn sẽ vào xem khi trận bắt đầu.",747,488,18,g.accent)
	g.btn("Đóng phòng" if host else "Rời phòng",747,548,440,open)
	notice=g.label(note,747,424,15,Color("ffc17e"))
	g.hint_line.text="Đổi map sẽ đặt lại trạng thái sẵn sàng. Rời màn hình này sẽ ngắt kết nối. Chủ phòng cần ở lại trong suốt trận."

func load_msg():
	return ["load",epoch,scene,source,duration]

func launch():
	if not can_start():return
	epoch+=1
	broadcast(load_msg())
	wire.flush()
	begin()

func begin():
	game=MatchScript.new(g)
	g.start(4)
	if not host:send(upstream,["loaded",epoch])

func finish(note):
	game=null
	if host:
		broadcast(["end",note])
		reset_ready()
	lobby(note)

func refuse(peer,why):
	pending.erase(peer)
	send(peer,["bye",why])
	peer.peer_disconnect_later()

func remove_peer(peer):
	pending.erase(peer)
	if not peers.has(peer):return
	var id=peers[peer]
	peers.erase(peer)
	members.erase(id)
	if game:game.depart(id)
	update_room()

func accept_join(peer,p):
	if not pending.has(peer):return
	if p.size()!=6 or p[0]!="join" or p[1]!=VERSION or not p[2] is String or not p[3] is PackedByteArray or not p[4] is String or not p[5] is bool:
		refuse(peer,"Cần cùng bản MVP 1 (giao thức 13).")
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
	members[serial]={"name":nick,"watch":watch,"ready":false}
	send(peer,["ok",serial])
	update_room()
	if game:send(peer,load_msg())

func receive(peer,p):
	if not p is Array or p.is_empty() or not p[0] is String:return
	if host:
		if not peers.has(peer):
			accept_join(peer,p)
			return
		var id=peers[peer]
		if p[0]=="leave":
			remove_peer(peer)
			peer.peer_disconnect_later()
		elif not members[id].watch:
			if game:
				if p.size()>=2 and p[1]==epoch:game.receive_input(id,p)
			elif p.size()==2 and p[0]=="ready" and p[1] is bool:
				members[id].ready=p[1]
				update_room()
		return
	match p[0]:
		"salt":
			if uid==0 and p.size()==2 and p[1] is PackedByteArray:
				send(upstream,["join",VERSION,tag,proof(p[1]),nickname,watching])
				secret=""
		"bye":open(p[1])
		"ok":uid=p[1]
		"list":
			members=p[1]
			title=p[2]
			allow=p[3]
			duration=p[4]
			if game:
				for id in game.units.keys():
					if not members.has(id):game.depart(id)
			else:lobby()
		"load":
			epoch=p[1]
			scene=p[2]
			source=p[3]
			duration=p[4]
			layout=null if source=="" else g.maps.parse(source)
			if (source!="" and (not layout or layout.terrain)) or scene<0 or scene>=g.MAPS.size():
				open("Không đọc được map của chủ phòng.")
			else:begin()
		"end":finish(p[1])
		"state","fx":
			if game and p[1]==epoch:game.receive_state(p)

func tick(dt):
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
	if active():wire.flush()
