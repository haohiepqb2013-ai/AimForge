extends RefCounted
# The scene owns input, drawing and timing. A block owns its samples until committed.
signal block_started(drill: String, number: int)
signal view_changed(hfov: float)
signal aim_changed(aim: Vector2)
signal target_changed(pos: Vector2, radius: float, shown: bool)
signal finished(report: Dictionary)

enum Mode { TACTICAL, TRACKING }

const STEPS=["","Độ nhạy","Góc nhìn","Đối chứng"]
const LEVELS=["Nhanh","Cân bằng","Chuyên sâu"]
const LABELS={"micro":"Vẩy gần","micro_far":"Bia nhỏ ở xa","close_track":"Bám gần","coverage":"Rìa mở","medium":"Vẩy vừa","wide":"Xoay rộng","peripheral":"Ngoại vi","smooth":"Bám mượt","reactive":"Bám đổi hướng"}
const Profiles=preload("res://calibration_profiles.gd")
var intro_button
var journal=preload("res://calibration_log.gd").new()
var conditions=[]
var unstable=false
var changed=false
var frames=0
var frame_time=0.
var min_dt=INF
var max_dt=0.

func aspect()->float:
	var size=g.get_viewport().get_visible_rect().size
	return float(size.x)/maxf(size.y,1.)

func native(h):
	return Profiles.native_angle(g.opt("Game"),h,aspect())

func snapshot():
	return [g.opt("Game"),g.opt("DPI"),g.get_window().size,g.opt("FOV"),g.opt("Custom yaw"),aspect(),g.opt("Sensitivity"),g.cfg.get_value("calibration","fov_game_"+str(g.opt("Game")),-1)]

func start_session():
	fov_result={}
	discomfort={}
	if g.testing:journal.path="user://lab_test_%d.csv"%OS.get_process_id()
	conditions=snapshot()
	journal.begin()
	unstable=false
	changed=false

func warning():
	if journal.failed:return "Không ghi được dữ liệu lượt đo."
	if changed:return "Thông số đã đổi. Hãy bắt đầu lại."
	if unstable:return "FPS dao động. Nên đo lại."
	return ""

func export_trials():
	var dest=journal.export_csv()
	g.hint_line.text="Chưa xuất được dữ liệu." if dest.is_empty() else "Đã xuất  •  "+dest
	if not dest.is_empty() and not g.testing:OS.shell_show_in_file_manager(dest)

const FLICKS=[4,8,12]
const SEGMENTS=[3,6,10]
const WARMUP=[1,2,3]
const MAX_ROUNDS=[1,2,3]

const WEIGHTS := {
	Mode.TACTICAL: {"micro": .35, "medium": .30, "wide": .10, "smooth": .10, "reactive": .15},
	Mode.TRACKING: {"micro": .10, "medium": .15, "wide": .15, "smooth": .30, "reactive": .30},
}
const DRILLS := {
	"coverage":{"dist":Vector2.ZERO,"r":.65,"limit":1.30},
	"close_track":{"r":2.8},  # dist: góc xuất hiện; r: bán kính bia; limit: giây
	"micro": {"dist": Vector2(3, 14), "r": 0.6, "limit": 1.5},
	"micro_far": {"dist": Vector2(8, 14), "r": 0.35, "limit": 1.8},
	"medium": {"dist": Vector2(45, 75), "r": 1.5, "limit": 2.0},
	"wide": {"dist": Vector2(120, 170), "r": 2.5, "limit": 3.0},
	"peripheral": {"dist": Vector2(35, 55), "r": 1.2, "limit": 1.5},
	"smooth": {"r": 2.0}, "reactive": {"r": 2.0},
}

var g
var stage=0
var level=0
var mode=Mode.TACTICAL
var fov_locked=true
var baseline=[]
var pair=[]
var current=[]
var pool=[]
var jobs=[]
var rounds=[]
var trial=0
var part=0
var seconds=7.
var warmup=false
var practice=false
var rng=RandomNumberGenerator.new()
var schedule=RandomNumberGenerator.new()
var confirmed=false
var message=""
var matches=0
var usable=0
var veil
var intro_time=0.
var previous_look=Vector3.ZERO
var laser_ready=false
var screen_progress
var step_text
var run_seed=0
var no_data=false
var practice_scores=[]
var block={}
var results={}
var report_data={}
var progress=[]
var iteration=0
var lo=0.
var hi=0.
var measured=false
var missing=[]
var redo=[]
var solo=Callable() # Huấn luyện viên chạy riêng một khối bài
var samples=[]
var engaged=false
var running=false
var aim=Vector2.ZERO
var last_aim=Vector2.ZERO
var goal=Vector2.ZERO
var tr={}
var count=0
var move_dir=1.
var next_flip=0.
var vel_hist=[]
var visible_target=false
var flip_time=-1.
var tracking_time=0.

func _init(game):
	g=game
	block_started.connect(_mount)
	view_changed.connect(_view)
	aim_changed.connect(_look)
	target_changed.connect(_draw_target)
	finished.connect(_save_result)

func read_current():
	var id=g.opt("Game")
	var angle=Profiles.snap_view(id,g.opt("FOV"),aspect())
	if g.cfg.has_section_key("calibration","fov_game_"+str(id)):
		angle=Profiles.horizontal(id,g.cfg.get_value("calibration","fov_game_"+str(id)),aspect())
	return [float(g.opt("Sensitivity")),angle]
func is_tracking():
	return part==2
func cm_for(v):
	return 914.4/(g.opt("DPI")*g.rate(g.opt("Game"),v))
func format_sen(s):
	return ("%.3f"%s)+("%" if g.opt("Game")==4 else "")
func native_setting():
	var id=g.opt("Game")
	var box=SpinBox.new()
	box.name="NativeLabFOV"
	box.theme=g.interface_theme
	box.min_value=Profiles.MINIMUM[id]
	box.max_value=Profiles.MAXIMUM[id]
	box.value=native(read_current()[1])
	box.editable=not Profiles.fixed(id)
	box.position=Vector2(1000,291)
	box.size=Vector2(190,42)
	box.suffix="°"
	box.get_line_edit().text_changed.connect(func(_text):box.set_meta("dirty",true))
	box.value_changed.connect(func(v):g.cfg.set_value("calibration","fov_game_"+str(id),int(v)))
	g.ui.add_child(box)
	g.label("FOV trong game  •  "+Profiles.BASIS[id],686,300,16,g.DIM)

func heading(t,sub):
	g.shell(0,"")
	# This panel is outside all timed trials and never intercepts input.
	var curtain=g.panel(0,77,1280,608,g.BG)
	curtain.z_index=8
	var tween=curtain.create_tween()
	tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(curtain,"modulate:a",0.,.24)
	tween.tween_callback(curtain.queue_free)
	g.panel(0,77,1280,608,g.BG)
	g.label("CHƠI    /    SENS  +  FOV",53,99,14,g.accent)
	g.label(t,51,125,30)
	g.label(sub,53,172,16,g.DIM)
	g.tip(g.btn("Về Chơi",1062,114,166,g.home),"Rời bài đo. Cài đặt chỉ đổi khi bạn nhấn Áp dụng.")
const Days=preload("res://calibration_days.gd")
var test_date=""
var session_date=""
var latest_record={}

func today():
	return test_date if g.testing and test_date!="" else Time.get_date_string_from_system(false)

func adaptation():
	return g.cfg.get_value("calibration","adaptation",{})

func trial_matches(r):
	var a=adaptation()
	return not a.is_empty() and Days.matches(a,r)

func current_trial():
	var a=adaptation()
	return not a.is_empty() and related(a) and same(read_current(),a.test)

func clear_trial():
	if g.cfg.has_section_key("calibration","adaptation"):
		g.cfg.erase_section_key("calibration","adaptation")

func can_apply(r):
	if not r.get("ok",false) or not r.has("daily") or not related(r):return false
	if r.size_px!=g.get_window().size or r.unstable or r.short:return false
	if not adaptation().is_empty() and (not current_trial() or not trial_matches(r) or Days.day(r.date)<adaptation().due or Days.day(today())<adaptation().due):return false
	var rec=recommend()
	return rec.get("session","")==r.session and (same(read_current(),r.old) or current_trial())

