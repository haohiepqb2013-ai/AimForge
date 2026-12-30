extends SceneTree
const P=preload("res://calibration_profiles.gd")
class Station extends "res://main.gd":
	func smoke():pass
var g
func _initialize():
	if not OS.is_debug_build() or not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	call_deferred("run")

func run():
	for id in P.NAMES.size():
		for v in [.01,1.,45.,100.]:
			assert(absf(P.inverse(id,P.rate(id,v,.011),.011)-v)<.00001)
		for ratio in [4./3.,16./9.,21./9.]:
			for v in range(P.MINIMUM[id],P.MAXIMUM[id]+1):
				assert(P.native_angle(id,P.horizontal(id,v,ratio),ratio)==v)
			for h in P.LEVELS[id]:
				assert(h>=P.MINIMUM[id] and h<=P.MAXIMUM[id])
	assert(absf(P.horizontal(4,90,16./9.)-121.2845)<.001)
	assert(absf(P.horizontal(1,90,16./9.)-106.2602)<.001)
	assert(P.fixed(0) and P.fixed(1) and not P.fixed(5))
	assert(is_equal_approx(P.rate(4,100.,.01),.15))
	print("PROFILE_MATH_OK")
	g=Station.new()
	root.add_child(g)
	g.set_process(false)
	g.put("Quality",1)
	g.put("Enemy quality",1)
	g.put("Volume",0.)
	var lab=g.lab
	var legacy=ConfigFile.new()
	assert(legacy.parse("[options]\nGame=1\nDPI=800\nSensitivity=1.25\nFOV=90\n[calibration]\nsessions=[]\n")==OK)
	g.cfg=legacy
	assert(lab.read_current()[0]==1.25 and lab.native(lab.read_current()[1])==90)
	g.put("Game",5)
	lab.intro()
	g.open_section(0)
	var box=g.ui.find_child("NativeLabFOV",true,false)
	assert(box and box.editable)
	box.value=94
	g.finish_settings(true)
	assert(lab.native(lab.read_current()[1])==94 and not lab.fov_locked)
	g.home()
	print("LEGACY_APEX_OK")
	g.put("Game",3)
	g.put("Custom yaw",.01)
	g.put("Sensitivity",1.)
	lab.intro()
	lab.begin(0)
	lab.journal.path="user://probe_lab_v1.csv"
	for fps in [60,144,240]:
		lab.block=lab._block("medium",[1.,90.],123,"s")
		lab.current=lab.block.config
		lab.begin_block()
		lab.count=lab.warm_count()
		lab.goal=Vector2(20.,0.)
		lab.tr.dist=20.
		lab.tr.dir=Vector2.RIGHT
		for i in fps/2:
			var x=20.*clampf(((i+1.)/fps-.1666666667)*6.,0.,1.)
			lab.add_mouse(Vector2((x-lab.aim.x)*100.,0.))
			lab._measure(1./fps)
		print("FLICK ",fps," ",[lab.tr.onset,lab.tr.error,lab.tr.on])
		assert(absf(lab.tr.onset-1./6.)<.0015 and lab.tr.landed and absf(lab.tr.error)<.001)
		lab.shoot()
		assert(lab.samples.size()==1 and lab.samples[0].hit==1)
		lab.block=lab._block("smooth",[1.,90.],123,"s")
		lab.begin_block()
		g.actions[9]=true
		for i in fps:
			lab.add_mouse(Vector2(lab.move_dir*3000./fps,0.))
			lab._measure(1./fps)
		print("TRACK ",fps," ",lab.tr.on)
		assert(absf(lab.tr.on-1.)<.001)
		g.actions.clear()
	# A non-frame-aligned motion, then a direction reversal at 0.45 s.
	for fps in [60,144,240]:
		lab.block=lab._block("reactive",[1.,90.],42,"s")
		lab.begin_block()
		var direction=lab.move_dir
		lab.next_flip=.45
		g.actions[9]=true
		for i in int(fps*.75):
			var t=(i+1.)/fps
			var x=direction*30.*(minf(t,.583)-maxf(0.,t-.583))
			lab.add_mouse(Vector2((x-lab.aim.x)*100.,0.))
			lab._measure(1./fps)
		print("REVERSAL ",fps," ",lab.tr.lags," ",lab.tr.on)
		assert(lab.tr.lags.size()==1 and absf(lab.tr.lags[0]-.133)<1./fps+.0015)
		assert(absf(lab.tr.on-.483333)<.003)
		g.actions.clear()
	assert(lab.journal.flush())
	var path=lab.journal.export_csv()
	assert(not path.is_empty())
	var f=FileAccess.open(path,FileAccess.READ)
	var cols=f.get_csv_line().size()
	var rows=0
	while f.get_position()<f.get_length():
		var row=f.get_csv_line()
		assert(row.size()==cols)
		if row[1]==lab.journal.session:
			assert(absf(float(row[24])-[60.,144.,240.][rows])<.01)
			rows+=1
	assert(rows==3)
	print("CSV_OK ",cols)
	lab._measure(.08)
	assert(lab.unstable)
	g.put("DPI",1600)
	lab._measure(.01)
	assert(lab.changed and not lab.running)
	for reason in ["FOV","window","camera"]:
		lab.intro()
		lab.begin(0)
		lab._measure(.016)
		assert(lab.running)
		if reason=="FOV":g.put("FOV",95)
		elif reason=="window":g.get_window().size+=Vector2i(80,45)
		else:g.cam.fov+=2.
		lab._measure(.016)
		assert(lab.changed and not lab.running)
	print("CALIBRATION_GUARDS_OK")
	var logbook=preload("res://calibration_log.gd").new()
	logbook.path="user://lab_limit_test.csv"
	logbook.begin()
	for i in 3:
		var filler=FileAccess.open(logbook.path,FileAccess.WRITE)
		filler.store_line(logbook.HEADER)
		filler.store_string("x".repeat(logbook.LIMIT-logbook.HEADER.length()-1))
		filler.close()
		logbook.append(["test"])
		assert(logbook.flush())
		assert(FileAccess.open(logbook.path+".prev",FileAccess.READ).get_length()==logbook.LIMIT)
		assert(FileAccess.open(logbook.path,FileAccess.READ).get_length()<512)
	print("ROTATION_2MIB_OK")
	lab.intro()
	lab.reach=18.
	lab.pad=20.
	lab.begin(1)
	assert(lab.hi==36. and lab.jobs.size()==50)
	for job in lab.jobs:
		assert(lab.cm_for(job.config[0])<=36.000001)
	# Deterministic graded scores to exercise the second wave without waiting on input.
	for wave_index in 2:
		lab.results={}
		for job in lab.jobs:
			var cm=lab.cm_for(job.config[0])
			var err=absf(log(cm/28.))
			var t={"hit":1,"shots":1,"bits":8.,"time":350.+800.*err,"over":0.,"under":0.,"tot":90.-50.*err,"rt":180.}
			var row=lab.results.get_or_add(job.tag,{})
			for j in 4:row.get_or_add(job.drill,[]).append(t)
		lab._step_sens()
		assert(lab.iteration==wave_index+1)
	assert(lab.waves.size()==2 and lab.region.ok and absf(lab.region.peak-28.)<3.)
	print("ADAPTIVE_2_WAVES_OK ",lab.region.peak)
	g.home()
	await g.close_cleanly()
