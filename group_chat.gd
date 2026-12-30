extends CanvasLayer

const LIMIT=180
const NAMES=["An","Bình","Chi","Duy","Hải","Lan","Minh","Nam","Quân","Vy"]
var room
var column=VBoxContainer.new()
var history=[]
var serial=0
var limits={}
var box=PanelContainer.new()
var entry=LineEdit.new()
var log_view=RichTextLabel.new()
var hint=Label.new()
var typing=false
var old_mouse=Input.MOUSE_MODE_VISIBLE
var clock=0
var words=RegEx.new()

func setup(owner):
	room=owner
	layer=60
	owner.g.add_child(self)
	words.compile("(*UCP)(?i)\\b(địt|đụ|đéo|đm|đcm|đmm|dm|dmm|vcl|vl|lồn|cặc|buồi|fuck|shit)\\b")
	box.position=Vector2(14,442)
	box.custom_minimum_size=Vector2(448,164)
	box.size=box.custom_minimum_size
	var style=StyleBoxFlat.new()
	style.bg_color=Color(.025,.05,.075,.88)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(10)
	box.add_theme_stylebox_override("panel",style)
	add_child(box)
	column.mouse_filter=Control.MOUSE_FILTER_IGNORE
	box.add_child(column)
	log_view.bbcode_enabled=false
	log_view.scroll_following=true
	log_view.size_flags_vertical=Control.SIZE_EXPAND_FILL
	log_view.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	log_view.add_theme_font_size_override("normal_font_size",15)
	column.add_child(log_view)
	hint.add_theme_font_size_override("font_size",14)
	hint.clip_text=true
	hint.mouse_filter=Control.MOUSE_FILTER_IGNORE
	hint.modulate=Color("9be9d0")
	column.add_child(hint)
	entry.placeholder_text="Nhắn nhóm hoặc @An giữ góc trái  ·  Esc hủy"
	entry.max_length=LIMIT
	entry.text_submitted.connect(submit)
	entry.text_changed.connect(suggest)
	column.add_child(entry)
	entry.hide()
	box.hide()

func clear_session():
	cancel()
	history.clear()
	limits.clear()
	serial=0
	clock=0
	log_view.clear()
	box.hide()

func networked():
	return room.wire!=null and room.uid>0 and room.members.has(room.uid)

func bots():
	var g=room.g
	if not g.playing or not g.squad or room.loading():return []
	if networked() and (not room.game or not room.coop):return []
	return g.squad.units

func name_for(i):
	return NAMES[i%NAMES.size()]

func suggest(value):
	if not value.begins_with("@"):
		hint.text="Enter gửi   •   Esc hủy   •   Gõ @ để xem tên bot"
		return
	var query=value.substr(1).get_slice(" ",0).to_lower()
	var tags=PackedStringArray()
	for i in bots().size():
		var tag=name_for(i)+"#"+str(i+1)
		if tag.to_lower().begins_with(query) or str(i+1)==query:tags.append("@"+tag)
	hint.text="Chưa có bot trong trận" if bots().is_empty() else ("Không có tên này" if tags.is_empty() else "  ".join(tags))
	hint.tooltip_text=hint.text

func input(e):
	var g=room.g
	if typing:
		if e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE:
			cancel()
			g.get_viewport().set_input_as_handled()
		elif e is InputEventMouseButton and not box.get_global_rect().has_point(e.position):
			g.get_viewport().set_input_as_handled()
		elif not entry.has_focus():
			entry.grab_focus()
		return true
	if not (e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_ENTER,KEY_KP_ENTER]):return false
	if g.capture>=0 or g.settings_editing or room.loading() or is_instance_valid(room.sheet):return false
	if not networked() and not g.playing:return false
	var focus=g.get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:return false
	if g.playing and (g.gear.menu or (room.game and room.game.workshop.opened())):return false
	g.actions.clear()
	g.locked.clear()
	if room.game:room.game.keys.clear()
	room.voice.finish(false)
	old_mouse=Input.mouse_mode
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	typing=true
	box.show()
	entry.show()
	entry.grab_focus()
	suggest("")
	g.get_viewport().set_input_as_handled()
	return true

func cancel():
	if not typing:return
	typing=false
	entry.clear()
	entry.release_focus()
	entry.hide()
	Input.mouse_mode=old_mouse
	hint.text="Enter  •  Chat"
	box.visible=clock>Time.get_ticks_msec()

func clean(value):
	var result=""
	for c in value:
		var n=c.unicode_at(0)
		if n<32 or n==127 or (n>=0x200b and n<=0x200f) or (n>=0x2028 and n<=0x202e) or (n>=0x2066 and n<=0x2069):continue
		result+=c
	return result.strip_edges()