func trial_menu():
	var a=adaptation()
	var rec=recommend()
	var active=not a.is_empty()
	heading("Theo dõi nhiều ngày","Cần hai ngày khác nhau với cùng cấu hình, DPI, độ phân giải, mức đo và kiểu ưu tiên.")
	if active:
		rec=a
		g.label("Đang dùng thử    •    "+fmt(a.test,a.ctx[0],a.aspect),54,222,21,g.accent)
		var left=a.due-Days.day(today())
		g.label("Bắt đầu "+a.start+"    •    Đo lại "+Days.date_for(a.due)+"    •    "+("Còn %d ngày"%left if left>0 else "Đã đến ngày đo lại"),54,274,18)
		var prev=g.cfg.get_value("calibration","previous",[])
		if prev.size()>=5:g.btn("Hoàn tác",54,591,210,restore.bind(prev))
		if not current_trial() or a.size_px!=g.get_window().size:
			g.label("Hồ sơ hoặc màn hình đã đổi. Hãy khôi phục điều kiện ban đầu để đo tiếp.",54,348,17,g.accent)
			return
		var last=recommend()
		if can_apply(last):
			g.btn("Giữ mức mới",958,590,254,set_logged.bind(last),true)
		else:
			g.btn("Đối chứng lại",958,590,254,compare.bind(a),true).disabled=left>0
	else:
		if rec.is_empty() or not same(read_current(),rec.old) or same(rec.old,rec.test):
			g.label("Chưa có cặp cần theo dõi. Hãy hoàn thành một lần đối chứng.",54,260,19)
			g.btn("Về bài đo",54,592,200,intro)
			return
		g.label("Gốc    "+fmt(rec.old,rec.ctx[0])+"      →      Thử    "+fmt(rec.test,rec.ctx[0]),54,223,21,g.accent)
		g.label("Chọn thời gian dùng thử trong AimForge. Cài đặt sẽ giữ đến khi bạn xác nhận hoặc hoàn tác.",54,273,17)
		if not rec.unstable:
			for i in 5:g.btn("%d ngày"%(3+i),54+i*169,325,151,start_trial.bind(rec,3+i))
		else:g.label("Phiên vừa rồi không ổn định. Hãy đối chứng lại trước khi dùng thử.",54,333,16,g.accent)
		g.btn("Đối chứng lại",958,590,254,compare.bind(rec),true)
	g.btn("Về bài đo",284,591,199,intro)
	var last=recommend()
	if last.has("daily"):
		g.label("Kết quả gần nhất    •    "+last.daily.status,54,397,18,g.accent)
		for i in last.daily.recent.size():
			var d=last.daily.recent[i]
			g.label("%s     •     %d phiên     •     %+.2f điểm trung bình     •     %s"%[d.date,d.count,d.gain,"Đạt" if d.pass_day else "Chưa đạt"],54,437+36*i,16)
	g.label("Mỗi ngày tính một lần. Cả hai ngày cần tăng ít nhất 2 điểm và có cận dưới 95% trên 0.",54,537,16,g.DIM)

func start_trial(r,n):
	if r.get("unstable",false) or n<3 or n>7 or not adaptation().is_empty() or not related(r) or not same(r.old,read_current()):return
	if same(r.old,r.test) or r.get("protocol",0)!=4 or r.size_px!=g.get_window().size:return
	remember_original()
	var a={"start":today(),"due":Days.day(today())+n}
	for k in ["protocol","size_px","old","test","ctx","aspect","weight","level"]:a[k]=r[k]
	g.cfg.set_value("calibration","adaptation",a)
	apply_pair(r.test)
	intro()

func intro():
	measuring=false
	reach=0.
	g.room.share_exercise("lab")
	solo=Callable()
	measured=false
	running=false
	var game=int(g.opt("Game"))
	fov_locked=Profiles.fixed(game) or g.cfg.get_value("calibration","lock_"+str(game),false)
	mode=clampi(int(g.cfg.get_value("calibration","weight_"+str(game),Mode.TACTICAL)),0,1)
	heading("Tìm độ nhạy & góc nhìn","Giữ nguyên DPI và tư thế. Vẩy gần, vẩy vừa, xoay rộng, ngoại vi, bám mượt và bám đổi hướng.")
	var now=read_current()
	g.panel(52,215,1176,87,g.PANEL)
	g.label(g.GAMES[g.opt("Game")]+"    /    %d DPI"%g.opt("DPI"),76,228,15,g.DIM)
	g.label("Sens  %s       •       %.1f cm/360°       •       FOV game  %d° (%s)    /    Ngang %.1f°"%[format_sen(now[0]),cm_for(now[0]),native(now[1]),Profiles.BASIS[game],now[1]],76,251,18,g.accent)
	intro_button=g.btn("Chỉnh chuột",1034,236,168,g.open_section.bind(0))
	g.tip(intro_button,"Kiểm tra loại game, DPI và độ nhạy trước khi đo.")
	for i in 3:
		var x=53+i*395
		g.label("0%d    %s"%[i+1,STEPS[i+1]],x,326,19)
		g.label(["So nhiều mức vẩy và bám bia","Giữ FOV hiện tại, bỏ qua bước này" if fov_locked else "Bia xa, ngoại vi và bám gần","So mù theo cặp với cấu hình gốc"][i],x,355,15,g.DIM)
		var info="Dò độ nhạy bỏ %d bia làm quen hoặc 2 đoạn bám. Mỗi đoạn 2 giây. Đối chứng 2 vòng đảo thứ tự."%maxi(2,WARMUP[i])
		g.tip(g.btn(LEVELS[i],x,407,381,prepare.bind(i),i==1,56),info)
		g.label("%d bia    /    %d đoạn bám    /    ≤ %d vòng sens"%[FLICKS[i],SEGMENTS[i],MAX_ROUNDS[i]],x+3,473,15,g.DIM)
	g.tip(g.btn("Ưu tiên   •   "+("Chiến thuật" if mode==Mode.TACTICAL else "Tracking"),53,522,271,toggle_mode),"Chiến thuật ưu tiên các cú vẩy gần và vừa. Tracking ưu tiên cả hai bài bám.")
	var lock=g.btn("FOV   •   "+("Cố định" if Profiles.fixed(game) else ("Đã khóa" if fov_locked else "Được thử")),341,522,208,toggle_lock,fov_locked)
	lock.disabled=Profiles.fixed(game)
	g.label("Giữ nguyên DPI, kích thước cửa sổ và FOV trong suốt phiên.",573,525,15,g.DIM)
	g.label("Thời gian đo trong game, chưa gồm trễ thiết bị và màn hình.",573,551,15,g.DIM)
	g.tip(g.btn("Xuất CSV lượt đo",566,596,172,export_trials),"Xuất các lượt gần nhất, gồm cả lượt làm quen.")
	g.label("Hồ sơ cũ CS2 / Apex → chọn riêng Apex trong Chỉnh chuột." if game==1 else ("FOV Apex là giá trị ước tính theo thanh chỉnh." if game==5 else ""),54,305,14,g.DIM)
	g.tip(g.btn("Làm nóng   •   30 s",53,596,223,train.bind(now,true)),"Thử Flick rồi Tracking trước khi đo. Không ghi điểm vào lịch sử.")
	var r=g.cfg.get_value("calibration","previous",[])
	var a=adaptation()
	g.btn("Theo dõi" if a.is_empty() else "Đang thử",751,596,197,trial_menu)
	if r.size()>=5:
		g.tip(g.btn("Hoàn tác lần áp dụng",294,596,255,restore.bind(r)),"Khôi phục hồ sơ game, DPI, độ nhạy và góc nhìn trước lần áp dụng.")
	g.tip(g.btn("Lịch sử & đề xuất",962,596,266,history_view),"Xem các cấu hình đã đo và so lại với mức hiện tại.")
	g.label(tip_text(recommend()),54,653,15,g.accent)
func context_ok(r):
	return r.size()>=5 and r[2]==g.opt("Game") and r[3]==g.opt("DPI") and (g.opt("Game")!=3 or is_equal_approx(r[4],g.opt("Custom yaw")))
func context():
	return [g.opt("Game"),g.opt("DPI"),g.opt("Custom yaw")]
func apply_pair(v):
	g.cfg.set_value("options","Sensitivity",v[0])
	g.cfg.set_value("options","FOV",v[1])
	g.cfg.set_value("calibration","fov_game_"+str(g.opt("Game")),native(v[1]))
	g.save()
func remember_original():
	var id=str(g.opt("Game"))
	g.cfg.set_value("calibration","prior_native",g.cfg.get_value("calibration","fov_game_"+id,-1))
	g.cfg.set_value("calibration","previous",[float(g.opt("Sensitivity")),g.opt("FOV")]+context())

func restore(r):
	if not context_ok(r):
		g.cfg.set_value("options","Game",r[2])
		g.cfg.set_value("options","DPI",r[3])
		if r[2]==3:g.cfg.set_value("options","Custom yaw",r[4])
	clear_trial()
	g.cfg.erase_section_key("calibration","previous")
	var key="fov_game_"+str(g.opt("Game"))
	var prior=g.cfg.get_value("calibration","prior_native",-1)
	if prior>=0:g.cfg.set_value("calibration",key,prior)
	elif g.cfg.has_section_key("calibration",key):g.cfg.erase_section_key("calibration",key)
	g.cfg.set_value("options","Sensitivity",r[0])
	g.cfg.set_value("options","FOV",r[1])
	g.save()
	intro()
func apply():
	if conditions!=snapshot():
		g.hint_line.text="Thông số đã đổi. Hãy đo lại trước khi áp dụng."
		return
	if confirmed:set_logged(latest_record)

func toggle_mode():
	g.cfg.set_value("calibration","weight_"+str(g.opt("Game")),1-mode)
	g.save()
	intro()

func toggle_lock():
	if Profiles.fixed(g.opt("Game")):return
	g.cfg.set_value("calibration","lock_"+str(g.opt("Game")),not fov_locked)
	g.save()
	intro()

func run_drill(drill,l,done:Callable):
	start_session()
	solo=done
	level=l
	stage=0
	practice=false
	warmup=false
	no_data=false
	schedule.randomize()
	jobs=[_block(drill,read_current(),schedule.randi(),"solo")]
	results={}
	redo=[0]
	trial=0
	launch()

