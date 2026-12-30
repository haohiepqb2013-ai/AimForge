extends RefCounted
# ENet channels: ordered room/actions and unreliable sequenced controls/state.
const MatchScript=preload("res://net_match.gd")
const LIMIT=5
const VERSION=41
var solo=false
var selecting=false
const DEFAULT_KIT=[0,2,5]
const KIT_FILE="user://mission_loadout.cfg"
const MapLibrary=preload("res://map_library.gd")
var kit=DEFAULT_KIT.duplicate()
var kit_parts=[0,0,0,0,0,0]
var prepare_id=-1
var prepare_result={}
var pending_trial=-1
var loading_layer:CanvasLayer
var loading_text:Label
var loading_started=0
var frame_loading=false

func load_kit():
	var file=ConfigFile.new()
	for id in kit_parts.size():kit_parts[id]=ARM.encode(ARM.A.selected(g.cfg,id))
	if file.load(KIT_FILE)==OK:
		var saved_parts=file.get_value("loadout","parts",null)
		if ARM.valid_parts(saved_parts):kit_parts=saved_parts.duplicate()
		var saved=file.get_value("loadout","slots",null)
		if ARM.valid(saved):return saved.duplicate()
	return DEFAULT_KIT.duplicate()

func save_kit():
	var file=ConfigFile.new()
	file.set_value("loadout","slots",kit)
	file.set_value("loadout","parts",kit_parts)
	var temporary=KIT_FILE+".tmp"
	if file.save(temporary)!=OK:return ERR_CANT_CREATE
	return DirAccess.rename_absolute(temporary,KIT_FILE)

func loading():
	return is_instance_valid(loading_layer)

func show_loading(message):
	if not loading():
		loading_layer=CanvasLayer.new()
		loading_layer.layer=64
		g.add_child(loading_layer)
		var shade=ColorRect.new()
		shade.color=Color("#101923")
		loading_layer.add_child(shade)
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		loading_text=Label.new()
		shade.add_child(loading_text)
		loading_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		loading_text.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		loading_text.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		loading_text.add_theme_font_size_override("font_size",28)
		loading_started=Time.get_ticks_msec()
	loading_text.text=message

func hide_loading():
	if loading():
		loading_layer.hide()
		loading_layer.queue_free()
	loading_layer=null

func request_trial(index):
	var stage=g.mission.trials[index]
	if (g.testing and not frame_loading) or not stage.map is String or g.mission.maps.has(stage.map):
		return false
	pending_trial=index
	show_loading("Đang chuẩn bị %s…"%stage.name)
	return true

func poll_loading():
	if pending_trial<0:return
	var stage=g.mission.trials[pending_trial]
	if prepare_id<0:
		# Present the loading screen before starting CPU-heavy graph construction.
		if Time.get_ticks_msec()-loading_started<40:return
		prepare_result={}
		prepare_id=WorkerThreadPool.add_task(MapLibrary.prepare_mission_map_into.bind(stage.map,prepare_result))
		return
	if not WorkerThreadPool.is_task_completed(prepare_id):return
	WorkerThreadPool.wait_for_task_completion(prepare_id)
	prepare_id=-1
	var index=pending_trial
	pending_trial=-1
	hide_loading()
	if prepare_result.layout:
		g.mission.maps[stage.map]=prepare_result.layout
		configure_trial(index,level)
		reset_ready()
		if not solo:stages(index>=g.mission.stages.size())
	elif solo:
		open(prepare_result.error)
	else:
		lobby(prepare_result.error)

const ARM=preload("res://armory.gd")

func solo_menu():
	var saved=kit.duplicate()
	close()
	kit=saved
	solo=true
	host=true
	uid=1
	members[1]={"name":"Bạn","skin":g.visual("Skin"),"watch":false,"ready":true,"kit":kit.duplicate(),"parts":kit_parts.duplicate()}
	var index=g.mission.stages.size()
	level=g.mission.level
	if request_trial(index):return
	configure_trial(index,level)
	lobby()

func edit_kit():
	selecting=true
	ARM.choose(self,kit.duplicate(),kit_parts.duplicate())

func accept_kit(row,parts=null):
	if not ARM.valid(row) or (parts!=null and not ARM.valid_parts(parts)):return
	if parts!=null:kit_parts=parts.duplicate()
	selecting=false
	kit=row.duplicate()
	home_visible=true
	party_title=null
	var saved=OK if g.testing else save_kit()
	if host:
		members[uid].kit=kit
		members[uid].parts=kit_parts
		update_room()
	else:
		send(upstream,["kit",kit,kit_parts])
		lobby()
	if saved!=OK:g.show_hint("Không lưu được trang bị.")

const DRILLS=["Flick / Chuyển tâm","Tracking / Bám mục tiêu","Peek / Giữ góc","Duel / Đấu phản xạ"]
var drill=-1
var drill_players=0
var drill_bots=1
var drill_waves=false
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
var net_trace=preload("res://network_trace.gd").new()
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
var pending_pause=[]
var duration=60
var selection=0
var crypto=Crypto.new()
var music
var voice
var chat

func _init(owner):
	g=owner
	if not g.testing:kit=load_kit()
	music=preload("res://room_music.gd").new(self)
	voice=preload("res://room_voice.gd").new()
	voice.setup(self)
	chat=preload("res://group_chat.gd").new()
	chat.setup(self)

func active():
	return solo or wire!=null

