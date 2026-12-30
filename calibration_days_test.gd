extends SceneTree
const Days=preload("res://calibration_days.gd")
class Station extends "res://main.gd":
	func smoke():pass

func row(date,session,gain=4.):
	return {"protocol":4,"date":date,"session":session,"short":false,"unstable":false,
		"ctx":[3,800,.01],"old":[1.,90.],"test":[1.2,100.],"aspect":1.,"size_px":Vector2i(64,64),
		"level":0,"weight":0,"v2":{"gain":gain,"ci95":[.5,6.]}}
func _initialize():
	if not OS.get_cmdline_user_args().has("--test") or not OS.is_debug_build():
		quit(2)
		return
	call_deferred("run")

func run():
	var a=row("2028-02-28","a")
	var b=row("2028-02-29","b")
	var c=row("2028-02-29","c",1.)
	assert(Days.date_for(Days.day(a.date)+2)=="2028-03-01")
	assert(not Days.evaluate([c,b],c).ok)
	assert(not Days.evaluate([b,c,a],b).ok)
	assert(Days.evaluate([b,a],b).ok)
	assert(not Days.evaluate([a,b],a).ok)
	assert(not Days.evaluate([b,a],b,Days.day("2028-03-01")).ok)
	for k in ["ctx","size_px","aspect","old","test","weight","level","session","unstable","short","protocol"]:
		var f=a.duplicate(true)
		f[k]={"ctx":[3,850,.01],"size_px":Vector2i(128,128),"aspect":1.5,"old":[1.,91.],"test":[1.5,100.],"weight":1,"level":1,"session":"b","unstable":true,"short":true,"protocol":3}[k]
		assert(not Days.evaluate([b,f],b).ok)
	a.v2.ci95[0]=-.2
	assert(not Days.evaluate([b,a],b).ok)
	print("DAYS_CALENDAR_GUARDS_OK")
	var g=Station.new()
	root.add_child(g)
	g.set_process(false)
	for key in ["Quality","Enemy quality"]:g.put(key,1)
	g.put("Volume",0.)
	g.put("Game",3)
	g.put("Sensitivity",1.)
	g.put("FOV",90)
	g.put("DPI",800)
	var l=g.lab
	l.test_date="2027-12-30"
	l.intro()
	var rec=row(l.today(),"initial")
	rec.ctx=l.context()
	rec.aspect=l.aspect()
	rec.size_px=g.get_window().size
	l.compare(rec)
	g.verify_blocks()
	assert(not l.confirmed and l.message=="Tạm thời")
	g.press_lab("Theo dõi")
	g.press_lab("3 ngày")
	assert(l.current_trial() and l.same(l.read_current(),rec.test))
	assert(Days.date_for(l.adaptation().due)=="2028-01-02")
	var file="user://day_check_%d.cfg"%OS.get_process_id()
	assert(g.cfg.save(file)==OK)
	g.cfg=ConfigFile.new()
	assert(g.cfg.load(file)==OK)
	assert(l.current_trial())
	l.test_date="2028-01-01"
	l.compare(l.adaptation())
	g.verify_blocks()
	assert(not l.confirmed and l.message=="Đang thích nghi")
	l.test_date="2028-01-02"
	l.intro()
	g.press_lab("Đang thử")
	g.press_lab("Đối chứng lại")
	assert(l.same(l.baseline,rec.old) and l.same(l.pair,rec.test))
	g.verify_blocks()
	assert(l.confirmed and l.can_apply(l.latest_record))
	g.press_lab("Áp dụng sens")
	assert(l.adaptation().is_empty() and l.same(l.read_current(),rec.test))
	g.press_lab("Hoàn tác")
	assert(l.same(l.read_current(),rec.old))
	print("DAYS_RELOAD_DUE_CONFIRM_UNDO_OK")
	l.start_trial(rec,7)
	assert(Days.date_for(l.adaptation().due)=="2028-01-09")
	assert(not l.can_apply(l.recommend()))
	g.press_lab("Hoàn tác")
	assert(l.adaptation().is_empty() and l.same(l.read_current(),rec.old))
	print("DAYS_EARLY_UNDO_OK")
	g.home()
	await g.close_cleanly()