func begin(l):
	start_session()
	fov_locked=Profiles.fixed(g.opt("Game")) or fov_locked
	g.room.share_exercise("measure",l)
	solo=Callable()
	level=l
	baseline=read_current()
	pair=baseline.duplicate()
	practice=false
	warmup=false
	stage=1
	plan()

func plan():
	confirmed=false
	no_data=false
	practice_scores.clear()
	report_data={}
	schedule.randomize()
	if stage==1:
		unstable=false
		progress=[]
		iteration=0
		waves=[]
		details_by_cm={}
		region={}
		lo=cm_for(g.bounded(200.))
		hi=cm_for(g.bounded(0.))
		if reach>0. and pad>0.:hi=minf(hi,2.*minf(pad,reach))
		_queue_sens()
	elif stage==2:_queue_fov()
	else:_queue_validation()

func _at_rate(k):
	return float(g.bounded(snappedf(g.inverse(g.opt("Game"),k),.001)))

func _shuffle(a):
	for i in range(a.size()-1,0,-1):
		var j=schedule.randi_range(0,i)
		var v=a[j]
		a[j]=a[i]
		a[i]=v

func _block(drill,config,seed_value,tag):
	return {"drill":drill,"config":config.duplicate(),"seed":seed_value,"tag":tag,"samples":[],"valid":false}

const Region=preload("res://calibration_region.gd")
var waves=[]
var region={}
var details_by_cm={}
var pad_box
var grip_box
var sweep_label
var sweep_counts=0.
var measuring=false
var reach=0.
var pad=0.
var grip=0

func prepare(l):
	level=l
	reach=0.
	heading("Chuẩn bị đo   /   "+LEVELS[l],"Xác nhận game, DPI và độ nhạy đang dùng. Chỉnh lại nếu thông tin chưa đúng.")
	g.label("%s    •    %d DPI    •    Độ nhạy %s    •    %.1f cm/360°"%[g.GAMES[g.opt("Game")],g.opt("DPI"),format_sen(read_current()[0]),cm_for(read_current()[0])],54,227,20)
	g.btn("Chỉnh hồ sơ",970,214,250,edit_profile)
	g.label("Khoảng trống một phía (cm)",55,305,17)
	pad_box=SpinBox.new()
	pad_box.min_value=1
	pad_box.max_value=200
	pad_box.step=.5
	pad_box.value=g.cfg.get_value("calibration","pad",30.)
	pad_box.position=Vector2(354,292)
	pad_box.size=Vector2(170,48)
	g.ui.add_child(pad_box)
	g.label("Kiểu cầm",655,305,17)
	grip_box=OptionButton.new()
	for t in ["Cả lòng bàn tay","Co ngón","Đầu ngón","Khác"]:grip_box.add_item(t)
	grip_box.select(clampi(g.cfg.get_value("calibration","grip",0),0,3))
	grip_box.position=Vector2(799,292)
	grip_box.size=Vector2(420,48)
	g.ui.add_child(grip_box)
	g.label("Đặt chuột ở giữa. Giữ phím cách, vung ngang thoải mái về một phía rồi thả phím.",54,379,18)
	sweep_label=g.label("Chưa đo khoảng vung tay. Có thể đo lại trước khi bắt đầu.",54,429,18,g.accent)
	g.label("Chỉ thử mức đủ chỗ quay 180°. Mỗi mức có 3 bài vẩy và 2 bài bám, theo hai thứ tự.",54,494,16,g.DIM)
	g.btn("Quay lại",54,594,220,intro)
	g.btn("Bắt đầu đo",892,590,326,confirm_setup,true,54)

func edit_profile():
	intro()
	g.open_section(0)

func sweep_input(e):
	if not is_instance_valid(sweep_label) or not sweep_label.is_inside_tree() or sweep_label.is_queued_for_deletion():return false
	if e is InputEventKey and e.keycode==KEY_SPACE and not e.echo:
		measuring=e.pressed
		if measuring:
			sweep_counts=0.
			Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
			sweep_label.text="Vung chuột ngang rồi thả phím cách."
		else:
			Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
			reach=absf(sweep_counts)*2.54/g.opt("DPI")
			sweep_label.text="Đã đo %.1f cm    •    Giới hạn %.1f cm/360°"%[reach,2.*minf(reach,pad_box.value)]
		return true
	if measuring and e is InputEventMouseMotion:
		sweep_counts+=e.screen_relative.x
		return true
	if measuring and e is InputEventKey and e.keycode==KEY_ESCAPE:
		measuring=false
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		reach=0.
		sweep_label.text="Đã hủy. Giữ phím cách để đo lại."
		return true
	return measuring

func confirm_setup():
	pad_box.apply()
	if reach<1.:
		sweep_label.text="Hãy giữ phím cách và vung chuột trước khi đo."
		return
	pad=pad_box.value
	grip=grip_box.selected
	g.cfg.set_value("calibration","pad",pad)
	g.cfg.set_value("calibration","grip",grip)
	g.save()
	begin(level)

func warm_count():
	if stage==1:return 2 if _is_tracking() else maxi(2,WARMUP[level])
	return 1 if _is_tracking() else WARMUP[level]

func sens_at(cm):
	return _at_rate(914.4/(cm*g.opt("DPI")))

func _queue_sens():
	jobs=[]
	var candidates=Region.initial(cm_for(baseline[0]),lo,hi) if waves.is_empty() else Region.refine(region,lo,hi)
	var levels=[]
	for cm in candidates:
		var v=sens_at(cm)
		if cm_for(v)>hi+.000001:v=g.bounded(v+.001)
		if cm_for(v)<=hi+.000001 and not levels.has(v):levels.append(v)
	if levels.size()<(4 if waves.is_empty() else 2):
		heading("Chưa đủ mức để đo","Giới hạn game hoặc khoảng vung quá hẹp. Hãy kiểm tra lại hồ sơ và đo lại.")
		g.btn("Đo lại",54,460,215,prepare.bind(level))
		return
	var drills=WEIGHTS[mode].keys()
	_shuffle(drills)
	if drills[0] in ["smooth","reactive"]:
		var first=drills.find("micro")
		drills[first]=drills[0]
		drills[0]="micro"
	for d in drills:
		_shuffle(levels)
		for repeat in 2:
			var shared_seed=schedule.randi()
			for v in levels:jobs.append(_block(d,[v,baseline[1]],shared_seed,v))
			levels.reverse()
	_run_jobs()

const FovStudy=preload("res://calibration_fov.gd")
var narrow=90.
var wide=90.
var fov_result={}
var discomfort={}
var picked=""
var shown_at=-1.

func detection():
	return measured and ((stage in [2,3] and block.drill in ["peripheral","coverage"]) or (solo.is_valid() and block.drill=="peripheral"))

func _queue_fov():
	jobs=[]
	var id=g.opt("Game")
	if Profiles.fixed(id) or fov_locked:
		pair[1]=baseline[1]
		stage=3
		_queue_validation()
		return
	discomfort.clear()
	fov_result={}
	var levels=Profiles.LEVELS[id].duplicate()
	var origin=native(baseline[1])
	if not levels.has(origin):levels.append(origin)
	narrow=Profiles.horizontal(id,levels.min(),aspect())
	wide=Profiles.horizontal(id,levels.max(),aspect())
	_shuffle(levels)
	var drills=FovStudy.SKILLS.duplicate()
	if wide-narrow>4.:drills.append("coverage")
	for repeat in 2:
		var seeds={}
		for d in drills:seeds[d]=schedule.randi()
		for f in levels:
			var h=Profiles.horizontal(id,f,aspect())
			for d in drills:jobs.append(_block(d,[pair[0],h],seeds[d],str(f)))
		levels.reverse()
	_run_jobs()

func _queue_validation():
	session_date=today()
	journal.begin()
	jobs=[]
	var drills=WEIGHTS[mode].keys()
	if pair[1]!=baseline[1]:
		narrow=minf(pair[1],baseline[1])
		drills.append("peripheral")
	var first_new=schedule.randf()<.5
	for repeat in 2:
		_shuffle(drills)
		var seeds={}
		for d in drills:seeds[d]=schedule.randi()
		var use_new=first_new if repeat==0 else not first_new
		for k in 2:
			for d in drills:
				jobs.append(_block(d,pair if use_new else baseline,seeds[d],"new" if use_new else "base"))
			use_new=not use_new
	_run_jobs()

func _run_jobs():
	measured=true
	trial=0
	results={}
	redo=range(jobs.size())
	launch()

func retry_missing():
	if missing.is_empty():return
	redo=missing.duplicate()
	trial=0
	no_data=false
	launch()

func train(v,pre):
	if pre:g.room.share_exercise("warm")
	measured=false
	practice=true
	warmup=pre
	practice_scores=[]
	current=v.duplicate()

	trial=0
	seconds=15. if pre else 10.
	launch()
func launch():
	running=false
	laser_ready=false
	part=0
	if practice:
		run_seed=780 if warmup else [125,345,782][trial]
		rng.seed=run_seed
		g.start(3)
		g.bot.visible=false
		return
	measured=true
	block=jobs[redo[trial]]
	current=block.config.duplicate()
	part=2 if _is_tracking() else 0
	seconds=2. if _is_tracking() else DRILLS[block.drill].limit
	block_started.emit(block.drill,trial+1)