func close():
	server_pid=-1
	owner_connected=false
	chat.clear_session()
	pending_pause=[]
	if g and g.room==self:g.pause_game.reset()
	party_title=null
	personal=false
	dismiss()
	home_visible=false
	start_pending=false
	announcement=""
	net_trace.stop()
	if prepare_id>=0:
		WorkerThreadPool.wait_for_task_completion(prepare_id)
		prepare_id=-1
	pending_trial=-1
	hide_loading()
	solo=false
	selecting=false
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
	var payload=var_to_bytes(msg)
	if net_trace.active:net_trace.packet(self,peer,msg,true,payload.size())
	peer.send(int(fast),payload,0 if fast else ENetPacketPeer.FLAG_RELIABLE)

func broadcast(msg,fast=false):
	if peers.is_empty():return
	# ENet copies the bytes. Serialize one identical snapshot per broadcast.
	var payload=var_to_bytes(msg)
	for peer in peers:
		if net_trace.active:net_trace.packet(self,peer,msg,true,payload.size())
		peer.send(int(fast),payload,0 if fast else ENetPacketPeer.FLAG_RELIABLE)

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

var joining=false

var around=true
var personal=false

# Personal exercises run on each station with that player's sensitivity and score.
func share_exercise(kind,value=0,seconds=0):
	if direct("exercise",kind,[value,seconds]):
		personal=kind!="back"
		return
	if not grouped() or not host or loading():return
	personal=kind!="back"
	start_pending=false
	broadcast(["exercise",kind,value,seconds])

func follow_exercise(p):
	if not grouped() or leader() or not members.has(uid) or p.size()!=4 or not p[1] is String or not p[3] is int or p[3]<0 or p[3]>3600:return
	if p[1]=="back":
		if personal:
			personal=false
			g.home()
		return
	if members[uid].watch:return
	var arg=p[2]
	personal=true
	selecting=false
	g.capture=-1
	dismiss()
	match p[1]:
		"coach":g.training.screen()
		"lab":g.lab.intro()
		"measure":
			if arg is int and arg in [0,1,2]:g.lab.begin(arg)
		"warm":g.lab.train(g.lab.read_current(),true)
		"move":
			if arg is String and arg in g.training.MOVES:g.training.start_drill(arg,p[3])
		"aim":
			if arg is String and arg in g.lab.LABELS:g.training.run_lab(arg,p[3])
		"duel":
			if arg is Vector3i and arg.x in range(1,11) and arg.y in range(5) and arg.z in range(-1,6):
				g.training.run_duel({"bots":arg.x,"level":arg.y,"gun":arg.z},p[3])

var home_visible=false
var group_button
var dots=[]
var sheet
var sheet_type=""
var map_caption
var map_help
var markers=[]
var party_title
var party_note
var start_button
var gear_button
var announcement=""
var start_pending=false
var deadline=0.

func grouped():
	return wire!=null and uid>0 and members.has(uid) and not game and not solo

func header():
	dots.clear()
	group_button=g.btn("Nhóm   0 / 5",916,13,196,choose,false,51)
	group_button.disabled=selecting or solo or not result.is_empty()
	refresh_header()

func refresh_header():
	if not is_instance_valid(group_button) or not group_button.is_inside_tree():return
	for dot in dots:
		if is_instance_valid(dot):dot.queue_free()
	dots.clear()
	var connected=grouped()
	group_button.text="Nhóm   %d / 5"%(count_role(false) if connected else 0)
	if not connected:return
	group_button.alignment=HORIZONTAL_ALIGNMENT_LEFT
	var names=PackedStringArray()
	var ids=members.keys()
	ids.sort()
	var slot=0
	for id in ids:
		if members[id].watch:continue
		names.append(members[id].name+(" • Trưởng phòng" if id==1 else ""))
		var dot=Panel.new()
		var style=StyleBoxFlat.new()
		style.bg_color=g.accent if id==1 else g.INK
		style.set_corner_radius_all(8)
		dot.add_theme_stylebox_override("panel",style)
		dot.position=Vector2(93+slot*19,21)
		dot.size=Vector2(16,16)
		dot.mouse_filter=Control.MOUSE_FILTER_IGNORE
		group_button.add_child(dot)
		dots.append(dot)
		var initial=Label.new()
		initial.add_theme_font_size_override("font_size",10)
		initial.add_theme_color_override("font_color",g.BG)
		initial.text=members[id].name.left(1).to_upper()
		initial.size=dot.size
		initial.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		initial.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		initial.mouse_filter=Control.MOUSE_FILTER_IGNORE
		dot.add_child(initial)
		if id==1:
			var crown=Polygon2D.new()
			crown.polygon=PackedVector2Array([Vector2(0,0),Vector2(4,4),Vector2(7,-2),Vector2(10,4),Vector2(14,0),Vector2(12,8),Vector2(2,8)])
			crown.position=Vector2(0,-11)
			crown.color=g.accent
			dot.add_child(crown)
		slot+=1
	group_button.tooltip_text="\n".join(names)

func dismiss():
	if is_instance_valid(sheet):
		if sheet.get_parent():sheet.get_parent().remove_child(sheet)
		sheet.queue_free()
	sheet=null
	sheet_type=""

func overlay(kind):
	dismiss()
	sheet_type=kind
	sheet=g.panel(0,0,1280,720,Color(0,0,0,.12 if kind=="drop" else .63))
	sheet.mouse_filter=Control.MOUSE_FILTER_STOP
	sheet.z_index=30
	sheet.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:cancel_sheet())
	return g.ui.get_child_count()

func enclose(first):
	for child in g.ui.get_children().slice(first):
		child.reparent(sheet,false)
		if child is ColorRect:child.mouse_filter=Control.MOUSE_FILTER_STOP
		if child is Label:child.mouse_filter=Control.MOUSE_FILTER_PASS

func cancel_sheet():
	if sheet_type=="connecting":
		close()
		g.home()
	else:dismiss()

