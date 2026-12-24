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
const LABELS={"micro":"Vẩy gần","micro_far":"Vẩy gần • bia nhỏ","medium":"Vẩy vừa","wide":"Xoay rộng","peripheral":"Ngoại vi","smooth":"Bám mượt","reactive":"Bám đổi hướng"}
const FOV_LEVELS=[90,100,110,120]
const FLICKS=[4,8,12]
const SEGMENTS=[3,6,10]
const WARMUP=[1,2,3]
const MAX_ROUNDS=[3,5,6]
const TARGET_BIAS=-.2
const WEIGHTS := {
	Mode.TACTICAL: {"micro": .35, "medium": .30, "wide": .10, "smooth": .10, "reactive": .15},
	Mode.TRACKING: {"micro": .10, "medium": .15, "wide": .15, "smooth": .30, "reactive": .30},
}
const DRILLS := {  # dist: góc xuất hiện; r: bán kính bia; limit: giây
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
	return [float(g.opt("Sensitivity")),int(g.opt("FOV"))]
func is_tracking():
	return part==2
func cm_for(v):
	return 914.4/(g.opt("DPI")*g.rate(g.opt("Game"),v))
func format_sen(s):
	return ("%.3f"%s)+("%" if g.opt("Game")==4 else "")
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
func intro():
	solo=Callable()
	measured=false
	running=false
	var game=int(g.opt("Game"))
	fov_locked=g.cfg.get_value("calibration","lock_"+str(game),game in [0,1])
	mode=clampi(int(g.cfg.get_value("calibration","weight_"+str(game),Mode.TACTICAL)),0,1)
	heading("Tìm độ nhạy & góc nhìn","Giữ nguyên DPI và tư thế. Vẩy gần, vẩy vừa, xoay rộng, ngoại vi, bám mượt và bám đổi hướng.")
	var now=read_current()
	g.panel(52,215,1176,87,g.PANEL)
	g.label(g.GAMES[g.opt("Game")]+"    /    %d DPI"%g.opt("DPI"),76,228,15,g.DIM)
	g.label("Sens  %s       •       %.1f cm/360°       •       FOV ngang  %d°"%[format_sen(now[0]),cm_for(now[0]),now[1]],76,251,22,g.accent)
	g.tip(g.btn("Chỉnh chuột",1034,236,168,g.tab.bind(0)),"Kiểm tra loại game, DPI và độ nhạy trước khi đo.")
	for i in 3:
		var x=53+i*395
		g.label("0%d    %s"%[i+1,STEPS[i+1]],x,326,19)
		g.label(["Tìm sens từ độ vẩy thừa và thiếu","Giữ FOV hiện tại, bỏ qua bước này" if fov_locked else "So bia nhỏ và tầm nhìn ngoại vi","So mù theo cặp với cấu hình gốc"][i],x,355,15,g.DIM)
		var info="Mỗi lượt bỏ %d bia làm quen hoặc 1 đoạn bám. Mỗi đoạn 2 giây. Đối chứng 2 vòng đảo thứ tự."%WARMUP[i]
		g.tip(g.btn(LEVELS[i],x,407,381,begin.bind(i),i==1,56),info)
		g.label("%d bia    /    %d đoạn bám    /    ≤ %d vòng sens"%[FLICKS[i],SEGMENTS[i],MAX_ROUNDS[i]],x+3,473,15,g.DIM)
	g.tip(g.btn("Ưu tiên   •   "+("Chiến thuật" if mode==Mode.TACTICAL else "Tracking"),53,522,271,toggle_mode),"Chiến thuật ưu tiên các cú vẩy gần và vừa. Tracking ưu tiên cả hai bài bám.")
	g.tip(g.btn("FOV   •   "+("Đã khóa" if fov_locked else "Được thử"),341,522,208,toggle_lock,fov_locked),"Khóa để giữ FOV ngang hiện tại. Với Apex có thể mở khóa trong hồ sơ CS2 / Apex.")
	g.label("Ẩn cấu hình khi đo. Tắt di chuyển, ngắm và độ giật.",580,533,16,g.DIM)
	g.tip(g.btn("Làm nóng   •   30 s",53,596,223,train.bind(now,true)),"Thử Flick rồi Tracking trước khi đo. Không ghi điểm vào lịch sử.")
	var r=g.cfg.get_value("calibration","previous",[])
	if r.size()>=5 and context_ok(r):
		g.tip(g.btn("Hoàn tác lần áp dụng",294,596,255,restore.bind(r)),"Trở lại sens và FOV đã dùng trước khi áp dụng bài đo.")
	g.tip(g.btn("Lịch sử & đề xuất",962,596,266,history_view),"Xem các cấu hình đã đo và so lại với mức hiện tại.")
	g.label(tip_text(recommend()),54,653,15,g.accent)
func context_ok(r):
	return r.size()>=5 and r[2]==g.opt("Game") and r[3]==g.opt("DPI") and (g.opt("Game")!=3 or is_equal_approx(r[4],g.opt("Custom yaw")))
func context():
	return [g.opt("Game"),g.opt("DPI"),g.opt("Custom yaw")]
func apply_pair(v):
	g.cfg.set_value("options","Sensitivity",v[0])
	g.cfg.set_value("options","FOV",v[1])
	g.save()
func restore(r):
	g.cfg.erase_section_key("calibration","previous")
	apply_pair(r.slice(0,2))
	intro()
func apply():
	if not confirmed or not context_ok(g.cfg.get_value("calibration","last",[])):return
	g.cfg.set_value("calibration","previous",read_current()+context())
	apply_pair(pair)
	intro()

func toggle_mode():
	g.cfg.set_value("calibration","weight_"+str(g.opt("Game")),1-mode)
	g.save()
	intro()

func toggle_lock():
	g.cfg.set_value("calibration","lock_"+str(g.opt("Game")),not fov_locked)
	g.save()
	intro()

func run_drill(drill,l,done:Callable):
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
		progress=[]
		iteration=0
		# Search in degrees per count. Minecraft's slider is non-linear and permits zero.
		var game=g.opt("Game")
		var k=g.rate(game,baseline[0])
		lo=maxf(k*.6,g.rate(game,g.bounded(0.)))
		hi=minf(k*1.6,g.rate(game,g.bounded(200.)))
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

func _queue_sens():
	jobs=[]
	var drills=["micro","medium","wide"]
	_shuffle(drills)
	var test=[_at_rate(sqrt(lo*hi)),baseline[1]]
	for d in drills:jobs.append(_block(d,test,schedule.randi(),"s"))
	_run_jobs()

func _queue_fov():
	jobs=[]
	var levels=FOV_LEVELS.duplicate()
	if not levels.has(baseline[1]):levels.append(baseline[1])
	_shuffle(levels)
	for repeat in 2:
		var seeds=[schedule.randi(),schedule.randi()]
		for f in levels:
			jobs.append(_block("peripheral",[pair[0],f],seeds[0],str(f)))
			jobs.append(_block("micro_far",[pair[0],f],seeds[1],str(f)))
		levels.reverse()
	_run_jobs()

func _queue_validation():
	jobs=[]
	var drills=WEIGHTS[mode].keys()
	if pair[1]!=baseline[1]:drills.append("peripheral")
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
	if solo.is_valid() and g.training:g.training.mark()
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
	# Keep the existing 3D ball. Render its angular radius at a constant distance.
	var ray=-Basis.from_euler(Vector3(deg_to_rad(pos.y),-deg_to_rad(wrapf(pos.x,-180.,180.)),0.)).z
	g.bot.position=g.cam.position+ray*4.
	g.bot.scale=Vector3.ONE*(4.*sin(deg_to_rad(radius))/.24)
	g.bot.visible=shown

func block_count():
	return (1 if warmup else 3) if practice else redo.size()

func instruction():
	if practice:return "Flick    /    Bắn từng bia, sau đó giữ laser để bám"
	if _is_tracking():return LABELS[block.drill]+"    /    Giữ nút bắn và bám bia"
	if block.drill=="peripheral":return "Ngoại vi    /    Bia xa chỉ hiện trong 0,35 giây"
	return LABELS[block.drill]+"    /    Bắn từng bia theo hướng chỉ dẫn"

func pause():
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
	if solo.is_valid():step_text.text="Huấn luyện   •   "+LABELS[block.drill]
	if practice:step_text.text+="      •      %s   /   %d°"%[format_sen(current[0]),current[1]]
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
	g.gear.refresh()
	if g.bot.visible and not g.cam.is_position_in_frustum(g.bot.position):
		var dir=g.cam.to_local(g.bot.position)
		g.bearing.text="←   Trái" if dir.x<0 else "Phải   →"
		g.bearing.position=Vector2(573,139)
	else:g.bearing.text=""
	screen_progress.size.x=640.*clampf(1.-g.clock/(1. if part==1 else seconds),0.,1.)
	g.hud.text=("Flick      %02d s      %d trúng    /    %d phát"%[ceil(g.clock),g.hits,g.shots] if part==0 else ("Giữ nút bắn để bám bia bằng laser" if part==1 else "Tracking      %02d s      %.1f s bám      %s"%[ceil(g.clock),g.tracked,"LOCK" if g.gear.lock else ""]))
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
	return block.drill in ["smooth", "reactive"]

func _new_trial() -> void:
	var d: Dictionary = DRILLS[block.drill]
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var flash := false
	if _is_tracking():
		if count == 0:
			goal = aim
			move_dir = side
			next_flip = _flip_delay()
	else:
		var dist := rng.randf_range(d.dist.x, d.dist.y)
		var pitch := rng.randf_range(-4.0, 4.0)
		if block.drill == "peripheral":
			flash = rng.randf() < 0.5
			if not flash:
				dist = rng.randf_range(6.0, 14.0)
		goal = Vector2(aim.x + side * dist, pitch)
	var r: float = d.r
	if block.drill == "peripheral" and not flash:
		r = 0.4
	var off := _offset()
	tr = {"t": 0.0, "start": aim, "dist": off.length(), "dir": off.normalized(), "r": r,
		"flash": flash, "onset": -1.0, "peak": 0.0, "landed": false, "over": 0, "under": 0,
		"on": 0.0, "jit": 0.0, "shots": 0, "lags": []}
	target_changed.emit(goal, r, true)

func _offset() -> Vector2:
	return Vector2(wrapf(goal.x - aim.x, -180.0, 180.0), goal.y - aim.y)

func _flip_delay() -> float:
	return rng.randf_range(0.4, 1.2) if block.drill == "reactive" else 1.6

func add_mouse(relative: Vector2) -> void:
	if not running:
		return
	var k: float = g.rate(g.opt("Game"),current[0])
	aim.x += relative.x * k
	aim.y = clampf(aim.y - relative.y * k * (-1. if g.opt("Invert Y") else 1.), -89.0, 89.0)
	aim_changed.emit(aim)

func is_on_target():
	return running and _offset().length()<=tr.r

func _measure(dt):
	if not running:begin_block()
	g.cooldown-=dt
	var tracking=_is_tracking()
	var duration=2. if tracking else DRILLS[block.drill].limit
	var use=minf(dt,maxf(0.,duration-tr.t))
	g.clock=duration-tr.t
	g.pose_weapon(dt)
	var warm=1 if tracking else WARMUP[level]
	var n=SEGMENTS[level] if tracking else FLICKS[level]
	var index=count-warm+1
	var caption="Làm quen  %d / %d"%[count+1,warm] if index<=0 else "Tính điểm  %d / %d"%[index,n]
	g.hud.text="%s     •     %s     •     %.1f s"%[LABELS[block.drill],caption,g.clock]
	g.bearing.text=""
	if visible_target and not g.cam.is_position_in_frustum(g.bot.position):
		g.bearing.text="←   Trái" if _offset().x<0 else "Phải   →"
		g.bearing.position=Vector2(573,139)
	screen_progress.size.x=640.*(count+tr.t/duration)/(warm+n)
	g.gear.refresh()
	_tick_trial(use)

func _tick_trial(delta: float) -> void:
	if not running or delta <= 0.0:
		return
	var vel: Vector2 = (aim - last_aim) / delta
	last_aim = aim
	tr.t += delta
	if _is_tracking():
		_move_target(delta, vel)
		g.gear.trace(delta)
		if g.held(9) and count>=1:engaged=true
	if is_on_target() and (not _is_tracking() or g.held(9)):
		tr.on += delta
	# Jitter: phần vận tốc lệch khỏi trung bình trượt 100 ms
	vel_hist.append([vel, delta])
	var span := 0.0
	var sum := Vector2.ZERO
	for h in vel_hist:
		span += h[1]
		sum += h[0] * h[1]
	tr.jit += (vel - sum / span).length_squared() * delta
	while span > 0.1 and vel_hist.size() > 1:
		span -= vel_hist.pop_front()[1]

	if _is_tracking():
		if tr.t >= 2.0:
			_finish_trial(false)
		return
	var speed: float = vel.length()
	if tr.onset < 0.0 and speed > 30.0:
		tr.onset = tr.t
	tr.peak = maxf(tr.peak, speed)
	if tr.peak > 60.0 and speed < tr.peak * 0.2:
		_land()
	if tr.flash and tr.t >= 0.35 and visible_target:
		target_changed.emit(goal, tr.r, false)
	if tr.t >= DRILLS[block.drill].limit:
		_finish_trial(false)

func _move_target(delta: float, vel: Vector2) -> void:
	tracking_time+=delta
	var left=delta
	# Split at each reversal so sequences stay paired even at different FPS.
	while left>0.:
		var span=minf(left,next_flip)
		goal.x+=move_dir*30.*span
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
	target_changed.emit(goal, tr.r, true)

func _land() -> void:
	# Điểm kết thúc cú vẩy đầu tiên so với tâm bia, theo trục hướng tới bia
	if tr.landed or (tr.onset < 0.0 and aim.is_equal_approx(tr.start)):
		return
	tr.landed = true
	var err: float = (aim - tr.start).dot(tr.dir) - tr.dist
	tr.over = int(err > tr.r)
	tr.under = int(err < -tr.r)

func shoot() -> void:
	if not running or _is_tracking():
		return
	_land()
	tr.shots += 1
	if count>=WARMUP[level]:engaged=true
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
	count += 1
	var warm: int = 1 if tracking else WARMUP[level]
	if count > warm:
		samples.append({"shots":tr.shots, "hit":int(hit),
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
	block.samples=samples
	block.valid=engaged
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
			if stage==3:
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
	var over := 0.0
	var under := 0.0
	for d in results.s:
		var w: float = WEIGHTS[mode][d]
		for t in results.s[d]:
			over += w * t.over / 100.0
			under += w * t.under / 100.0
	var mid := sqrt(lo * hi)
	var bias := (over - under) / maxf(over + under, 0.001)
	# Thu hẹp mềm: một vòng đo nhiễu không được cắt hẳn nửa khoảng
	if bias > TARGET_BIAS + 0.2:
		hi = lerpf(hi, mid, 0.7)
	elif bias < TARGET_BIAS - 0.2:
		lo = lerpf(lo, mid, 0.7)
	else:
		lo = lerpf(lo, mid, 0.35)
		hi = lerpf(hi, mid, 0.35)
	progress.append([jobs[0].config[0],over,under,bias])
	iteration += 1
	if iteration < MAX_ROUNDS[level] and hi / lo > 1.1:
		_queue_sens()
		return
	pair[0]=_at_rate(sqrt(lo*hi))
	if over+under==0. and not progress.any(func(r):return r[1]+r[2]>0.):pair[0]=baseline[0]
	review()

func _pick_fov():
	var scores={}
	for tag in results:
		var r=results[tag]
		scores[tag]=.5*stats(r.peripheral).score+.5*stats(r.micro_far).score
	var best=str(baseline[1])
	for tag in scores:
		if scores[tag]>scores[best]:best=tag
	pair[1]=int(best) if scores[best]>scores[str(baseline[1])]+2. else baseline[1]
	review()

func review():
	var sens_stage=stage==1
	var desc="Khoảng tìm được thu hẹp theo hướng vẩy thừa hoặc thiếu." if sens_stage else "Hai lượt đảo thứ tự. FOV mới cần hơn mức gốc trên 2 điểm."
	heading("0%d    /    %s"%[stage,STEPS[stage]],desc)
	g.label("Chọn thử     %s    /    %.1f cm/360°    /    %d°"%[format_sen(pair[0]),cm_for(pair[0]),pair[1]],54,221,21,g.accent)
	var x=[73,344,620,920]
	var headers=["VÒNG","SENS","THỪA / THIẾU¹","THIÊN LỆCH"] if sens_stage else ["FOV NGANG","NGOẠI VI","BIA NHỎ","ĐIỂM / 100"]
	for i in 4:g.label(headers[i],x[i],270,14,g.DIM)
	for i in (progress.size() if sens_stage else results.size()):
		var y=301+i*45
		var row=[]
		if sens_stage:
			var p=progress[i]
			row=[str(i+1),format_sen(p[0]),"%.2f  /  %.2f"%[p[1],p[2]],"%+.2f"%p[3]]
		else:
			var tag=results.keys()[i]
			var a=stats(results[tag].peripheral).score
			var b=stats(results[tag].micro_far).score
			row=[tag+"°","%.1f"%a,"%.1f"%b,"%.1f"%((a+b)*.5)]
		g.panel(53,y,1175,40,g.PANEL)
		for j in 4:g.label(row[j],x[j],y+7,17)
	if sens_stage:g.label("¹ Số lần vẩy lệch có tính trọng số. Âm là thiếu, dương là thừa.",55,573,15,g.DIM)
	g.btn("Thử lại bước này",53,608,226,plan)
	g.btn("Tiếp tục     /     "+STEPS[2 if sens_stage and not fov_locked else 3],878,602,350,advance,true,54)

func advance():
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
	var accept: bool = not same(pair,baseline) and gain >= 2.0 and boot[50] > 0.0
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
	confirmed=data.recommend_change
	message="Đề xuất đổi" if confirmed else "Nên giữ mức cũ"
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
		g.label(["CẤU HÌNH","FOV NGANG","TRÚNG / S","FLICK TRÚNG","BÁM LASER","ĐIỂM / 100"][i],columns[i],279,14,g.DIM)
	for i in pool.size():
		var a=average(i)
		var y=312+i*53
		var selected=i==best and not no_data
		g.panel(53,y,1175,46,g.PANEL)
		if selected:g.panel(53,y,4,46,g.accent)
		var prefix=("Gốc    " if i==0 else "Thử    ") if stage==3 else ""
		var row=[prefix+format_sen(pool[i][0]),"%d°"%pool[i][1],"%.2f"%a[4],"%.1f %%"%a[1],"%.1f %%"%a[2],"%.2f"%a[0] if a[3] else "Thiếu dữ liệu"]
		for k in 6:g.label(row[k],columns[k],y+10,18,g.accent if selected else g.INK)
	g.hint_default="Điểm tổng hợp theo trọng số. Khoảng 95% ước lượng chênh lệch điểm giữa mức thử và mức gốc."
	g.hint_line.text=g.hint_default
func report():
	heading("Đối chứng    /    "+message,"So mù hai vòng đảo thứ tự. Chỉ đề xuất khi tăng ít nhất 2 điểm và cận dưới khoảng 95% lớn hơn 0.")
	g.label("Mức thử     %s     /     %.1f cm/360°     /     %d°     •     "%[format_sen(pair[0]),cm_for(pair[0]),pair[1]]+delta(pair),53,220,20,g.accent)
	summary_rows(1 if confirmed else 0)
	g.label(interval(report_data),54,433,17)
	g.btn("Theo bài tập",1026,424,200,details.bind(report_data,report))
	if practice_scores.size()==3:
		g.label("Tỷ lệ bám khi tăng tốc độ    /    Chậm  %.1f%%    •    Vừa  %.1f%%    •    Nhanh  %.1f%%"%practice_scores,54,490,17,g.accent)
	else:
		g.label("Thích nghi    /    3 lượt ở cấu hình thử. Tốc độ bia tăng dần, mỗi lượt gồm 10 s Flick và 10 s Tracking.",54,490,17,g.DIM)
	g.btn("Đo lại từ đầu",53,599,203,intro)
	g.btn("Đối chứng lại",272,599,205,plan)
	g.btn("Tập thích nghi",492,599,231,train.bind(pair,false))
	g.btn("Áp dụng sens & FOV" if confirmed else "Giữ cấu hình gốc",916,591,312,apply if confirmed else g.home,true,59)
const LIMIT=80
var page=0
var same_only=true
func logbook():
	return g.cfg.get_value("calibration","sessions",[])
func add_record():
	var records=logbook()
	var entry={"when":Time.get_datetime_string_from_system(false,true),"ctx":context(),"old":baseline.duplicate(),"test":pair.duplicate(),"a":average(0),"b":average(1),"wins":matches,"valid":usable,"ok":confirmed,"short":no_data,"level":level,"v2":report_data.duplicate(true),"weight":mode,"locked":fov_locked}
	records.push_front(entry)
	records.resize(mini(LIMIT,records.size()))
	g.cfg.set_value("calibration","sessions",records)
func related(r):
	return context_ok(r.old+r.ctx)
func same(a,b):
	return absf(a[0]-b[0])<.0005 and int(a[1])==int(b[1])
func recommend():
	var active=read_current()
	for row in logbook():
		if not related(row) or row.short:continue
		if same(active,row.old):return row
		if row.ok and same(active,row.test):return row
	return {}
func fmt(pair_value,game):
	return ("%.3f"%pair_value[0])+("%" if int(game)==4 else "")+"   /   %d°"%pair_value[1]
func delta(value):
	var old=read_current()
	return "%+.3f sens    •    %+d° FOV"%[value[0]-old[0],int(value[1]-old[1])]
func tip_text(r):
	if r.is_empty():return "Chưa có đối chứng với mức hiện tại. Hãy đo mới hoặc thử lại một mức đã lưu."
	if not r.ok or same(r.test,read_current()):return "Giữ cấu hình hiện tại    /    "+fmt(read_current(),g.opt("Game"))
	return "Đề xuất    "+fmt(r.test,r.ctx[0])+"      ("+delta(r.test)+")"
func set_logged(r):
	if not related(r) or not r.ok or not same(read_current(),r.old):return
	g.cfg.set_value("calibration","previous",read_current()+context())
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
	if not related(r):return
	baseline=read_current()
	pair=(r.old if same(r.test,baseline) else r.test).duplicate()
	if same(pair,baseline):return
	level=1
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
	g.label(tip_text(rec),71,231,17,g.accent)
	if not rec.is_empty() and rec.ok and same(now,rec.old):
		g.btn("Áp dụng",1050,224,155,set_logged.bind(rec),true)
	else:g.btn("Đo mới",1050,224,155,intro,true)
	var columns=[66,278,488,685,847,1096]
	for j in 6:g.label(["THỜI ĐIỂM","GAME • DPI","GỐC","MỨC THỬ","KẾT QUẢ",""][j],columns[j],298,13,g.DIM)
	var start=page*5
	for i in range(start,mini(rows.size(),start+5)):
		var r=rows[i]
		var y=325+(i-start)*49
		g.panel(52,y,1176,44,g.PANEL)
		var result="Thiếu dữ liệu" if r.short else ("Đề xuất đổi" if r.ok else "Giữ mức gốc")
		var cells=[r.when.substr(0,16),g.GAMES[int(r.ctx[0])]+" • "+str(int(r.ctx[1])),fmt(r.old,r.ctx[0]),fmt(r.test,r.ctx[0]),result]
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
		var cells=["Gốc" if not i else "Thử",fmt(v,game),"%.2f"%a[4],"%.1f %%"%a[1],"%.1f %%"%a[2],"%.2f"%a[0] if a[3] else "—"]
		for j in 6:g.label(cells[j],cols[j],y+13,18,g.accent if r.ok and i==1 else g.INK)
	var note="Thiếu dữ liệu" if r.short else ("Thắng %d/%d cặp   •   Điểm trung bình %+.1f%%"%[r.wins,r.valid,100.*(r.b[0]/maxf(.0001,r.a[0])-1.)])
	if r.has("v2"):
		note=interval(r.v2)
		g.btn("Theo bài tập",1030,455,196,details.bind(r.v2,record_view.bind(r)))
	g.label(note,54,467,18)
	g.label("Mức thử so với hiện tại    "+delta(r.test) if related(r) else "Khác game, DPI hoặc yaw. Không áp dụng cấu hình này.",54,513,18,g.DIM)
	g.btn("←   Lịch sử",53,596,181,history_view.bind(page))
	if related(r):
		if not same(r.test,read_current()) or not same(r.old,read_current()):
			g.btn("So lại với hiện tại",678,596,255,compare.bind(r))
		if r.ok and same(read_current(),r.old) and r==recommend():
			g.btn("Áp dụng mức thử",955,596,269,set_logged.bind(r),true)
