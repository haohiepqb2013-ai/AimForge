extends SceneTree
const Model=preload("res://coach_model.gd")
class Station extends "res://main.gd":
	func smoke():pass

func _initialize():
	if not OS.is_debug_build() or not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	call_deferred("run")

func run():
	var g=Station.new()
	root.add_child(g)
	g.set_process(false)
	for k in ["Quality","Enemy quality"]:g.put(k,1)
	g.put("Volume",0.)
	g.put("Game",0)
	g.put("Weapon",0)
	g.put("Bots",2)
	g.put("Scene",1)
	var t=g.training
	var day=t.today()
	var cfg=ConfigFile.new()
	for mins in [8,10,20,30]:
		var p=Model.build(cfg,0,day,mins)
		var total=0
		var core=0
		var last=""
		for s in p.steps:
			total+=s.secs
			assert(not s.reason.is_empty())
			if s.type=="duel":continue
			assert(s.skill!=last)
			last=s.skill
			if last in ["peek","hold","react"]:core+=s.secs
		assert(total==mins*60)
		if mins!=8:assert(core*100==45*total and p.steps.back().type=="duel")
		else:assert(p.steps.size()==8)
		print("PLAN_MINUTES_OK ",mins," ",total," ",core)
	var rows=[]
	for key in ["medium","smooth","stop"]:
		var points=[]
		for i in 10:points.append(90 if key=="medium" or (key=="stop" and i<5) else 20)
		rows.append({"date":day,"key":key,"points":points,"cat":"move" if key=="stop" else "lab","score":50,"game":0})
	cfg.set_value("coach","log",rows)
	var profile=Model.profile(cfg,0,day)
	assert(profile.track.difficulty==-1 and profile.flick.difficulty==1 and profile.stop.difficulty==0)
	assert(profile.flick.n==10 and profile.hold.n==0 and profile.hold.uncertainty>profile.flick.uncertainty)
	assert(Model.profile(cfg,1,day).flick.n==0)
	assert(Model.priority({"n":10,"score":60,"uncertainty":10,"days":7})>Model.priority({"n":10,"score":60,"uncertainty":10,"days":0}))
	var d={"moving":[0,10],"still":[5,5],"deaths":[],"first":[],"flick":{},"target_moving":[0,0],"target_still":[0,0],"auto":[0,0],"shots":15}
	assert(g.review.suggest(d)[0]=="stop")
	d.moving=[10,10]
	d.first=[1100,1100,1100]
	assert(g.review.suggest(d)[0]=="hold")
	d.deaths=[{"side":"góc"},{"side":"góc"},{"side":"góc"}]
	assert(g.review.suggest(d)[0]=="peek")
	var prior=Model.build(cfg,0,day,10)
	assert(prior.steps[1].skill=="peek")
	cfg.set_value("peek_school","history",[{"date":day,"level":3,"profile":0,"data":{"ok":true}}])
	assert(Model.build(cfg,0,day,10).steps[1].skill=="hold")
	cfg.set_value("peek_school","history",[{"date":"2020-01-01","level":2,"profile":0,"data":{"ok":true}}])
	assert(Model.profile(cfg,0,day).stop.date==day)
	print("MODEL_AND_REVIEW_OK")
	t.rebuild(8)
	for i in 8:
		t.outline()
		var p=t.plan()
		assert(p.index==i)
		var s=p.steps[i]
		t.run_step()
		match s.type:
			"lab":
				g.elapsed=1.
				g._process(.02)
				if s.key=="peripheral":assert(g.lab.detection())
				g.lab.engaged=true
				g.lab.samples.append({"score":81.})
				t.spent=59.99
				g._process(.02)
				await process_frame
			"move":
				for j in 5:
					g.shots+=1
					t.shot(false)
				g.finish()
			"school":
				var a=t.academy
				assert(a.budget==60)
				if s.key==5:
					a.card_start-=61000
					a.choose(a.choice)
				else:
					a.age=60.
					a.timeout()
	assert(t.plan().index==8)
	for skill in t.skills().values():assert(skill.n>0)
	t.detail()
	t.rebuild(20)
	var copy=ConfigFile.new()
	assert(copy.parse(g.cfg.encode_to_text())==OK and copy.get_value("coach","plan").minutes==20)
	print("ASSESSMENT_AND_PROFILE_OK")
	for j in 2:
		t.weekly_run()
		assert(g.mode==4 and g.clock==120 and g.opt("Bots")==1 and g.opt("Bot level")==2 and g.active_weapon==2 and g.current_map==0)
		g.review.data.shots=10
		g.review.data.hits=6
		g.finish()
		assert(g.opt("Bots")==2 and g.opt("Weapon")==0 and g.opt("Scene")==1)
	assert(g.cfg.get_value("coach","transfer").size()==1)
	var archive=g.cfg.get_value("coach","transfer")
	archive[0].week-=1
	archive[0].accuracy=40.
	g.cfg.set_value("coach","transfer",archive)
	t.weekly_active=true
	t.record_week({"shots":10,"hits":6,"kill":[],"deaths":[]})
	assert(g.cfg.get_value("coach","transfer").size()==2)
	t.detail()
	print("WEEKLY_TRANSFER_OK")
	g.home()
	await g.close_cleanly()