func choose():
	if grouped():
		roster()
		return
	if wire or solo:return
	var first=overlay("drop")
	g.panel(868,68,244,168)
	g.btn("Tạo phòng Radmin cũ",876,129,228,open.bind("",false),false,44)
	g.btn("Tham gia phòng",876,182,228,open.bind("",true),false,44)
	g.btn("Tạo máy chủ riêng",876,76,228,open.bind("",false,true),true,44)
	enclose(first)

func leave_group():
	close()
	g.home()

func roster():
	var first=overlay("roster")
	g.panel(636,78,476,588)
	g.label("Nhóm   /   "+tag.left(24),658,94,19,g.accent)
	g.btn("×",1049,88,43,dismiss,false,35)
	var ids=members.keys()
	ids.sort()
	var y=144
	for id in ids:
		var member=members[id]
		g.label(member.name+("  (bạn)" if id==uid else ""),659,y,16)
		g.label("Trưởng phòng" if id==1 else ("Khán giả" if member.watch else "Thành viên"),955,y,15,g.DIM)
		y+=28
	var addresses=PackedStringArray()
	var picker=OptionButton.new()
	picker.position=Vector2(658,430)
	picker.size=Vector2(273,40)
	picker.fit_to_longest_item=false
	picker.clip_text=true
	g.ui.add_child(picker)
	if leader():
		for adapter in IP.get_local_interfaces():
			for ip in adapter.addresses:
				if ":" in ip or ip.begins_with("127.") or ip.begins_with("169.254.") or ip in addresses:continue
				var network=str(adapter.friendly)
				picker.add_item(ip+"  /  "+network)
				addresses.append(ip)
				if "radmin" in network.to_lower():picker.select(addresses.size()-1)
	if addresses.is_empty():
		addresses.append("127.0.0.1" if host else address)
		picker.add_item(addresses[0])
	g.btn("Sao chép",943,430,145,func():
		DisplayServer.clipboard_set("IPv4 %s | UDP %d | ID %s | AimForge v%d"%[addresses[picker.selected],port,tag,VERSION])
		g.show_hint("Đã chép IP, cổng, ID và phiên bản. Gửi mật khẩu riêng."),false,38)
	g.label("UDP %d   •   Giao thức %d   •   %d khán giả"%[port,VERSION,count_role(true)],659,546,15,g.DIM)
	var key="share_room" if leader() else "listen_room"
	var toggle=check("Chia sẻ nhạc" if leader() else "Nghe nhạc của chủ",659,490,g.cfg.get_value("music",key,not leader()))
	toggle.size.x=270
	toggle.toggled.connect(music.set_preference)
	if leader():g.btn("Phát / dừng",943,492,145,g.radio.toggle,false,37)
	g.btn("Đóng phòng" if leader() else "Rời phòng",658,586,430,leave_group,true)
	enclose(first)

func open(message="",join_mode=null,separate=false):
	if join_mode!=null:joining=join_mode
	var recover=active() or g.playing
	close()
	if recover and g.room==self:g.home()
	var first=overlay("form")
	g.panel(42,87,1194,574,g.BG)
	g.label("Tham gia phòng" if joining else ("Máy chủ riêng" if separate else "Tạo phòng Radmin cũ"),62,102,32)
	g.btn("Quay lại",995,100,222,choose)
	g.panel(62,172,544,431)
	g.panel(626,172,592,431)
	g.label("01    Thông tin phòng",90,196,21,g.accent)
	field("nick","Tên của bạn",nickname,90,252,484,18)
	field("tag","ID phòng",tag,90,343,484,32)
	field("secret","Mật khẩu  •  có thể để trống","",90,434,484,64)
	field("port","Cổng UDP",port,90,517,145,5)
	g.label("Dùng cùng cổng trên các máy",254,552,16,g.DIM)
	g.label("02    Máy chủ" if joining else "02    Quyền vào phòng",656,196,21,g.accent)
	fields.allow=check("Cho phép tối đa 5 khán giả",656,256,allow)
	fields.allow.visible=not joining
	var start=g.ui.get_child_count()
	field("ip","IPv4 máy chủ",address,656,250,530,45)
	fields.watch=check("Tham gia với vai trò khán giả",656,350,watching)
	for i in range(start,g.ui.get_child_count()):g.ui.get_child(i).visible=joining
	if not joining:
		g.label("Sau khi tạo, gửi IPv4 LAN hoặc Radmin của bạn,",656,354,17,g.DIM)
		g.label("ID phòng và cổng UDP cho người tham gia.",656,386,17,g.DIM)
	if separate:g.label("Máy chủ chạy nền và tự đóng khi bạn rời nhóm.",656,425,16,g.accent)
	g.btn("Vào phòng" if joining else ("Mở máy chủ riêng" if separate else "Tạo phòng"),656,519,530,create_separate if separate else connect_room.bind(not joining),true)
	notice=g.label(message,64,623,17,Color("ffc17e"))
	enclose(first)