func _mount(_drill,_number):
	g.start(3)
	g.bot.visible=false
	view_changed.emit(current[1])
	if part==2:g.gear.equip(2)
	g.elapsed=-1.25 if trial>0 else -2.

func _view(hfov):
	g.cam.fov=hfov

func _look(a):
	g.cam.rotation=Vector3(deg_to_rad(a.y),-deg_to_rad(wrapf(a.x,-180.,180.)),0.)

func _draw_target(pos,radius,shown):
	visible_target=shown
	# Preserve the angular radius at the distance for this drill.
	var ray=-Basis.from_euler(Vector3(deg_to_rad(pos.y),-deg_to_rad(wrapf(pos.x,-180.,180.)),0.)).z
	var distance=20. if block.drill=="micro_far" else (2. if block.drill=="close_track" else 4.)
	g.bot.position=g.cam.position+ray*distance
	g.bot.scale=Vector3.ONE*(distance*sin(deg_to_rad(radius))/.24)
	g.bot.visible=shown

func block_count():
	return (1 if warmup else 3) if practice else redo.size()

func instruction():
	if practice:return "Flick    /    Bắn từng bia, sau đó giữ laser để bám"
	if detection():return "Rìa mở   /   Bấm bắn khi thấy bia, có lượt trống" if block.drill=="coverage" else "Ngoại vi   /   Bấm bắn ngay khi thấy bia, không cần rê chuột"
	if _is_tracking():return LABELS[block.drill]+"    /    Giữ nút bắn và bám bia"
	if block.drill=="peripheral":return "Ngoại vi    /    Bia xa chỉ hiện trong 0,35 giây"
	return LABELS[block.drill]+"    /    Bắn từng bia theo hướng chỉ dẫn"

func pause():
	journal.flush()
	running=false
	heading("Đã tạm dừng","Các lượt đã xong được giữ trong phiên này. Lượt đang dở sẽ được đo lại từ đầu.")
	g.label("Lượt %d / %d     •     "%[trial+1,block_count()]+("Tập thử" if practice else STEPS[stage]),54,288,24,g.accent)
	g.btn("Tiếp tục",54,394,236,launch,true,54)
	g.btn("Rời bài đo",310,394,236,g.training.screen if solo.is_valid() and g.training else intro,false,54)
func target():
	g.bot.scale=Vector3.ONE
	if measured:
		g.bot.visible=false
		return
	var prev=g.bot.position
	for k in 15:
		var p=Vector3(rng.randf_range(-4.55,4.55),rng.randf_range(1.03,3.22),-9.5)
		if (g.hits==0 and absf(p.x)>1.55) or (g.hits>0 and p.distance_to(prev)>1.75):
			g.bot.position=p
			return
	g.bot.position=Vector3(2.5 if prev.x<0 else -2.5,1.73,-9.5)
func hud():
	intro_time=0.
	veil=g.panel(0,0,1280,720,Color("0c1521"))
	veil.z_index=1
	veil.modulate.a=.87
	screen_progress=g.panel(320,64,1,3,g.accent)
	screen_progress.z_index=3
	g.panel(320,74,640,41,Color(.025,.05,.09,.88)).z_index=2
	step_text=g.label("",343,82,17)
	step_text.z_index=3
	var text=("Làm nóng" if warmup else "Thích nghi") if practice else "0%d / 03    %s    •    %s"%[stage,STEPS[stage],LABELS[block.drill]]
	step_text.text="%s      •      Lượt %d / %d"%[text,trial+1,block_count()]
	if stage==1 and measured:step_text.text+="   Vòng %d"%(iteration+1)
	if solo.is_valid():step_text.text="Huấn luyện   •   "+LABELS[block.drill]
	if practice:step_text.text+="      •      %s   /   %d°"%[format_sen(current[0]),native(current[1])]
	step_text.add_theme_constant_override("outline_size",4)
	step_text.add_theme_color_override("font_outline_color",g.BG)
func transition(dt):
	intro_time+=dt
	var amount=.87*(1.-smoothstep(.0,.36,intro_time))
	if g.elapsed>=0:
		if part==1:
			amount=.88*smoothstep(.0,.2,1.-g.clock)
			amount*=smoothstep(.04,.49,g.clock)
		else:
			amount=0.
	veil.modulate.a=amount
func step(dt):
	transition(dt)
	if measured:
		_measure(dt)
		return
	if part==0 and not g.bot.visible:
		g.cam.rotation=Vector3.ZERO
		g.bot.visible=true
	var use=minf(g.clock,dt)
	g.clock=maxf(0.,g.clock-dt)
	g.cooldown-=dt
	if part==1:
		# Re-centre during the unscored second. Switch equipment only at maximum fade.
		var f=1.-g.clock
		var t=smoothstep(.04,.74,f)
		g.cam.rotation=Vector3(lerp_angle(previous_look.x,0.,t),lerp_angle(previous_look.y,0.,t),0.)
		if f>=.33 and not laser_ready:
			laser_ready=true
			g.gear.equip(2)
	g.pose_weapon(dt)
	if part==1:
		var t=1.-g.clock
		var dip=smoothstep(.0,.33,t)*(1.-smoothstep(.38,.88,t))
		g.weapon.position.y-=.076*dip
		g.weapon.rotation.x-=.63*dip
	if part==2:
		var t=seconds-g.clock
		var phase=run_seed*.781
		var speed=([.72,.94,1.18][trial] if practice and not warmup else 1.)
		g.bot.position=Vector3(3.12*sin(1.48*t*speed+phase)+.96*sin(2.51*t*speed+.23),1.85+.60*sin(2.35*t*speed+phase),-9.5)
		g.gear.trace(use)
	if g.bot.visible and not g.cam.is_position_in_frustum(g.bot.position):
		var dir=g.cam.to_local(g.bot.position)
		g.bearing.text="←   Trái" if dir.x<0 else "Phải   →"
		g.bearing.position=Vector2(573,139)
	else:g.bearing.text=""
	screen_progress.size.x=640.*clampf(1.-g.clock/(1. if part==1 else seconds),0.,1.)
	g.hud.text="Chuyển tâm" if part==0 else "Giữ nút bắn để bám bia bằng laser"
	if g.clock>0:return
	if part==0:
		part=1
		g.clock=1.
		g.bot.visible=false
		previous_look=g.cam.rotation
		g.actions.clear()
	elif part==1:
		part=2
		g.cam.rotation=Vector3.ZERO
		g.bot.visible=true
		g.clock=seconds
		g.pose_weapon(0.)
	else:
		finish_trial()
func finish_trial():
	if not practice:return
	practice_scores.append(clampf(100.*g.tracked/seconds,0.,100.))
	trial+=1
	if trial<block_count():
		launch()
	else:
		practice=false
		if warmup:
			warmup=false
			intro()
		else:report()
func begin_block() -> void:
	rng.seed = block.seed
	samples=[]
	engaged=false
	vel_hist.clear()
	flip_time=-1.
	tracking_time=0.
	count = 0
	aim = Vector2.ZERO
	last_aim = aim
	aim_changed.emit(aim)
	running = true
	_new_trial()

func _is_tracking() -> bool:
	return block.drill in ["smooth", "reactive","close_track"]

func _new_trial() -> void:
	last_aim=aim
	vel_hist.clear()
	frames=0
	frame_time=0.
	min_dt=INF
	max_dt=0.
	var d: Dictionary = DRILLS[block.drill]
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var flash := false
	var available=true
	shown_at=-1.
	if detection() or (stage==2 and block.drill=="micro_far"):
		aim=Vector2.ZERO
		last_aim=aim
		aim_changed.emit(aim)
	if _is_tracking():
		if count == 0:
			goal = aim
			move_dir = side
			next_flip = _flip_delay()
	else:
		var dist := rng.randf_range(d.dist.x, d.dist.y)
		var pitch := rng.randf_range(-4.0, 4.0)
		if detection():
			pitch=0.
			shown_at=rng.randf_range(.23,.68)
			var limit=FovStudy.common_limit(current[1] if solo.is_valid() else narrow,d.r)
			dist=rng.randf_range(limit*.73,limit)
			if block.drill=="coverage":
				dist=FovStudy.extra_angle(narrow,wide,d.r,maxi(0,count-warm_count()),FLICKS[level])
				available=FovStudy.fits(dist,d.r,current[1])
		elif stage==2 and block.drill=="micro_far":
			dist=minf(dist,FovStudy.common_limit(narrow,d.r))
			pitch=0.
		elif block.drill == "peripheral":
			flash = rng.randf() < 0.5
			if not flash:
				dist = rng.randf_range(6.0, 14.0)
		goal = Vector2(aim.x + side * dist, pitch)
	var r: float = d.r
	if block.drill == "peripheral" and not flash and not detection():
		r = 0.4
	if solo.is_valid() and g.training:r*=1.-.15*g.training.lab_adjust
	var off := _offset()
	tr = {"available":available,"t": 0.0, "start": aim, "dist": off.length(), "dir": off.normalized(), "r": r,
		"flash": flash, "onset": -1.0, "peak": 0.0, "landed": false, "over": 0, "under": 0,
		"error": null, "on": 0.0, "jit": 0.0, "shots": 0, "lags": []}
	target_changed.emit(goal, r,not detection())

