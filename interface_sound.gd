extends AudioStreamPlayer

const KEYS=["classic","noel","new_year","winter","summer","spring","autumn","tnt"]
var game
var streams={}
var suppress_click_until=0
var last_click=-1000

func setup(owner):
	game=owner
	max_polyphony=2
	game.add_child(self)
	game.ui.child_entered_tree.connect(bind_control)

func bind_control(control):
	if control is OptionButton:
		control.pressed.connect(request_click)
		control.item_selected.connect(func(_index):request_click())
	elif control is BaseButton:
		control.pressed.connect(request_click)
	elif control is HSlider:
		control.drag_ended.connect(func(changed):
			if changed:request_click())

func request_click():
	if game.playing:return
	# Let navigation and setting changes select the destination style first.
	play_click.call_deferred()

func play_click():
	var now=Time.get_ticks_msec()
	if now<suppress_click_until or now-last_click<70:return
	last_click=now
	play_cue("click")

func transition():
	if play_cue("page"):suppress_click_until=Time.get_ticks_msec()+100

func play_cue(kind: String):
	var volume=float(game.opt("Volume"))
	if volume<=0.:return false
	var selected=int(game.opt("Interface style"))
	var path="res://sound/interface/%s_%s.wav"%[KEYS[selected],kind]
	if not streams.has(path):
		if not FileAccess.file_exists(path):return false
		streams[path]=AudioStreamWAV.load_from_file(path)
	var cue=streams[path]
	if not cue:return false
	stream=cue
	volume_db=linear_to_db(volume*(.42 if kind=="click" else .34))
	play()
	return true