func connect_room(as_host,separate=false):
	nickname=fields.nick.text.strip_edges()
	tag=fields.tag.text.strip_edges()
	secret=fields.secret.text
	port=int(fields.port.text) if fields.port.text.is_valid_int() else 0
	address=fields.ip.text.strip_edges()
	allow=fields.allow.button_pressed
	watching=fields.watch.button_pressed
	if not as_host and not g.testing and address in IP.get_local_addresses() and not address.begins_with("127."):
		notice.text="Đây là IPv4 của máy bạn. Hãy nhập IP chủ phòng, hoặc dùng 127.0.0.1 nếu chơi trên cùng máy."
		return
	if nickname=="" or tag=="" or port<1024 or port>65535 or (not as_host and (not address.is_valid_ip_address() or ":" in address)):
		notice.text="Kiểm tra tên, ID phòng, địa chỉ IP và cổng từ 1024 đến 65535."
		return
	if separate:
		if not spawn_server():return
		as_host=false
	host=as_host
	wire=ENetConnection.new()
	if host:
		if wire.create_host_bound("127.0.0.1" if g.testing and (not server_only or local_only) else "0.0.0.0",port,14,4)!=OK:
			wire=null
			open("Không mở được cổng UDP. Thử cổng khác.")
			return
		home_visible=true
		uid=1
		serial=1
		watching=false
		around=bool(g.opt("Zone"))
		members[1]={"kit":kit.duplicate(),"parts":kit_parts.duplicate(),"name":nickname,"skin":g.visual("Skin"),"watch":false,"ready":true}
		duration=int(g.opt("Seconds"))
		select_map(int(g.opt("Scene")),[0,1,2,4].find(int(g.opt("Drill"))))
	else:
		if wire.create_host(1,4)==OK:
			if not separate:upstream=wire.connect_to_host(address,port,4)
		else:separate=false
		if not separate and not upstream:
			wire=null
			open("Không thể tạo kết nối.")
			return
		var first=overlay("connecting")
		g.panel(140,230,1000,215)
		g.label("Đang kết nối tới %s  •  %s"%[address,port],180,275,24)
		g.btn("Hủy",180,352,220,cancel_sheet)
		enclose(first)
	fields.clear()

func select_map(i,practice: int=-1):
	if direct("map",i,[practice,around]):
		selection=i
		return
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
	if drill>=0:
		drill_bots=clampi(int(g.opt("Bots")),1,10)
		drill_waves=bool(g.opt("Waves"))
	start_pending=false
	announcement=""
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
	if loading() or not host or game or count_role(false)<(1 if solo else 2) or count_role(false)>LIMIT:return false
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
		if (replay_requested or start_pending) and can_start():launch()

func lobby(note=""):
	if selecting:return
	if solo:
		g.shell(7,"")
		g.label("NHIỆM VỤ    /    Một người",80,99,29,g.accent)
		g.panel(68,179,623,340)
		g.label(g.mission.trials[stage_index].name,97,214,32)
		g.label("Tiếp cận trại trong đêm. Thu hồ sơ ở cả hai lều.\nHạ hết quân địch và sống sót.",97,283,18,g.DIM)
		g.label(ARM.summary(kit),97,372,17,g.accent)
		g.btn("Trang bị",94,427,271,edit_kit)
		g.btn("Về menu",383,427,272,g.home)
		trial_picker()
		g.btn("Bắt đầu",747,463,440,launch,true)
		g.hint_line.text="Chơi cùng bạn bè qua Nhóm → Tạo phòng → Nhiệm vụ."
		return

	if not grouped() or g.room!=self:return
	if not home_visible:
		refresh_header()
		return
	if not is_instance_valid(party_title) or not party_title.is_inside_tree():
		g.home()
	if note!="":announcement=note
	refresh_party()

func practice_rules():
	if not leader() or game:return
	var first=overlay("rules")
	g.panel(423,148,434,412)
	g.label("Luật tập chung",454,177,22,g.accent)
	var items=[]
	for key in ["Seconds","Bots"]:
		var y=245+items.size()*70
		g.label("Thời gian (giây)" if key=="Seconds" else "Số bot ban đầu",454,y,17)
		var spin=SpinBox.new()
		spin.min_value=10 if key=="Seconds" else 1
		spin.max_value=300 if key=="Seconds" else 10
		spin.step=5 if key=="Seconds" else 1
		spin.value=g.opt(key)
		spin.position=Vector2(659,y-7)
		spin.size=Vector2(156,40)
		g.ui.add_child(spin)
		items.append(spin)
	var waves=check("Tăng dần khi đấu bot",454,379,g.opt("Waves"))
	waves.size.x=352
	g.btn("Lưu luật tập",454,465,367,func():
		for spin in items:spin.apply()
		g.put("Seconds",int(items[0].value))
		g.put("Bots",int(items[1].value))
		g.put("Waves",waves.button_pressed)
		duration=int(items[0].value)
		dismiss()
		if not direct("rules",rules_data()):reset_ready(),true)
	enclose(first)

func pick_practice(i):
	if leader() and not loading():select_map(selection,i)

func group_controls():
	markers.clear()
	home_visible=true
	g.label("CHƠI CÙNG NHÓM" if leader() else "ĐANG CHỜ TRƯỞNG PHÒNG",904,94,15,g.accent)
	party_title=g.label("",904,121,16)
	party_title.size=Vector2(342,26)
	party_title.clip_text=true
	if leader():
		for i in DRILLS.size():
			g.btn(DRILLS[i].split(" /")[0],904+i%2*170,163+floori(i/2.)*50,162,pick_practice.bind(i),false,42)
		g.btn("Đối kháng PvP",904,263,332,pick_practice.bind(-1),false,40)
		g.btn("Luật tập và quân số",904,313,332,practice_rules,false,40)
	else:
		g.label("Chủ chọn bài và bắt đầu cho cả nhóm.\nBạn sẽ tự động vào cùng trận.",904,180,16,g.DIM)
		g.btn("Xem thành viên",904,263,332,roster)
	gear_button=g.btn("Trang bị",904,362,332,edit_kit,false,38)
	party_note=g.label("",904,406,14,g.DIM)
	party_note.size=Vector2(342,31)
	party_note.clip_text=true
	start_button=g.btn("Bắt đầu",904,445,332,request_start,true,54)
	refresh_party()

