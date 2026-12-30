extends SceneTree
const Study=preload("res://calibration_fov.gd")
const Profiles=preload("res://calibration_profiles.gd")
class Station extends "res://main.gd":
	func smoke():pass

func _initialize():
	if not OS.is_debug_build() or not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	call_deferred("run")

func run():
	var data={}
	for tag in ["90","100","110","120"]:
		var row={}
		for d in Study.SKILLS:
			row[d]=[]
			for j in 16:row[d].append({"score":60.+j%4})
		row.coverage=[]
		for j in 16:
			row.coverage.append({"available":tag=="120","hit":int(tag=="120")})
		data[tag]=row
	var equal=Study.paired(data,"90",915220)
	assert(equal.chosen=="90" and equal.rows["120"].gain==0. and equal.rows["120"].seen==16)
	for d in Study.SKILLS:
		for j in 16:
			data["100"][d][j].score+=1.9
			data["110"][d][j].score+=30. if j%2==0 else -24.
			data["120"][d][j].score+=14. if j<8 else -1.
	var noise=Study.paired(data,"90",915220)
	assert(noise.chosen=="90" and noise.rows["110"].low<0.)
	print("FOV_EQUAL_NOISE_SMALL_REVERSED_OK ",noise.rows["110"])
	for d in Study.SKILLS:
		for t in data["100"][d]:t.score+=3.
	var clear=Study.paired(data,"90",915220)
	assert(clear.chosen=="100" and clear.rows["100"].low>0.)
	print("FOV_STABLE_OK ",clear.rows["100"])
	var g=Station.new()
	root.add_child(g)
	g.set_process(false)
	g.put("Quality",1)
	g.put("Enemy quality",1)
	g.put("Volume",0.)
	var lab=g.lab
	var trials=0
	for id in [0,1,2,3,4,5]:
		g.put("Game",id)
		lab.intro()
		lab.start_session()
		lab.stage=2
		lab.level=0
		lab.baseline=lab.read_current()
		lab.pair=lab.baseline.duplicate()
		lab.schedule.seed=915220
		lab._queue_fov()
		if Profiles.fixed(id):
			assert(lab.stage==3)
			continue
		var n=lab.jobs.size()/2
		for i in n:
			var job=lab.jobs[i]
			var mirror=lab.jobs[n+(n/4-1-i/4)*4+i%4]
			assert(mirror.tag==job.tag and mirror.drill==job.drill)
			assert(job.seed==lab.jobs[i%4].seed and job.config[0]==lab.pair[0])
			lab.block=job
			lab.current=job.config
			g.cam.fov=job.config[1]
			lab.begin_block()
			if job.drill in ["peripheral","coverage","micro_far"]:
				for j in 12:
					lab.count=j%4+lab.warm_count()
					lab._new_trial()
					if lab.detection():
						lab._measure(lab.shown_at+.001)
						assert(lab.visible_target==lab.tr.available)
						if lab.tr.available:
							assert(g.cam.is_position_in_frustum(g.bot.position))
					if job.drill=="micro_far":
						assert(g.cam.is_position_in_frustum(g.bot.position))
					if job.drill!="coverage":
						assert(Study.fits(lab.goal.x,lab.tr.r,lab.narrow))
					else:
						assert(not Study.fits(lab.goal.x,lab.tr.r,lab.narrow))
					trials+=1
			else:
				assert(job.drill=="close_track")
				for j in 60:lab._measure(1./60.)
				assert(lab.tr.t>.99 and lab.goal.x<1.)
		print("FOV_PROFILE_OK ",id," jobs=",lab.jobs.size())
	g.put("Game",3)
	lab.baseline=[1.,90.]
	lab.pair=[1.,90.]
	lab.fov_result=clear
	lab.results=data
	for row in data.values():
		for t in row.peripheral:t.hit=0
	lab.choose_view("100")
	lab.toggle_comfort("100")
	lab.choose_view("100")
	assert(lab.picked=="" and lab.pair[1]==90.)
	lab.choose_view("110")
	assert(lab.picked=="110")
	print("FOV_GEOMETRY_COMFORT_OK ",trials)
	g.home()
	await g.close_cleanly()