func submit(value):
	cancel()
	var text=clean(value)
	if text.is_empty() or text.length()>LIMIT:return
	if networked() and not room.host:
		room.send(room.upstream,["chat_send",text])
	else:accept(room.uid if networked() else 0,text)

func accept(id,value):
	if typeof(value)!=TYPE_STRING or value.length()>LIMIT:return
	if networked():
		if not room.host or not room.members.has(id):return
	elif id!=0:return
	var text=clean(value)
	if text.is_empty():return
	var now=Time.get_ticks_msec()
	var prev=limits.get(id,[-5000,""])
	if now-prev[0]<350 or (prev[1]==text and now-prev[0]<2200):return
	limits[id]=[now,text]
	var sender=("#"+str(id)+" "+clean(room.members[id].name).left(18)) if networked() else "Bạn"
	publish(sender,text)
	if text.begins_with("@"):answer(text)

func publish(sender,text):
	var p=["chat_line",serial+1,sender,text]
	receive(p)
	if networked():room.broadcast(p)

func receive(p):
	if p.size()!=4 or not p[1] is int or p[1]<=serial:return
	if not p[2] is String or not p[3] is String or p[2].length()>40 or p[3].length()>LIMIT:return
	serial=p[1]
	var line=clean(p[2])+": "+clean(p[3])
	if not room.g.opt("Bot profanity"):line=words.sub(line,"***",true)
	history.append(line)
	if history.size()>80:history.pop_front()
	log_view.text="\n".join(history)
	clock=Time.get_ticks_msec()+4700
	if not typing:hint.text="Enter  •  Chat"
	box.show()

func _process(_dt):
	if not typing:
		box.visible=clock>Time.get_ticks_msec() and not room.g.settings_editing and not room.loading()
	if room.g.interface_style and box.theme!=room.g.interface_theme:
		box.theme=room.g.interface_theme
		box.get_theme_stylebox("panel").bg_color=Color(room.g.interface_style.bg,.82 if typing else .65)
		hint.modulate=room.g.interface_style.detail
	var h=164 if typing else clampi(log_view.get_content_height()+49,73,137)
	if box.custom_minimum_size.y!=h:
		box.custom_minimum_size.y=h
		box.size.y=h
		box.position.y=606-h
	box.mouse_filter=Control.MOUSE_FILTER_STOP if typing else Control.MOUSE_FILTER_IGNORE
	log_view.mouse_filter=box.mouse_filter

func answer(text):
	var units=bots()
	if units.is_empty():
		publish("Hệ thống","Chưa có bot trong trận.")
		return
	var tag=text.get_slice(" ",0).substr(1).to_lower()
	var query=text.substr(tag.length()+1).strip_edges().to_lower()
	if tag=="" or query=="":
		publish("Hệ thống","Gõ @An giữ góc trái hoặc @An#1 kèm lời nhắn.")
		return
	var matches=[]
	for i in units.size():
		var nick=name_for(i).to_lower()
		if tag in [nick,nick+"#"+str(i+1),str(i+1)]:matches.append(i)
	if matches.size()!=1:
		publish("Hệ thống","Trùng tên. Thêm # và số sau tên bot." if matches.size()>1 else "Không tìm thấy bot. Gõ @ để xem danh sách.")
		return
	var i=matches[0]
	var bot=units[i]
	var nick=name_for(i)+"#"+str(i+1)
	if bot.phase==bot.Phase.DOWN or bot.fight.enemy.hp<=0:
		publish("Hệ thống",nick+" đã bị hạ.")
		return
	if bot.phase==bot.Phase.OPEN:
		publish("Hệ thống",nick+" chưa vào sân.")
		return
	# Only use this bot's own condition. Chat cannot modify simulation or perception.
	var reply="Nghe rõ. Cậu muốn hỏi gì?"
	if "vị trí" in query or "ở đâu" in query:reply="Muốn biết thì tự tìm đi."
	elif "máu" in query or "khỏe" in query:reply="Đang bị thương, để tớ thở đã." if bot.fight.enemy.hp<60 else "Vẫn trụ được."
	elif "góc" in query or "giữ" in query:reply="Góc trái à? Đừng hòng dụ tôi." if "trái" in query else "Tôi tự chọn góc của mình."
	elif "chào" in query or "hello" in query:reply="Chào nhé, gặp nhau ngoài sân!"
	elif "bắn" in query:reply="Đang nạp đạn." if bot.fight.bot_reload>0 else "Để xem ai nhanh hơn."
	publish("Bot "+nick,reply)