func _offset() -> Vector2:
	return Vector2(wrapf(goal.x - aim.x, -180.0, 180.0), goal.y - aim.y)

func _flip_delay() -> float:
	if block.drill=="close_track":return .25 if tracking_time==0. else .5
	return rng.randf_range(0.4, 1.2) if block.drill == "reactive" else 1.6

func add_mouse(relative: Vector2) -> void:
	if not running or detection():
		return
	var k: float = g.rate(g.opt("Game"),current[0])
	aim.x += relative.x * k
	aim.y = clampf(aim.y - relative.y * k * (-1. if g.opt("Invert Y") else 1.), -89.0, 89.0)
	aim_changed.emit(aim)

func is_on_target():
	return running and _offset().length()<=tr.r

func context_changed():
	if changed:return true
	if snapshot()!=conditions or absf(g.cam.fov-current[1])>.02:
		changed=true
		journal.flush()
		running=false
		heading("Phiên đo bị gián đoạn","DPI, hồ sơ, độ phân giải hoặc FOV đã đổi. Kết quả chưa được áp dụng.")
		g.btn("Về bài đo",53,390,240,intro)
		return true
	return false

func _measure(dt):
	if context_changed():return
	if not running:begin_block()
	if solo.is_valid() and g.training and g.training.lab_secs>0:
		g.training.spent+=dt
		if g.training.spent>=g.training.lab_secs:
			running=false
			target_changed.emit(goal,tr.r,false)
			_complete_block()
			return
	frames+=1
	frame_time+=dt
	min_dt=minf(min_dt,dt)
	max_dt=maxf(max_dt,dt)
	if frames>=5 and max_dt>min_dt*1.8:unstable=true
	g.cooldown-=dt
	var tracking=_is_tracking()
	var duration=2. if tracking else DRILLS[block.drill].limit
	if detection():duration=shown_at+.95
	var use=minf(dt,maxf(0.,duration-tr.t))
	g.clock=duration-tr.t
	g.pose_weapon(dt)
	var warm=warm_count()
	var n=SEGMENTS[level] if tracking else FLICKS[level]
	var index=count-warm+1
	var caption="Làm quen  %d / %d"%[count+1,warm] if index<=0 else "Tính điểm  %d / %d"%[index,n]
	g.hud.text="%s   •   %s   •   %.1f s"%[LABELS[block.drill],caption,g.clock]+("   "+warning() if warning()!="" else "")
	g.bearing.text=""
	if not detection() and visible_target and not g.cam.is_position_in_frustum(g.bot.position):
		g.bearing.text="←   Trái" if _offset().x<0 else "Phải   →"
		g.bearing.position=Vector2(573,139)
	if detection():
		g.hud.text=instruction()
		tr.t+=use
		if tr.available and not visible_target and tr.t>=shown_at:
			shown_at=tr.t
			target_changed.emit(goal,tr.r,true)
		if tr.t>=duration-.000001:_finish_trial(false)
		return
	screen_progress.size.x=640.*(count+tr.t/duration)/(warm+n)
	_tick_trial(use)

func _tick_trial(delta: float) -> void:
	if not running or delta <= 0.0:
		return
	# Interpolate only within the observed frame. No synthetic mouse events.
	var start=last_aim
	var end=aim
	var vel: Vector2 = (end-start)/delta
	last_aim=end
	var steps=clampi(ceili(delta*720.-.00001),1,72)
	var tracking=_is_tracking()
	if tracking:g.gear.trace(delta)
	for i in steps:
		aim=start.lerp(end,float(i+1)/steps)
		_sample_motion(delta/steps,vel)
	aim=end
	if tracking:
		target_changed.emit(goal,tr.r,true)
		if tr.t>=2.-.000001:_finish_trial(false)
		return
	if tr.flash and tr.t>=.35-.000001 and visible_target:
		target_changed.emit(goal,tr.r,false)
	if tr.t>=DRILLS[block.drill].limit-.000001:_finish_trial(false)

func _sample_motion(delta:float,vel:Vector2):
	tr.t += delta
	if _is_tracking():
		_move_target(delta, vel)
		if g.held(9) and count>=warm_count():engaged=true
	if is_on_target() and (not _is_tracking() or g.held(9)):
		tr.on += delta
	# Jitter: phần vận tốc lệch khỏi trung bình trượt 100 ms
	vel_hist.append([vel,delta])
	tr.span=tr.get("span",0.)+delta
	tr.velocity_sum=tr.get("velocity_sum",Vector2.ZERO)+vel*delta
	while tr.span>.100001 and vel_hist.size()>1:
		var oldest=vel_hist.pop_front()
		tr.span-=oldest[1]
		tr.velocity_sum-=oldest[0]*oldest[1]
	tr.jit+=(vel-tr.velocity_sum/tr.span).length_squared()*delta
	var speed=vel.length()
	if tr.onset<0. and speed>30.:tr.onset=maxf(0.,tr.t-delta)
	if _is_tracking():return
	tr.peak=maxf(tr.peak,speed)
	if tr.peak>60. and speed<tr.peak*.2:_land()

func _move_target(delta: float, vel: Vector2) -> void:
	tracking_time+=delta
	var left=delta
	# Split at each reversal so sequences stay paired even at different FPS.
	while left>0.:
		var span=minf(left,next_flip)
		goal.x+=move_dir*(minf(70.,(narrow*.5-3.5)*4.) if block.drill=="close_track" else 30.)*span
		next_flip-=span
		left-=span
		if next_flip<=0.:
			move_dir=-move_dir
			next_flip=_flip_delay()
			flip_time=-1.
			if block.drill=="reactive" and signf(vel.x)!=move_dir:
				flip_time=tracking_time-left
	if flip_time >= 0.0 and vel.x * move_dir > 15.0:
		var lag: float = tracking_time - flip_time
		if lag >= 0.1:  # nhanh hơn 100 ms là đoán trước
			tr.lags.append(lag)
		flip_time = -1.0

func _land() -> void:
	# Điểm kết thúc cú vẩy đầu tiên so với tâm bia, theo trục hướng tới bia
	if tr.landed or (tr.onset < 0.0 and aim.is_equal_approx(tr.start)):
		return
	tr.landed = true
	var err: float = (aim - tr.start).dot(tr.dir) - tr.dist
	tr.error=err
	tr.over = int(err > tr.r)
	tr.under = int(err < -tr.r)

func shoot() -> void:
	if not running or _is_tracking() or context_changed():
		return
	if detection():
		tr.shots=1
		if count>=warm_count():engaged=true
		_finish_trial(visible_target and tr.available and tr.t-shown_at>=.1)
		return
	_land()
	tr.shots += 1
	if count>=warm_count():engaged=true
	if is_on_target():
		g.hits+=1
		g.hit_mark=.105
		g.reticle.queue_redraw()
		g.radio.play("hit")
		_finish_trial(true)

func _finish_trial(hit: bool) -> void:
	var tracking := _is_tracking()
	var tot: float = 100.0 * tr.on / maxf(tr.t,.000001)
	var rt := NAN
	if tracking and not tr.lags.is_empty():
		rt = 1000.0 * _mean(tr.lags)
	elif not tracking and tr.onset >= 0.1:
		rt = 1000.0 * tr.onset
	var score := tot
	if not tracking:
		var fast := clampf(1.0 - (tr.t - 0.25) / DRILLS[block.drill].limit, 0.0, 1.0)
		score = 40.0 + 30.0 * int(tr.shots == 1) + 30.0 * fast if hit else 0.0
	if detection():
		rt=(tr.t-shown_at)*1000. if hit else NAN
		score=100.*clampf(1.-(rt-100.)/750.,0.,1.) if hit and block.drill=="peripheral" else 0.
	count += 1
	var warm: int = warm_count()
	if not conditions.is_empty():
		journal.append([conditions[0],conditions[1],conditions[2].x,conditions[2].y,stage,trial+1,count,int(count<=warm),("coverage_hidden" if not tr.available else block.drill),block.seed,current[0],cm_for(current[0]),current[1],native(current[1]),tr.dist,tr.r*2.,tr.onset*1000. if tr.onset>=0. else "",(rt if detection() else tr.t*1000.) if hit else "",tr.shots,tr.error if tr.error!=null else "",tr.on*1000.,frames/frame_time if frame_time>0. else "",tr.t*1000.,score,int(frames>=5 and max_dt>1.8*min_dt),int(changed)])
	if count > warm:
		var movement=tr.t-tr.onset
		var bits=log(1.+tr.dist/(2.*tr.r))/log(2.)/movement if hit and tr.onset>=0. and movement>.001 else 0.
		samples.append({"available":tr.available,"bits":bits,"shots":tr.shots, "hit":int(hit),
			"score": score, "over": NAN if tracking else 100.0 * tr.over,
			"under": NAN if tracking else 100.0 * tr.under, "tot": tot, "rt": rt,
			"jitter": sqrt(tr.jit / maxf(tr.t,.000001)), "time": tr.t * 1000.0})
	if count >= warm + (SEGMENTS[level] if tracking else FLICKS[level]):
		running = false
		target_changed.emit(goal, tr.r, false)
		_complete_block()
	else:
		_new_trial()