func refresh_party():
	refresh_header()
	if sheet_type=="roster":roster()
	if not home_visible or not is_instance_valid(party_title) or not is_instance_valid(map_caption):return
	var stage=coop and drill<0
	map_caption.text=title.to_upper()
	map_help.text=("Chọn trang bị trước khi bắt đầu." if stage else ("Chọn bài và bối cảnh cho cả nhóm." if leader() else "Cả nhóm sẽ vào bản đồ do trưởng phòng chọn."))
	for i in markers.size():markers[i].color=g.accent if not stage and title==g.MAPS[i] else Color("344655")
	var kind=("Lv %d"%level if stage else (DRILLS[drill].split(" /")[0] if drill>=0 else "PvP"))
	party_title.text=kind+"   /   "+title+("  •  360°" if around else "  •  Trường bắn") if drill in [0,1,2] else kind+"   /   "+title
	party_title.tooltip_text=party_title.text
	if drill>=0:party_title.tooltip_text+=" • %d s • %d bot%s"%[duration,drill_bots," +1" if drill_waves else ""]
	party_title.mouse_filter=Control.MOUSE_FILTER_STOP
	gear_button.visible=stage and not members[uid].watch
	party_note.text=announcement if announcement!="" else ("Chủ • "+members[1].name+"   /   %d người"%count_role(false))
	if start_pending:
		var missing=PackedStringArray()
		for m in members.values():
			if not m.ready and not m.watch:missing.append(m.name)
		party_note.text="Chờ "+", ".join(missing)
	party_note.tooltip_text=party_note.text
	start_button.disabled=not leader() or count_role(false)<2 or start_pending or loading()
	start_button.text=("Đang chờ trưởng phòng" if not leader() else ("Chờ thêm người" if count_role(false)<2 else ("Đang đồng bộ…" if start_pending else "BẮT ĐẦU   →")))

func stages(large):
	if not leader() or game or loading():return
	var split=g.mission.stages.size()
	if not coop or drill>=0 or (stage_index>=split)!=large:
		if not host:
			stage_index=split if large else 0
		select_trial(split if large else 0)
	if loading():return
	var first=overlay("stage")
	g.panel(704,138,527,379)
	g.label("Nhiệm vụ" if large else "Vượt ải",747,174,23)
	trial_picker()
	g.btn("Xong",747,447,440,dismiss)
	enclose(first)

func request_start():
	if direct("start",rules_data()):return
	if not grouped() or not host or loading() or start_pending or count_role(false)<2:return
	announcement=""
	duration=int(g.opt("Seconds"))
	revision+=1
	start_pending=true
	deadline=age+12.
	for id in members:members[id].ready=id==1
	update_room()
	broadcast(["prepare_group",revision])

func load_msg():
	return ["load",epoch,scene,source,duration,settings()]

func launch():
	if not can_start():return
	start_pending=false
	result.clear()
	replay_requested=false
	drill_players=count_role(false)
	drill_bots=clampi(int(g.opt("Bots")),1,10)
	drill_waves=bool(g.opt("Waves"))
	epoch+=1
	broadcast(load_msg())
	if wire:wire.flush()
	begin()

func begin():
	voice.reset()
	g.close_quick()
	personal=false
	if g.settings_editing:
		g.cfg.clear()
		g.cfg.parse(g.settings_baseline)
		g.settings_baseline=""
		g.settings_editing=false
	g.capture=-1
	dismiss()
	selecting=false
	home_visible=false
	if coop and drill<0:
		previous_stage=g.mission.selected
		g.mission.selected=stage_index
		g.mission.prepare(layout if solo else null)
		g.mission.options["Bot level"]=level-1
	var field_staged=coop and drill<0 and layout and (layout.doc.get("meta",{}).has("trees") or layout.get_meta("depot_east",false))
	var staged=(field_staged or solo) and (not g.testing or frame_loading)
	if staged:
		show_loading("Đang dựng cảnh và chuẩn bị trang bị…")
		await g.get_tree().process_frame
		await RenderingServer.frame_post_draw
		if not active() or not loading():return
	game=Coop.new(g) if coop else MatchScript.new(g)
	var loading_game=game
	await g.start(4,staged)
	if game!=loading_game:return
	if coop and game:
		# Remote player meshes are separate from the squad warmed by warm_hit_effects.
		var pool=g.ensure_effects()
		for pawn in game.units.values():
			var body=pawn.c.classic_body
			if is_instance_valid(body) and body.mesh:pool.surfaces.prepare(body.mesh)
		if g.squad:
			for bot in g.squad.units:
				var body=bot.classic_body
				if is_instance_valid(body) and body.mesh:pool.surfaces.prepare(body.mesh)
	if staged:
		loading_text.text="Đang làm nóng vật liệu và ống ngắm…"
		if field_staged:
			await g.warm_field_render(loading_game)
		elif coop:
			await g.warm_hit_effects(loading_game)
		if game!=loading_game:return
		if coop:
			loading_text.text="Đang chuẩn bị sơ cứu…"
			await g.warm_treatment(loading_game)
			if game!=loading_game:return
		hide_loading()
	elif not g.testing and DisplayServer.get_name()!="headless":
		show_loading("Đang chuẩn bị hiệu ứng nhân vật…")
		await g.warm_hit_effects(loading_game)
		if game!=loading_game:return
		hide_loading()
	if not host:
		if pending_pause.size()>0 and pending_pause[1]==epoch:g.pause_game.receive(pending_pause)
		pending_pause=[]
		send(upstream,["loaded",epoch])

func restart_round():
	if direct("reset"):return
	if not host or not game or loading():return
	g.pause_game.reset()
	game=null
	end_trial()
	epoch+=1
	if wire:
		broadcast(load_msg())
		wire.flush()
	begin()

