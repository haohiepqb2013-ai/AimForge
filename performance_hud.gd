extends RefCounted
const Recorder=preload("res://frame_recorder.gd")

const METRICS=["FPS","1% low","Thời gian khung hình","Draw calls","Primitive","VRAM"]
const DEFAULT_MASK=1
const SECTION="performance_hud"

var g
var card:PanelContainer
var readout:Label
var options:PanelContainer
var window_samples=PackedFloat32Array()
var frame_at=0
var next_read=0

func _init(game):
	g=game

func mask():
	var value=g.cfg.get_value(SECTION,"metrics",DEFAULT_MASK)
	return (value & 63) if value is int else DEFAULT_MASK

func set_metric(on:bool,index:int):
	var bit=1<<index
	g.cfg.set_value(SECTION,"metrics",(mask()|bit) if on else (mask() & ~bit))
	g.save()
	next_read=0

func reset():
	window_samples.clear()
	frame_at=0
	next_read=0

func panel(position:Vector2,parent:Node,z:int):
	var box=PanelContainer.new()
	box.position=position
	box.z_index=z
	var style=StyleBoxFlat.new()
	style.bg_color=Color("#101923ed")
	style.border_color=g.accent
	style.set_border_width_all(1)
	style.set_corner_radius_all(7)
	style.content_margin_left=12
	style.content_margin_right=12
	style.content_margin_top=6
	style.content_margin_bottom=6
	box.add_theme_stylebox_override("panel",style)
	box.theme=g.interface_theme
	parent.add_child(box)
	return box

func show_options(close_action:Callable):
	if is_instance_valid(options) and options.is_inside_tree():return
	options=panel(Vector2(780,106),g.ui,33)
	var list=VBoxContainer.new()
	options.add_child(list)
	var heading=Label.new()
	heading.text="Bảng hiệu năng"
	list.add_child(heading)
	for i in METRICS.size():
		var toggle=CheckButton.new()
		toggle.text=METRICS[i]
		toggle.button_pressed=bool(mask() & (1<<i))
		toggle.toggled.connect(set_metric.bind(i))
		list.add_child(toggle)
	for row in [["background","Nền",["Theo phong cách","Đen","Không nền"],0],["alpha","Độ đậm nền",["25%","50%","75%","100%"],2],["font","Phông chữ",["Theo phong cách","Arial","Consolas"],0],["size","Cỡ chữ",["12","14","16","18"],1]]:
		var picker=OptionButton.new()
		for value in row[2]:picker.add_item(row[1]+"    /    "+value)
		picker.selected=choice(row[0],row[3],row[2].size())
		picker.item_selected.connect(change_look.bind(row[0]))
		list.add_child(picker)
	var close_button=Button.new()
	close_button.text="Xong"
	close_button.pressed.connect(close_action)
	list.add_child(close_button)

var last_look=[]
func choice(key,fallback,count):
	var value=g.cfg.get_value(SECTION,key,fallback)
	return value if value is int and value>=0 and value<count else fallback

func change_look(index,key):
	g.cfg.set_value(SECTION,key,index)
	g.save()
	next_read=0

func appearance():
	var bg=choice("background",0,3)
	var alpha=choice("alpha",2,4)
	var face=choice("font",0,3)
	var px=12+choice("size",1,4)*2
	var look=[bg,alpha,face,px,g.interface_style.index]
	if look==last_look:return
	last_look=look
	var style=card.get_theme_stylebox("panel")
	style.bg_color=Color(g.interface_style.bg if bg==0 else Color.BLACK,0. if bg==2 else (alpha+1)*.25)
	style.set_border_width_all(0)
	readout.add_theme_color_override("font_color",g.interface_style.ink)
	readout.add_theme_constant_override("outline_size",3)
	readout.add_theme_font_size_override("font_size",px)
	var font=g.interface_style.font
	if face>0:
		font=SystemFont.new()
		font.font_names=PackedStringArray(["Arial" if face==1 else "Consolas"])
		font.fallbacks=[ThemeDB.fallback_font]
	readout.add_theme_font_override("font",font)

func close_options():
	if is_instance_valid(options):
		options.hide()
		options.queue_free()
	options=null

func tick():
	var sample_started=Recorder.clock()
	recorded_tick()
	Recorder.finish_part(7,sample_started)

func recorded_tick():
	var flags=mask()
	if not g.playing or flags==0:
		if is_instance_valid(card):card.hide()
		reset()
		return
	var now=Time.get_ticks_usec()
	if frame_at>0:
		window_samples.append((now-frame_at)/1000.)
		if window_samples.size()>1440:window_samples.remove_at(0)
	frame_at=now
	if now<next_read and is_instance_valid(card) and card.is_inside_tree():return
	next_read=now+500000
	if not is_instance_valid(card) or not card.is_inside_tree():
		card=panel(Vector2(14,14),g.ui,22)
		card.modulate.a=1.
		card.mouse_filter=Control.MOUSE_FILTER_IGNORE
		readout=Label.new()
		readout.mouse_filter=Control.MOUSE_FILTER_IGNORE
		readout.add_theme_font_size_override("font_size",12)
		card.add_child(readout)
		last_look=[]
	appearance()
	var lines=PackedStringArray()
	if flags&1:lines.append("%d FPS"%Engine.get_frames_per_second())
	if flags&2 and window_samples.size()>=30:
		var sorted=window_samples.duplicate()
		sorted.sort()
		var count=ceili(sorted.size()*.01)
		var total=0.
		for i in count:total+=sorted[sorted.size()-1-i]
		lines.append("1%% low   %.1f FPS"%(1000.*count/maxf(total,.001)))
	if flags&4 and not window_samples.is_empty():
		lines.append("Khung hình   %.1f ms"%window_samples[-1])
	if flags&8:lines.append("Draw calls   %d"%Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	if flags&16:lines.append("Primitive   %d"%Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	if flags&32:lines.append("VRAM Godot   %.1f MiB"%(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.))
	var rows=PackedStringArray()
	for i in range(0,lines.size(),2):
		rows.append(lines[i]+("   •   "+lines[i+1] if i+1<lines.size() else ""))
	readout.text="\n".join(rows)
	card.size=Vector2.ZERO
	card.show()