func _complete_block():
	journal.flush()
	block.samples=samples
	block.valid=engaged or block.drill=="coverage"
	if solo.is_valid():
		var complete=solo
		solo=Callable()
		complete.call(samples.duplicate(),engaged)
		return
	trial+=1
	if trial<redo.size():
		launch()
		return
	# Rebuild in original order, even after redoing a single pair.
	results={}
	missing=[]
	for i in jobs.size():
		var job=jobs[i]
		if not job.valid:
			if not i in missing:missing.append(i)
			if stage in [1,2,3]:
				for j in jobs.size():
					if jobs[j].seed==job.seed and jobs[j].drill==job.drill and not j in missing:missing.append(j)
		var group=results.get_or_add(job.tag,{})
		group.get_or_add(job.drill,[]).append_array(job.samples)
	no_data=not missing.is_empty()
	if no_data:
		missing.sort()
		heading("Thiếu dữ liệu","Hãy bắn hoặc giữ laser trong phần tính điểm. Các phát trượt vẫn được tính.")
		g.label("Còn %d lượt cần đo lại. Các lượt khác vẫn được giữ."%missing.size(),53,264,20,g.accent)
		g.btn("Đo lại cặp thiếu" if stage==3 else "Đo lại lượt còn thiếu",53,388,250,retry_missing,true)
		g.btn("Thử lại bước này",321,388,238,plan)
		return
	if stage==1:_step_sens()
	elif stage==2:_pick_fov()
	else:_decide()

func _mean(a: Array) -> float:
	var s := 0.0
	var n := 0
	for v in a:
		if not is_nan(v):
			s += v
			n += 1
	return s / n if n > 0 else NAN

func stats(trials: Array) -> Dictionary:
	var out := {}
	for key in ["score", "over", "under", "tot", "rt", "jitter", "time"]:
		out[key] = _mean(trials.map(func(t): return t[key]))
	# Confidence: heuristic theo nửa khoảng tin cậy 95% và cỡ mẫu (không phải xác suất đúng)
	var n := trials.size()
	out.confidence = 0.0
	if n >= 5:
		var ss := 0.0
		for t in trials:
			ss += pow(t.score - out.score, 2)
		var half := 1.96 * sqrt(ss / (n - 1) / n)
		out.confidence = 100.0 * clampf(1.0 - half / 25.0, 0.0, 1.0) * minf(1.0, n / 12.0)
	return out

# ---------- Ba giai đoạn ----------
func _step_sens() -> void:
	var wave={}
	for v in results:
		var cm=cm_for(v)
		var row={}
		var detail=details_by_cm.get_or_add(cm,[0.,0.,0.,0.,0.])
		for d in results[v]:
			row[d]=[]
			for t in results[v][d]:
				row[d].append(Region.utility(t,d))
				if d in ["smooth","reactive"]:
					detail[3]+=t.tot
					detail[4]+=1
				else:
					detail[0]+=t.time
					detail[1]+=int(t.hit and t.shots==1)
					detail[2]+=1
		wave[cm]=row
	waves.append(wave)
	region=Region.estimate(waves,WEIGHTS[mode],cm_for(baseline[0]),schedule.randi())
	iteration+=1
	progress.append(region.peak)
	if iteration<MAX_ROUNDS[level] and not region.flat:
		_queue_sens()
		return
	if unstable:
		region.proposal=cm_for(baseline[0])
		region.ok=false
		region.reason="FPS dao động, hãy đo lại"
		region.confidence="Thấp"
	if region.ok and not is_equal_approx(region.proposal,cm_for(baseline[0])):
		pair[0]=sens_at(region.proposal)
		if cm_for(pair[0])>hi:pair[0]=g.bounded(pair[0]+.001)
	else:pair[0]=baseline[0]
	show_region()

func show_region():
	var r=region
	var desc="Chưa đủ bằng chứng để đổi. Giữ mức gốc và đo thêm."
	if r.flat and not unstable:desc="Các mức cho điểm gần nhau. Giữ độ nhạy hiện tại."
	elif r.ok:desc="Vùng ước lượng %.1f – %.1f cm/360°    •    Cần đối chứng trước khi áp dụng."%[r.lower,r.upper]
	heading("Vùng độ nhạy    /    "+LEVELS[level],desc)
	g.label("Mức thử  %s    •    %.1f cm/360°"%[format_sen(pair[0]),cm_for(pair[0])],54,218,21,g.accent)
	g.label("Tin cậy  "+r.confidence+"    •    "+r.reason,564,221,16)
	g.label("cm/360°               Điểm tương đối    •    0 = trung bình",55,274,15,g.DIM)
	g.label("Thời gian vẩy         Trúng phát đầu        Bám trúng",733,274,15,g.DIM)
	var step=mini(44,260/r.levels.size())
	var scale=maxf(.01,maxf(absf(r.scores.min()),absf(r.scores.max())))
	for i in r.levels.size():
		var cm=r.levels[i]
		var a=details_by_cm[cm]
		var y=304+i*step
		var color=g.accent if absf(cm-r.peak)==r.levels.map(func(v):return absf(v-r.peak)).min() else g.INK
		g.label("%.2f"%cm,55,y,14,color)
		var w=196.*r.scores[i]/scale
		g.panel(365+minf(0.,w),y+5,maxf(1.,absf(w)),9,color)
		g.label("%+.2f"%r.scores[i],594,y,14,color)
		g.label("%.0f ms"%(a[0]/a[2]),735,y,14,color)
		g.label("%.1f %%"%(100.*a[1]/a[2]),913,y,14,color)
		g.label("%.1f %%"%(a[3]/a[4]),1100,y,14,color)
	g.btn("Đo lại",53,606,211,plan)
	g.btn("Tiếp tục     /     "+STEPS[3 if fov_locked else 2],878,602,350,advance,true,54)

func _pick_fov():
	fov_result=FovStudy.paired(results,str(native(baseline[1])),schedule.randi())
	picked=fov_result.chosen
	choose_view(picked)

func choose_view(tag):
	if discomfort.get(tag,false):return
	picked=tag
	pair[1]=Profiles.horizontal(g.opt("Game"),int(tag),aspect())
	review()

func toggle_comfort(tag):
	discomfort[tag]=not discomfort.get(tag,false)
	if discomfort[tag] and picked==tag:
		picked=""
		pair[1]=baseline[1]
	review()

func review():
	var r=fov_result
	var desc="Chưa đủ bằng chứng để đổi góc nhìn." if r.chosen==r.base else "Gợi ý thử %s° trong game."%r.chosen
	if picked!="" and picked!=r.chosen:desc="Bạn chọn %s° để thử, khác gợi ý %s°."%[picked,r.chosen]
	if discomfort.get(r.chosen,false):desc="Mức gợi ý gây khó chịu. Hãy chọn mức khác hoặc nghỉ."
	heading("Góc nhìn    /    %.1f cm/360°"%cm_for(pair[0]),desc+"   Chọn một mức dễ chịu để đối chứng.")
	var cols=[54,181,278,395,502,609,723,1002]
	var headers=["FOV GAME","CỠ BIA","BIA XA","PHÁT HIỆN","BÁM GẦN","RÌA MỞ","CHÊNH LỆCH  •  KHOẢNG 95%","CHÓNG MẶT / KHÓ CHỊU"]
	for j in cols.size():g.label(headers[j],cols[j],220,13,g.DIM)
	var tags=r.rows.keys()
	tags.sort_custom(func(a,b):return int(a)<int(b))
	for i in tags.size():
		var y=250+i*53
		var tag=tags[i]
		var a=r.rows[tag]
		var h=Profiles.horizontal(g.opt("Game"),int(tag),aspect())
		var ratio=tan(deg_to_rad(baseline[1]*.5))/tan(deg_to_rad(h*.5))
		var gap="Mức gốc" if tag==r.base else "%+.1f   [%+.1f, %+.1f]"%[a.gain,a.low,a.high]
		var times=[]
		for t in results[tag].peripheral:
			if t.hit:times.append(t.rt)
		var cells=["%.0f%%"%(100.*ratio),"%.1f"%a.micro_far,"%.0f ms"%_mean(times) if times.size() else "—","%.1f%%"%a.close_track,"%d/%d/%d"%[a.seen,a.available,a.probes],gap]
		g.panel(51,y,1178,48,g.PANEL)
		for j in cells.size():g.label(cells[j],cols[j+1],y+12,16)
		g.btn(tag+"°"+("  •" if tag==r.chosen and not discomfort.get(tag,false) else ""),54,y+3,111,choose_view.bind(tag),tag==picked,41).disabled=discomfort.get(tag,false)
		g.btn("Có  •  Loại" if discomfort.get(tag,false) else "Đánh dấu nếu có",1000,y+3,222,toggle_comfort.bind(tag),discomfort.get(tag,false),41)
	g.label("Cỡ bia so với gốc. Bia xa tính theo điểm. Phát hiện tính trên lần bấm đúng. Rìa mở = thấy / trong khung / tổng, không tính điểm.",54,525,14,g.DIM)
	g.label("• Mức gợi ý cần hơn gốc ít nhất 2 điểm, cả hai vòng đều tốt hơn và cận dưới trên 0. Nếu khó chịu, hãy dừng đo.",54,555,14,g.DIM)
	g.btn("Đo lại FOV",53,602,210,plan)
	g.btn("Dừng đo",288,602,191,intro)
	var next=g.btn("Tiếp tục    /    "+picked+"°",878,602,350,advance,true,54)
	if picked=="" or discomfort.get(r.base,false):
		next.disabled=true
		next.text="Gốc gây khó chịu • Dừng đo" if discomfort.get(r.base,false) else "Chọn mức dễ chịu"

