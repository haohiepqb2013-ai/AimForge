extends RefCounted
# Simulation is gated per station. ENet, voice and UI remain live.
var g
var frozen=false
var opened=false
var confirming=false
var serial=0
var requests={}
var sent=false
var panel
var previous_mode=Node.PROCESS_MODE_INHERIT
var note=""
var settings_button
var restarting=false

func init(owner):
	g=owner

func shared():
	return g.online() and not g.room.solo

func guest():
	return shared() and not g.room.leader()

func clear_input():
	g.actions.clear()
	g.locked.clear()
	if g.gear.menu:g.gear.show_menu(false)
	if g.online():
		var match_game=g.room.game
		match_game.keys.clear()
		if match_game.workshop.opened():match_game.workshop.close()
		for pawn in match_game.units.values():
			if frozen:pawn.keys=0

func set_frozen(value):
	if frozen==value:return
	frozen=value
	if value:
		previous_mode=g.arena.process_mode
		g.arena.process_mode=Node.PROCESS_MODE_DISABLED
	else:
		g.arena.process_mode=previous_mode
	clear_input()

func remove_panel():
	if is_instance_valid(panel):
		if panel.get_parent():panel.get_parent().remove_child(panel)
		panel.queue_free()
	panel=null

func reset():
	if frozen:set_frozen(false)
	remove_panel()
	opened=false
	confirming=false
	requests.clear()
	serial=0
	sent=false
	note=""

func show_menu(enable):
	g.room.chat.cancel()
	opened=enable
	confirming=false
	if g.online():g.room.game.menu=enable
	clear_input()
	if g.quick_open():
		g.return_mouse=Input.MOUSE_MODE_VISIBLE if enable else Input.MOUSE_MODE_CAPTURED
	else:Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if enable else Input.MOUSE_MODE_CAPTURED
	draw()

func draw():
	remove_panel()
	if not opened:return
	# Build on the gameplay layer even if a settings dialog is in front.
	var old=g.ui
	if g.quick_open():g.ui=g.return_ui
	panel=g.panel(0,0,1280,720,Color(0.015,0.025,0.04,.62))
	panel.z_index=39
	panel.mouse_filter=Control.MOUSE_FILTER_STOP
	var first=g.ui.get_child_count()
	g.hud_card(393,121,494,478)
	g.label("TẠM DỪNG" if frozen else "TRẬN ĐANG DIỄN RA",428,149,23,g.accent)
	if confirming:
		g.label("Chơi lại từ đầu với cùng bản đồ và luật?",428,241,18)
		g.label("Tiến độ lượt này sẽ mất.",428,278,16,g.DIM)
		g.btn("Quay lại",428,371,200,cancel_reset)
		g.btn("Xác nhận reset",641,371,208,restart,true)
	else:
		var prompt=not requests.is_empty() and shared() and g.room.leader()
		if prompt:
			var names=PackedStringArray()
			for id in requests:
				if g.room.members.has(id):names.append(g.room.members[id].name)
			var txt=g.label(("Xin tiếp tục  •  " if frozen else "Xin dừng  •  ")+", ".join(names),428,194,16)
			txt.size.x=420
			txt.clip_text=true
			g.btn("Đồng ý",428,228,201,decide.bind(true),true,38)
			g.btn("Từ chối",641,228,209,decide.bind(false),false,38)
		else:
			g.label(note if note!="" else ("Chỉ trưởng phòng điều khiển trận." if guest() else "Esc để quay lại"),428,206,16,g.DIM)
		var action="Tiếp tục game"
		if guest():action="Yêu cầu tiếp tục game" if frozen else "Yêu cầu tạm dừng game"
		var primary=g.btn(action,428,285,422,primary_action,true,51)
		primary.disabled=guest() and (sent or g.room.members[g.room.uid].watch)
		settings_button=g.btn("Cài đặt",428,351,422,g.quick_settings,false,49)
		var reset_button=g.btn("Reset",428,415,422,ask_reset,false,49)
		reset_button.disabled=guest() or (g.online() and g.room.game.waiting)
		g.btn("Thoát trận",428,479,422,leave,false,49)
		if guest():g.label("Esc đóng menu cá nhân",428,548,15,g.DIM)
	for child in g.ui.get_children().slice(first):
		child.reparent(panel,false)
		child.z_index=0
	g.ui=old