func finish(note):
	voice.reset()
	g.close_quick()
	g.pause_game.reset()
	home_visible=true
	party_title=null
	net_trace.stop()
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
	if server_only and peers.has(peer):notify_dj(peers[peer],false)
	music.subscriptions.erase(peer)
	pending.erase(peer)
	if not peers.has(peer):return
	var id=peers[peer]
	peers.erase(peer)
	if server_only and id==1:
		owner_connected=false
		return
	members.erase(id)
	chat.limits.erase(id)
	if g.pause_game.requests.erase(id):g.pause_game.draw()
	if game:game.depart(id)
	update_room()

func accept_join(peer,p):
	if not pending.has(peer):return
	if p.size()!=9 or not ARM.valid(p[7]) or not ARM.valid_parts(p[8]) or not p[6] is int or p[0]!="join" or p[1]!=VERSION or not p[2] is String or not p[3] is PackedByteArray or not p[4] is String or not p[5] is bool:
		refuse(peer,"Cần cùng bản AimForge (giao thức %d)."%VERSION)
		return
	if server_only and not owner_connected:
		var expected=crypto.hmac_digest(HashingContext.HASH_SHA256,("AF11/"+owner_key).to_utf8_buffer(),pending[peer][0])
		if peer.get_remote_address()!="127.0.0.1" or p[2]!=tag or p[3].size()!=32 or not crypto.constant_time_compare(expected,p[3]):
			refuse(peer,"Máy chủ đang khởi động.")
			return
		owner_key=""
		owner_connected=true
		pending.erase(peer)
		peers[peer]=1
		members[1].kit=p[7]
		members[1].parts=p[8]
		members[1].skin=clampi(p[6],0,3)
		send(peer,["ok",1,epoch])
		update_room()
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
	if personal or start_pending or (loading() and not game):
		refuse(peer,"Nhóm đang vào trận. Hãy thử lại sau.")
		return
	if game and not watch:
		refuse(peer,"Trận đã bắt đầu. Hãy vào xem hoặc chờ lượt sau.")
		return
	if count_role(watch)>=LIMIT:
		refuse(peer,"Đã đủ 5 khán giả." if watch else "Đã đủ 5 người chơi.")
		return
	pending.erase(peer)
	serial+=1
	for member in members.values():
		if member.name.to_lower()==nick.to_lower():
			nick=nick.left(12)+" #"+str(serial)
			break
	peers[peer]=serial
	members[serial]={"name":nick,"skin":clampi(p[6],0,3),"watch":watch,"ready":false,"kit":p[7],"parts":p[8]}
	send(peer,["ok",serial,epoch])
	update_room()
	if game:
		send(peer,load_msg())
		if g.pause_game.serial>0:send(peer,g.pause_game.sync_packet())
		if coop:game.sync_floor(peer)
		game.sync_loose_weapons(peer)

func receive(peer,p):
	if not p is Array or p.is_empty() or not p[0] is String:return
	if host:
		if not peers.has(peer):
			accept_join(peer,p)
			return
		var id=peers[peer]
		if server_only and id==1 and p[0]=="leader":
			administer(p)
			return
		if p[0]=="chat_send":
			if p.size()==2:chat.accept(id,p[1])
		elif p[0]=="ptt":
			if p.size()==3 and p[1] is int and p[2] is PackedByteArray:voice.host_team(id,p[1],p[2])

		elif p[0]=="music_pref":
			music.preference(peer,p)
			if server_only:notify_dj(id,music.subscriptions.has(peer))
		elif server_only and id==1 and p[0]=="dj" and p.size()==3 and p[2] is Array and p[2].size()>0:
			if p[2][0] in ["music_offer","music_data","music_state","music_stop","music_live","music_live_pause","music_pcm"]:
				var recipients=p[1] if p[1] is Array else [p[1]]
				if recipients.size()>LIMIT*2:return
				var payload=var_to_bytes(p[2])
				for target in music.subscriptions:
					if peers.get(target) in recipients:target.send(2,payload,0 if p[2][0]=="music_pcm" else ENetPacketPeer.FLAG_RELIABLE)
		elif p[0]=="leave":
			remove_peer(peer)
			peer.peer_disconnect_later()
		elif not members[id].watch:
			if game:
				if p.size()<2 or not p[1] is int or p[1]!=epoch:return
				if p[0]=="pause_request":g.pause_game.request(id,p)
				elif p[0]=="loaded":game.receive_input(id,p)
				elif p[0]=="play_control" and p.size()==4 and p[2]==g.pause_game.serial and not g.pause_game.frozen:
					var cmd=p[3]
					if cmd is Array and cmd.size()>=2 and cmd[0]=="control" and cmd[1]==epoch:game.receive_input(id,cmd)
			elif p.size()==3 and p[0]=="kit" and ARM.valid(p[1]) and ARM.valid_parts(p[2]):
				members[id].kit=p[1]
				members[id].parts=p[2]
				members[id].ready=id==1
				update_room()
			elif p.size()==3 and p[0]=="ready" and p[1] is bool and p[2]==revision:
				members[id].ready=p[1]
				update_room()
		return
	match p[0]:
		"dj_pref":
			if leader() and p.size()==3:music.preference(p[1],["music_pref",p[2]])
		"chat_line":
			if peer==upstream and uid:chat.receive(p)
		"salt":
			if uid==0 and p.size()==2 and p[1] is PackedByteArray:
				send(upstream,["join",VERSION,tag,proof(p[1]),nickname,watching,g.visual("Skin"),kit,kit_parts])
				secret=""
		"bye":open(p[1])
		"ok":
			home_visible=true
			if p.size()<2 or not p[1] is int:return
			uid=p[1]
			if p.size()==3 and p[2] is int:epoch=p[2]
			music.announce()
		"voice":
			if p.size()==4 and p[1]==epoch and p[2] is int and p[3] is PackedByteArray:voice.play_team(p[2],p[3])
		"music_offer","music_data","music_state","music_stop","music_live","music_live_pause","music_pcm":
			if uid and peer==upstream:music.receive(p)
		"exercise":follow_exercise(p)
		"prepare_group":
			if not game and uid and members.has(uid) and not members[uid].watch and p.size()==2 and p[1]==revision:
				send(upstream,["ready",true,revision])
		"list":
			if p.size()!=7 or not p[6] is int or p[6]<revision:return
			members=p[1]
			if leader() and game:
				for id in g.pause_game.requests.keys():
					if not members.has(id):
						g.pause_game.requests.erase(id)
						g.pause_game.draw()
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
			elif result.is_empty():
				lobby()
				if leader() and sheet_type=="stage" and coop and drill<0:stages(stage_index>=g.mission.stages.size())
			else:summary()
		"leader_request":
			if leader() and game and p.size()==3 and p[2][1]==epoch:g.pause_game.request(p[1],p[2])
		"pause_state":
			if p.size()==6 and p[1]==epoch:
				if loading():pending_pause=p
				elif game:g.pause_game.receive(p)
		"pause_declined":
			if game and p.size()==4 and p[1]==epoch and p[2]==g.pause_game.serial and uid in p[3]:
				g.pause_game.sent=false
				g.pause_game.note="Trưởng phòng đã từ chối."
				g.pause_game.draw()
		"load":
			if game:
				if p[1]<=epoch:return
				g.pause_game.restarting=true
				g.close_quick()
				g.pause_game.reset()
				game=null
				end_trial()
			pending_pause=[]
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
				home_visible=true
				party_title=null
				lobby()
		"state","fx","visual_hit","bots","blast","impact","floor","cue","loose","taunt","drill","intel","tree_fx","trees_broken","ballistic_visual","surface_visual","death_visual":
			if game and p[1]==epoch:game.receive_state(p)