func advance():
	if stage==2 and (picked=="" or discomfort.get(fov_result.base,false)):return
	if snapshot()!=conditions:
		intro()
		return
	stage=2 if stage==1 and not fov_locked else 3
	plan()

func _weights():
	var w=WEIGHTS[mode].duplicate()
	if results["new"].has("peripheral"):w.peripheral=.15
	return w

func _decide() -> void:
	var w=_weights()
	var diffs := {}
	var total := 0.0
	for d in w:
		total += w[d]
		diffs[d] = []
		for i in results["new"][d].size():
			diffs[d].append(results["new"][d][i].score - results["base"][d][i].score)
	var boot: Array = []
	for b in 2000:  # bootstrap theo cặp
		var s := 0.0
		for d in w:
			var a: Array = diffs[d]
			var m := 0.0
			for i in a.size():
				m += a[schedule.randi_range(0,a.size()-1)]
			s += w[d] * m / a.size()
		boot.append(s / total)
	boot.sort()
	var gain := 0.0
	for d in w:
		gain += w[d] * _mean(diffs[d]) / total
	var accept=false # Only the cross-day decision can unlock a permanent change.
	var best={"sens":pair[0],"fov":pair[1]}
	var base={"sens":baseline[0],"fov":baseline[1]}

	var reasons: Array[String] = []
	var table := {}
	var labels := {"over": ["vẩy thừa", 5.0, "%"], "under": ["vẩy thiếu", 5.0, "%"],
		"tot": ["thời gian bám", 3.0, "%"], "rt": ["phản ứng", 15.0, " ms"],
		"jitter": ["độ rung", 3.0, "°/s"], "time": ["thời gian lượt", 50.0, " ms"]}
	for d in w:
		var a := stats(results["base"][d])
		var b := stats(results["new"][d])
		table[d] = {"base": a, "new": b}
		for key in labels:
			if key == "time" and d in ["smooth", "reactive"]:
				continue
			var l: Array = labels[key]
			if absf(b[key] - a[key]) >= l[1]:  # NAN tự bị bỏ qua
				reasons.append("%s  •  %s %.0f → %.0f%s" % [LABELS[d], l[0], a[key], b[key], l[2]])
	finished.emit({
		"recommend_change": accept, "sens": best.sens if accept else base.sens,
		"fov": best.fov if accept else base.fov, "tested": best, "gain": gain,
		"ci95": [boot[50], boot[1949]], "drills": table, "reasons": reasons,
		"verdict": "Nên đổi" if accept else "Giữ cấu hình gốc vì chưa đủ bằng chứng cải thiện"})
func _aggregate(tag):
	var weights=_weights()
	var total=0.
	var points=0.
	var hits=0
	var shots=0
	var seconds_used=0.
	var follow=[]
	for d in weights:
		var data=results[tag][d]
		total+=weights[d]
		points+=weights[d]*stats(data).score
		for t in data:
			if d in ["smooth","reactive"]:follow.append(t.tot)
			else:
				shots+=t.shots
				hits+=t.hit
				seconds_used+=t.time*.001
	return [points/total,100.*hits/maxi(shots,1),_mean(follow),true,hits/maxf(.001,seconds_used)]

func _save_result(data):
	report_data=data
	confirmed=false
	pool=[baseline.duplicate(),pair.duplicate()]
	rounds=[_aggregate("base"),_aggregate("new")]
	matches=0
	usable=0
	for d in results["new"]:
		for i in results["new"][d].size():
			usable+=1
			if results["new"][d][i].score>results["base"][d][i].score:matches+=1
	add_record()
	g.cfg.set_value("calibration","last",(pair if confirmed else baseline)+context()+[message])
	g.save()
	report()

func average(i):
	return rounds[i]

func interval(data):
	return "Mức thử  %+.2f điểm    •    Khoảng 95%%   [%+.2f, %+.2f]    •    2.000 mẫu ghép cặp"%[data.gain,data.ci95[0],data.ci95[1]]

func summary_rows(best):
	var columns=[72,283,435,603,794,1005]
	for i in 6:
		g.label(["CẤU HÌNH","FOV GAME","TRÚNG / S","FLICK TRÚNG","BÁM LASER","ĐIỂM / 100"][i],columns[i],279,14,g.DIM)
	for i in pool.size():
		var a=average(i)
		var y=312+i*53
		var selected=i==best and not no_data
		g.panel(53,y,1175,46,g.PANEL)
		if selected:g.panel(53,y,4,46,g.accent)
		var prefix=("Gốc    " if i==0 else "Thử    ") if stage==3 else ""
		var row=[prefix+format_sen(pool[i][0]),"%d°"%native(pool[i][1]),"%.2f"%a[4],"%.1f %%"%a[1],"%.1f %%"%a[2],"%.2f"%a[0] if a[3] else "Thiếu dữ liệu"]
		for k in 6:g.label(row[k],columns[k],y+10,18,g.accent if selected else g.INK)
	g.hint_default="Điểm tổng hợp theo trọng số. Khoảng 95% ước lượng chênh lệch điểm giữa mức thử và mức gốc."
	g.hint_line.text=g.hint_default
func report():
	heading("Đối chứng    /    "+message,"Cần hai ngày đạt liên tiếp trong lịch sử cùng cặp. Mỗi ngày tăng ít nhất 2 điểm và cận dưới 95% trên 0.")
	g.label("Mức thử     %s     /     %.1f cm/360°     /     %d°     •     "%[format_sen(pair[0]),cm_for(pair[0]),native(pair[1])]+delta(pair),53,220,20,g.accent)
	summary_rows(1 if confirmed else 0)
	g.label(interval(report_data),54,433,17)
	g.label(warning() if warning()!="" else "%d ngày hợp lệ    •    Nhiều lần cùng ngày chỉ tính một ngày."%latest_record.daily.count,54,460,16,g.accent)
	g.btn("Theo bài tập",1026,424,200,details.bind(report_data,report))
	if practice_scores.size()==3:
		g.label("Tỷ lệ bám khi tăng tốc độ    /    Chậm  %.1f%%    •    Vừa  %.1f%%    •    Nhanh  %.1f%%"%practice_scores,54,490,17,g.accent)
	else:
		g.label("Thích nghi    /    3 lượt ở cấu hình thử. Tốc độ bia tăng dần, mỗi lượt gồm 10 s Flick và 10 s Tracking.",54,490,17,g.DIM)
	g.btn("Đo lại từ đầu",53,599,203,intro)
	g.btn("Đối chứng lại",272,599,205,plan)
	g.btn("Tập thích nghi",492,599,231,train.bind(pair,false))
	g.btn("Theo dõi",741,599,155,trial_menu)
	if confirmed:g.btn("Áp dụng sens & FOV",916,591,312,apply,true,59)
	elif current_trial():g.btn("Hoàn tác",916,591,312,restore.bind(g.cfg.get_value("calibration","previous",[])),true,59)
	else:g.btn("Giữ cấu hình gốc",916,591,312,g.home,true,59)
const LIMIT=80
var page=0
var same_only=true
func logbook():
	return g.cfg.get_value("calibration","sessions",[])
func add_record():
	var records=logbook()
	var entry={"when":Time.get_datetime_string_from_system(false,true),"ctx":context(),"old":baseline.duplicate(),"test":pair.duplicate(),"a":average(0),"b":average(1),"wins":matches,"valid":usable,"ok":confirmed,"short":no_data,"level":level,"v2":report_data.duplicate(true),"weight":mode,"locked":fov_locked}
	if not region.is_empty() and not waves.is_empty():
		entry.sens_region=region.duplicate(true)
		entry.sweep=[pad,reach,grip]
	if not fov_result.is_empty():
		entry.fov_study=fov_result.duplicate(true)
		entry.discomfort=discomfort.duplicate()
		entry.picked=picked
	entry.protocol=4
	entry.date=session_date
	entry.size_px=g.get_window().size
	entry.aspect=aspect()
	entry.session=journal.session
	entry.unstable=unstable or changed or conditions!=snapshot()
	records.push_front(entry)
	var due=adaptation().due if trial_matches(entry) else 0
	entry.daily=Days.evaluate(records,entry,due)
	confirmed=entry.daily.ok and (adaptation().is_empty() or (trial_matches(entry) and current_trial()))
	entry.ok=confirmed
	message=entry.daily.status
	if entry.daily.ok and not confirmed:message="Đang thử cặp khác"
	report_data.recommend_change=confirmed
	report_data.sens=pair[0] if confirmed else baseline[0]
	report_data.fov=pair[1] if confirmed else baseline[1]
	report_data.verdict=message
	entry.v2=report_data.duplicate(true)
	latest_record=entry
	records.resize(mini(LIMIT,records.size()))
	g.cfg.set_value("calibration","sessions",records)