func escape():
	if confirming:
		cancel_reset()
		return
	if opened:
		if not requests.is_empty():decide(false)
		elif guest():show_menu(false)
		else:change(false)
	elif guest() or frozen:show_menu(true)
	else:change(true)

func primary_action():
	if guest():
		if sent or g.room.members[g.room.uid].watch:return
		sent=true
		note="Đã gửi yêu cầu cho trưởng phòng."
		g.room.send(g.room.upstream,["pause_request",g.room.epoch,serial,not frozen])
		draw()
	elif not requests.is_empty():decide(false)
	else:change(false)

func request(id,p):
	if p.size()!=4 or not p[2] is int or not p[3] is bool:return
	if p[2]!=serial or p[3]==frozen or requests.has(id):return
	requests[id]=true
	if g.room.server_only:
		for peer in g.room.peers:
			if g.room.peers[peer]==1:g.room.send(peer,["leader_request",id,p])
		return
	if not confirming:show_menu(true)

func decide(accept):
	if not shared() or guest():return
	if accept:
		change(not frozen)
	else:
		if not g.room.direct("decline"):g.room.broadcast(["pause_declined",g.room.epoch,serial,requests.keys()])
		requests.clear()
		show_menu(frozen)

func sync_packet():
	var game=g.room.game
	var frame=game.frame()
	var bots=game.bot_frame() if g.room.coop and g.squad else []
	return ["pause_state",g.room.epoch,serial,frozen,frame,bots]

func change(value):
	if guest():return
	requests.clear()
	note=""
	if shared():
		if g.room.direct("pause",value):return
		serial+=1
		g.room.broadcast(sync_for(value))
	else:set_frozen(value)
	show_menu(value)

func sync_for(value):
	set_frozen(value)
	return sync_packet()

func receive(p):
	if not shared() or g.room.host or p.size()!=6 or not p[2] is int or p[2]<=serial or not p[3] is bool:return
	if not p[4] is Array or p[4].size()!=7 or p[4][0]!="state" or p[4][1]!=g.room.epoch:return
	requests.clear()
	serial=p[2]
	sent=false
	note=""
	var game=g.room.game
	game.receive_state(p[4])
	if g.room.coop and p[5] is Array and p[5].size()==6 and p[5][0]=="bots":game.receive_state(p[5])
	g.elapsed=game.elapsed
	set_frozen(p[3])
	show_menu(frozen or g.quick_open())

func ask_reset():
	if guest():return
	confirming=true
	draw()

func cancel_reset():
	confirming=false
	draw()

func restart():
	if guest() or not confirming:return
	restarting=true
	if g.online():
		g.room.restart_round()
		return
	var mode=g.mode
	reset()
	if mode==3:g.lab.launch()
	elif g.training.drill=="academy":
		var school=g.training.academy
		if school.budget>0:school.budget=school.total_budget
		school.begin(school.kind)
	elif g.training.drill!="":
		var pending=g.training.pending
		g.training.start_drill(g.training.drill,g.training.over.get("Seconds",60))
		g.training.pending=pending
	else:
		if g.mission.active:g.mission.prepare()
		g.start(mode)

func leave():
	if g.online() and g.room.direct("finish"):return
	var lab=g.mode==3
	var coach=g.training.drill!="" or g.training.pending!="" or g.training.bot_gun>=0
	reset()
	if g.online():
		if g.room.solo:g.room.solo_menu()
		elif g.room.host:g.room.finish("Trưởng phòng đã kết thúc lượt.")
		else:g.home()
	elif g.mission.active:g.mission.screen()
	elif coach:g.training.screen()
	elif lab:g.lab.intro()
	else:g.home()