func tick(dt):
	var trace_start=Time.get_ticks_usec() if net_trace.active else 0
	poll_loading()
	if solo:
		if game and not loading() and not g.pause_game.frozen:game.tick(dt)
		return
	if not wire:return
	age+=dt
	if start_pending and age>deadline:
		start_pending=false
		lobby("Chưa đủ phản hồi. Hãy bấm bắt đầu lại.")
	if server_pid>0 and not upstream:
		process_poll-=dt
		if process_poll<=0:
			process_poll=.1
			if not OS.is_process_running(server_pid):
				open("Máy chủ riêng đã dừng. Kiểm tra cổng và nhật ký máy chủ.")
				return
			if FileAccess.file_exists(marker):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(marker))
				upstream=wire.connect_to_host(address,port,4)
	if not host and not uid and age>(60. if server_pid>0 else 12.):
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
				if raw.size()<=(2048 if host else 2200000):
					var packet=bytes_to_var(raw)
					if net_trace.active:net_trace.packet(self,peer,packet,false,raw.size())
					receive(peer,packet)
			ENetConnection.EVENT_DISCONNECT:
				if host:remove_peer(peer)
				else:open("Đã mất kết nối tới chủ phòng.")
			ENetConnection.EVENT_ERROR:
				open("Kết nối UDP gặp lỗi.")
		if not active():return
	for peer in pending.keys():
		if pending[peer][1]<age:refuse(peer,"Hết hạn đăng nhập.")
	if game and not loading() and not g.pause_game.frozen:game.tick(dt)
	if active():
		music.tick(dt)
		voice.tick()
	if active():wire.flush()
	if net_trace.active and game:net_trace.frame(self,trace_start)

func end_trial():
	if previous_stage>=0:
		g.mission.leave()
		g.mission.selected=previous_stage
		previous_stage=-1

func ensure_trial(stage):
	var layout_key=stage.map
	if layout_key is String and not g.mission.maps.has(layout_key):
		var data=g.maps.mission_map(layout_key)
		if not data:return false
		g.mission.maps[layout_key]=data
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
	title=layout.doc.name if layout else g.mission.map_name(stage)

func select_trial(index):
	if direct("trial",index):return
	if not host or game or index<0 or index>=g.mission.trials.size():return
	if request_trial(index):return
	configure_trial(index,level)
	reset_ready()

func choose_level(lv):
	if direct("level",lv):return
	if not host or game or not coop or lv<1 or lv>5:return
	level=lv
	reset_ready()
	if not solo:stages(stage_index>=g.mission.stages.size())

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
	if drill>=0:return ["practice",drill,drill_players,drill_bots,drill_waves,around]
	if not coop:return []
	var stage=g.mission.trials[stage_index]
	return [stage.id,stage.map,level,signature(stage)]

func apply_settings(spec):
	if not spec is Array:return false
	drill=-1
	if spec.size()==6 and spec[5] is bool and spec[4] is bool and spec[0]=="practice" and spec[1] is int and spec[1]>=0 and spec[1]<DRILLS.size() and spec[2] is int and spec[2]>=0 and spec[2]<=LIMIT and spec[3] is int and spec[3]>=1 and spec[3]<=10:
		drill=spec[1]
		drill_players=spec[2]
		drill_bots=spec[3]
		drill_waves=spec[4]
		around=spec[5]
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
	return ("solo_" if solo else "")+"best_%s_lv%d_ms"%[g.mission.trials[stage_index].id,level]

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
	if leader():
		var picker=OptionButton.new()
		var split=g.mission.stages.size()
		var start=split if stage_index>=split else 0
		for i in range(start,g.mission.trials.size() if start else split):
			picker.add_item("%02d    /    %s"%[i-start+1,g.mission.trials[i].name])
		picker.select(stage_index-start)
		picker.position=Vector2(747,236)
		picker.size=Vector2(440,42)
		picker.item_selected.connect(func(i):
			select_trial(i+start)
			if not solo and host:stages(start>0))
		g.ui.add_child(picker)
	else:g.label(stage.name,747,237,21)
	g.label("%s    /    %d địch    /    AI Lv %d"%[title,stage.enemies.count,level],747,289,17,g.accent)
	if leader():
		for i in 5:
			g.btn("Lv %d"%(i+1),747+i*89,324,82,choose_level.bind(i+1),level==i+1,37)
	else:g.label("Một mạng mỗi người    •    Q / E theo dõi",747,329,16,g.DIM)
	g.label("Kỷ lục đội   /   "+(g.mission.stamp(best()) if best() else "Chưa hoàn thành"),747,378,16,g.DIM)
	g.label("Hạ hết địch • Thu 2 hồ sơ trong lều • Có đạn lạc" if stage.objective.type=="intel" else "Đạn có thể trúng đồng đội",747,399,13,g.DIM)