func related(r):
	return context_ok(r.old+r.ctx) and is_equal_approx(r.get("aspect",aspect()),aspect()) and is_equal_approx(Profiles.snap_view(r.ctx[0],r.test[1],aspect()),float(r.test[1])) and is_equal_approx(Profiles.snap_view(r.ctx[0],r.old[1],aspect()),float(r.old[1]))
func same(a,b):
	return absf(a[0]-b[0])<.0005 and is_equal_approx(float(a[1]),float(b[1]))
func recommend():
	var active=read_current()
	for row in logbook():
		if not related(row) or row.short or not row.has("daily") or row.size_px!=g.get_window().size:continue
		if current_trial():
			if trial_matches(row):return row
			continue
		if same(active,row.old):return row
		if row.ok and same(active,row.test):return row
	return {}
func fmt(pair_value,game,ratio=0.):
	if not is_equal_approx(float(pair_value[1]),Profiles.snap_view(game,pair_value[1],ratio if ratio>0 else aspect())):return "%.3f / %.1f° ngang"%[pair_value[0],pair_value[1]]
	return ("%.3f"%pair_value[0])+("%" if int(game)==4 else "")+"   /   %d°"%Profiles.native_angle(game,pair_value[1],ratio if ratio>0 else aspect())
func delta(value):
	var old=read_current()
	return "%+.3f sens    •    %+d° FOV"%[value[0]-old[0],native(value[1])-native(old[1])]
func tip_text(r):
	if not adaptation().is_empty():
		return "Đang dùng thử    •    Đo lại từ "+Days.date_for(adaptation().due)+"    •    Mở Theo dõi để kiểm tra hoặc hoàn tác."
	if r.has("daily") and not r.ok:return r.daily.status+"    •    %d ngày hợp lệ    •    Mở Theo dõi để đo lại."%r.daily.count
	if r.is_empty():return "Chưa có đối chứng với mức hiện tại. Hãy đo mới hoặc thử lại một mức đã lưu."
	if not r.ok or same(r.test,read_current()):return "Giữ cấu hình hiện tại    /    "+fmt(read_current(),g.opt("Game"))
	return "Đề xuất    "+fmt(r.test,r.ctx[0],r.get("aspect",0.))+"      ("+delta(r.test)+")"
func set_logged(r):
	if not can_apply(r):return
	if current_trial():clear_trial()
	else:remember_original()
	apply_pair(r.test)
	intro()
func details(data,back):
	heading("Chi tiết từng bài",interval(data))
	var cols=[72,358,524,698,886,1045]
	for i in 6:g.label(["BÀI TẬP","ĐIỂM GỐC","ĐIỂM THỬ","CHÊNH LỆCH","BÁM THỬ","PHẢN ỨNG"][i],cols[i],224,14,g.DIM)
	var y=256
	for d in data.drills:
		var row=data.drills[d]
		var b=row.new
		var cells=[LABELS[d],"%.1f"%row.base.score,"%.1f"%b.score,"%+.1f"%(b.score-row.base.score),"%.1f %%"%b.tot,"—" if is_nan(b.rt) else "%.0f ms"%b.rt]
		g.panel(53,y,1175,43,g.PANEL)
		for i in 6:g.label(cells[i],cols[i],y+8,17,g.accent if i==3 else g.INK)
		y+=50
	for i in mini(2,data.reasons.size()):g.label(data.reasons[i],54,563+i*25,16,g.DIM)
	g.btn("←   Quay lại",53,624,228,back,true)

func compare(r):
	waves=[]
	if not related(r):return
	start_session()
	baseline=read_current()
	pair=(r.old if same(r.test,baseline) else r.test).duplicate()
	if same(pair,baseline):return
	if current_trial() and trial_matches(r):
		baseline=r.old.duplicate()
		pair=r.test.duplicate()
	level=r.get("level",1)
	mode=r.get("weight",Mode.TACTICAL)
	fov_locked=pair[1]==baseline[1]
	practice=false
	warmup=false
	stage=3
	plan()
func filter_sessions():
	same_only=not same_only
	history_view(0)
func history_view(p=0):
	var rows=[]
	for r in logbook():
		if not same_only or related(r):rows.append(r)
	var pages=maxi(1,ceili(rows.size()/5.))
	page=clampi(p,0,pages-1)
	var now=read_current()
	heading("Lịch sử sens & FOV","Hiện tại    %s    •    %d DPI    •    %s    •    %.1f cm/360°"%[g.GAMES[g.opt("Game")],g.opt("DPI"),fmt(now,g.opt("Game")),cm_for(now[0])])
	var rec=recommend()
	g.panel(52,212,1176,68,g.PANEL)
	g.panel(52,212,4,68,g.accent)
	g.label(tip_text(rec),71,231,15,g.accent)
	if can_apply(rec):
		g.btn("Áp dụng",1050,224,155,set_logged.bind(rec),true)
	else:g.btn("Đo mới",1050,224,155,intro,true)
	var columns=[66,278,488,685,847,1096]
	for j in 6:g.label(["THỜI ĐIỂM","GAME • DPI","GỐC","MỨC THỬ","KẾT QUẢ",""][j],columns[j],298,13,g.DIM)
	var start=page*5
	for i in range(start,mini(rows.size(),start+5)):
		var r=rows[i]
		var y=325+(i-start)*49
		g.panel(52,y,1176,44,g.PANEL)
		var result=r.daily.status if r.has("daily") else "Phiên cũ"
		var cells=[r.when.substr(0,16),g.GAMES[int(r.ctx[0])]+" • "+str(int(r.ctx[1])),fmt(r.old,r.ctx[0],r.get("aspect",0.)),fmt(r.test,r.ctx[0],r.get("aspect",0.)),result]
		for j in 5:g.label(cells[j],columns[j],y+10,15,g.accent if r.ok and j==4 else g.INK)
		g.btn("Chi tiết",1090,y+4,120,record_view.bind(r),false,36)
	if rows.is_empty():
		g.label("Chưa có phiên phù hợp. Hoàn tất đối chứng để lưu kết quả tại đây.",68,370,18,g.DIM)
		var old=g.cfg.get_value("calibration","last",[])
		if old.size()>=6 and logbook().is_empty() and context_ok(old):
			g.label("Kết quả v0.6 còn lưu    "+fmt(old,old[2])+"    •    "+old[5],68,410,17)
	g.btn("Về bài đo",52,604,159,intro)
	g.btn("Xem tất cả" if same_only else "Lọc game & DPI hiện tại",229,604,241,filter_sessions)
	if page>0:g.btn("←",911,604,61,history_view.bind(page-1))
	g.label("Trang  %d / %d"%[page+1,pages],1000,614,16)
	if page+1<pages:g.btn("→",1150,604,73,history_view.bind(page+1))
	g.hint_default="Tự lưu 80 lần đối chứng gần nhất trên máy. Đề xuất dùng lần hợp lệ gần nhất khớp game, DPI, sens và FOV hiện tại."
	g.hint_line.text=g.hint_default
func record_view(r):
	var game=int(r.ctx[0])
	heading("Chi tiết đối chứng",r.when+"    /    "+LEVELS[r.level]+"    /    "+g.GAMES[game]+"    /    %d DPI"%r.ctx[1])
	g.label("Hiện tại     "+fmt(read_current(),g.opt("Game"))+"    •    "+g.GAMES[g.opt("Game")]+"    •    %d DPI"%g.opt("DPI"),54,222,19,g.accent)
	var cols=[75,231,535,713,902,1081]
	for i in 6:g.label(["","SENS / FOV","TRÚNG / S","FLICK","TRACKING","ĐIỂM"][i],cols[i],288,14,g.DIM)
	for i in 2:
		var y=318+i*61
		g.panel(53,y,1175,54,g.PANEL)
		var a=r.a if not i else r.b
		var v=r.old if not i else r.test
		var cells=["Gốc" if not i else "Thử",fmt(v,game,r.get("aspect",0.)),"%.2f"%a[4],"%.1f %%"%a[1],"%.1f %%"%a[2],"%.2f"%a[0] if a[3] else "—"]
		for j in 6:g.label(cells[j],cols[j],y+13,18,g.accent if r.ok and i==1 else g.INK)
	var note="Thiếu dữ liệu" if r.short else ("Thắng %d/%d cặp   •   Điểm trung bình %+.1f%%"%[r.wins,r.valid,100.*(r.b[0]/maxf(.0001,r.a[0])-1.)])
	if r.has("v2"):
		note=interval(r.v2)
		g.btn("Theo bài tập",1030,455,196,details.bind(r.v2,record_view.bind(r)))
	g.label(note,54,467,18)
	g.label("Mức thử so với hiện tại    "+delta(r.test) if related(r) else "Điều kiện khác. Không áp dụng cấu hình này.",54,513,18,g.DIM)
	if r.has("daily"):
		g.label("%s    •    %d ngày hợp lệ tại thời điểm đo"%[r.daily.status,r.daily.count],54,550,16,g.accent)
	g.btn("←   Lịch sử",53,596,181,history_view.bind(page))
	if related(r):
		if not same(r.test,read_current()) or not same(r.old,read_current()):
			g.btn("So lại với hiện tại",678,596,255,compare.bind(r))
		if can_apply(r):
			g.btn("Áp dụng mức thử",955,596,269,set_logged.bind(r),true)