func complete(report):
	voice.reset()
	net_trace.stop()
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
	if leader() and not solo:
		request_start()
	elif host:
		if can_start():launch()
		else:summary()
	else:ready_up()

func return_lobby():
	if direct("lobby"):return
	home_visible=true
	party_title=null
	if solo:
		solo_menu()
		return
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
	g.label("%s     /     %s     /     AI Lv %d"%["NHIỆM VỤ" if stage_index>=g.mission.stages.size() else "VƯỢT ẢI CO-OP",stage.name,level],150,108,19,g.accent)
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
		g.btn("Chờ đồng đội" if start_pending else "Chơi lại",150,570,232,replay,true)
		g.btn("Đổi nhiệm vụ" if solo else "Host đổi ải",400,570,233,return_lobby)
	else:
		g.label("Chờ trưởng phòng chọn lượt mới",150,578,16,g.DIM)
	g.btn("Về menu" if solo else "Về menu nhóm",900,570,230,g.home if solo else return_lobby)
	g.hint_line.text="Trưởng phòng chọn chơi lại hoặc về menu nhóm."

# A local launcher owns seat 1, but is still a normal client for world snapshots.
var server_only=false
var local_only=false
var owner_key=""
var owner_connected=false
var server_pid=-1
var marker=""
var process_poll=0.

func leader():
	return host or (server_pid>0 and uid==1)

func create_separate():
	connect_room(true,true)

func spawn_server():
	var probe=ENetConnection.new()
	if probe.create_host_bound("127.0.0.1" if g.testing else "0.0.0.0",port,1,4)!=OK:
		notice.text="Cổng UDP đang bận. Hãy chọn cổng khác."
		return false
	probe.destroy()
	var key=crypto.generate_random_bytes(32).hex_encode()
	var rules={}
	for k in ["Seconds","Bots","Waves","Zone","Scene","Drill","Bot level"]:rules[k]=g.opt(k)
	process_poll=0.
	marker="user://ready_"+crypto.generate_random_bytes(12).hex_encode()
	var data={"marker":marker,"local":g.testing,"key":key,"nick":nickname,"tag":tag,"password":secret,"port":port,"allow":allow,"rules":rules}
	var args=PackedStringArray(["--headless","--path",ProjectSettings.globalize_path("res://").trim_suffix("/"),"--log-file",ProjectSettings.globalize_path("user://server_%d.log"%port),"--script","res://dedicated.gd","--","--test"])
	OS.set_environment("AIMFORGE_SESSION",Marshalls.variant_to_base64(data))
	server_pid=OS.create_process(OS.get_executable_path(),args,false)
	OS.unset_environment("AIMFORGE_SESSION")
	if server_pid<=0:
		notice.text="Không khởi động được máy chủ riêng."
		return false
	secret=key
	address="127.0.0.1"
	watching=false
	return true

func direct(action,a=0,b=0):
	if not leader() or host:return false
	send(upstream,["leader",epoch,action,a,b])
	return true

func administer(p):
	if p.size()!=5 or p[1]!=epoch or loading():return
	var a=p[3]
	var b=p[4]
	if game:
		match p[2]:
			"pause":
				if a is bool and a!=g.pause_game.frozen:g.pause_game.change(a)
			"decline":g.pause_game.decide(false)
			"reset":restart_round()
			"finish":finish("Trưởng phòng đã kết thúc lượt.")
		return
	if start_pending:return
	match p[2]:
		"exercise":
			if a is String and b is Array and b.size()==2:share_exercise(a,b[0],b[1])
		"map":
			if a is int and a>g.MAPS.size() and not local_only:
				var profile=ConfigFile.new()
				if profile.load(g.SAVE)==OK:g.maps.entries=profile.get_value("maps","list",[])
			if a is int and a>=0 and a<=g.MAPS.size()+g.maps.entries.size() and b is Array and b.size()==2 and b[0] is int and b[0]>=-1 and b[0]<DRILLS.size() and b[1] is bool:
				around=b[1]
				select_map(a,b[0])
		"trial":
			if a is int:select_trial(a)
		"level":
			if a is int:choose_level(a)
		"rules","start":
			if not a is Array or a.size()!=3 or not a[0] is int or not a[1] is int or not a[2] is bool:return
			g.put("Seconds",clampi(a[0],10,300))
			g.put("Bots",clampi(a[1],1,10))
			g.put("Waves",a[2])
			duration=int(g.opt("Seconds"))
			if p[2]=="start":request_start()
			else:reset_ready()
		"lobby":return_lobby()

func notify_dj(id,on):
	if id==1:return
	for peer in peers:
		if peers[peer]==1:send(peer,["dj_pref",id,on])

func rules_data():
	return [int(g.opt("Seconds")),int(g.opt("Bots")),bool(g.opt("Waves"))]
