extends SceneTree
# Run with --headless --script res://coach_test.gd -- --test in a test copy.
class Station extends "res://main.gd":
	func smoke():pass

var g

func _initialize():
	if not OS.is_debug_build() or not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	call_deferred("run")

func ready_round():
	if g.entrance:g.entry_pose(1.)
	g.elapsed=1.
	g.cooldown=0.

func run():
	seed(34119)
	g=Station.new()
	root.add_child(g)
	g.set_process(false)
	var opts={"Quality":1,"Enemy quality":1,"Volume":0.,"Weapon":2,"Damage":true,"Bot level":4,"Bots":1,"Waves":false,"Zone":1,"Seconds":30,"Scene":0}
	for key in opts:g.put(key,opts[key])
	var t=g.training
	var r=g.review
	g.review=null
	g.training=null
	g.home()
	g.start(0)
	ready_round()
	g._process(.02)
	g.fire()
	g.start(4)
	ready_round()
	g._process(.02)
	g.fire()
	g.home()
	g.review=r
	g.training=t
	g.home()
	g.press_lab("Huấn luyện viên")
	assert(not g.playing and t.plan().index==0)
	assert(t.week_of("2026-12-20")+1==t.week_of("2026-12-21"))
	print("COACH_NULL_MENU_OK")
	check_moves()
	check_duel()
	await check_plan()
	g.home()
	await g.close_cleanly()

func check_moves():
	var t=g.training
	for key in ["stop","slide","peek"]:
		t.start_drill(key)
		ready_round()
		assert(g.squad==null and g.clock==60 and g.mode==0)
		g.cam.look_at(g.bot.position)
		if key=="peek":
			assert(g.active_weapon==5 and t.blocked(g.bot.position))
			g.gear.choose(1)
			assert(g.gear.changing==0.)
		t.tick(.02)
		g.fire()
		assert(g.shots==1 and g.hits==0)
		g.cooldown=0.
		if key=="stop":
			g.velocity=Vector3.RIGHT*2.
			t.tick(.1)
			g.velocity=Vector3.ZERO
			t.tick(.1)
		elif key=="slide":
			assert(g.travel.step(.02,true,Vector3.RIGHT*4.,true,true))
		else:
			g.cam.position.x=3.5
			g.cam.look_at(g.bot.position)
			t.tick(.05)
			assert(t.seen_at>=0. and not t.blocked(g.bot.position))
		g.fire()
		assert(g.shots==2 and g.hits==1,key)
		if key=="peek":
			t.tick(.05)
			assert(t.seen_at<0.)
		g.finish()
		assert(t.drill=="" and g.active_weapon==2 and g.opt("Seconds")==30)
	assert(g.history.is_empty())
	print("COACH_STOP_SLIDE_PEEK_OK")

func check_duel():
	var t=g.training
	var r=g.review
	t.save_preset()
	assert(g.cfg.get_value("coach","custom").gun==2)
	for p in t.PRESETS:
		assert(t.run_duel(p))
		ready_round()
		assert(g.squad.units.size()==p.bots and r.active)
		for u in g.squad.units:
			if p.gun>=0:
				assert(u.fight.active_id==p.gun)
				u.switch_for(15.)
				assert(u.fight.active_id==p.gun)
				u.enter()
				assert(u.fight.active_id==p.gun)
		g.home()
		assert(g.opt("Bots")==1 and t.bot_gun==-1 and not r.active)
	assert(r.last_report().is_empty())
	g.start(4)
	ready_round()
	var u=g.course
	u.solids=[]
	u.set_phase(u.Phase.AIM)
	u.actor.position=g.cam.position+Vector3.FORWARD*5.
	u.actor.rotation=Vector3.ZERO
	g.cam.look_at(u.actor.position)
	r.tick(.02)
	g.fire()
	g.bullets.tick(g,.12)
	assert(g.shots==1 and g.hits==1 and r.data.shots==1 and r.data.hits==1)
	assert(r.data.range[0]==[1,1] and r.data.kill.size()==1)
	u.enter()
	u.set_phase(u.Phase.AIM)
	u.actor.position=g.cam.position+Vector3.BACK*4.
	g.gear.loading=.5
	g.radio.note_noise("rack")
	r.tick(.02)
	u.fight.strike(u,true,0)
	assert(r.data.deaths.size()==1 and r.data.deaths[0].side=="sau lưng")
	assert(r.data.deaths[0].noise==2 and is_equal_approx(r.card_left,3.2) and is_instance_valid(r.card))
	r.fade_card(4.1)
	assert(r.card.is_queued_for_deletion())
	g.finish()
	assert(r.last_report().shots==1 and not r.active)
	g.press_lab("Tập lại")
	assert(g.playing and g.mode==4 and r.active and r.data.shots==0)
	g.home()
	assert(t.run_duel(t.PRESETS[0]))
	ready_round()
	var shooter=g.course
	shooter.solids=[]
	shooter.set_phase(shooter.Phase.AIM)
	shooter.actor.position=g.cam.position+Vector3.FORWARD*2.
	shooter.fight.player.hp=1
	shooter.fight.volley(shooter,true,shooter.actor.position,shooter.actor.position.direction_to(g.cam.position))
	g.bullets.tick(g,.12)
	assert(r.data.deaths.size()==1 and r.data.deaths[0].gun==g.GUNS[5])
	g.home()
	r.open_last()
	assert(r.last_report().shots==1 and g.cfg.get_value("coach","reports").size()==1)
	print("COACH_PRESETS_SHOT_DEATH_REVIEW_OK")

func check_plan():
	var prior_reports=g.cfg.get_value("coach","reports",[]).size()
	var t=g.training
	t.rebuild()
	assert(t.plan().steps.size()==5)
	# Exercise resume of a pre-personalization plan without migrating its steps.
	g.cfg.set_value("coach","plan",{"date":t.today(),"index":0,"steps":[{"type":"lab","key":"medium","secs":180},{"type":"lab","key":"wide","secs":120},{"type":"move","key":"stop","secs":120},{"type":"duel","key":"duel","secs":180}]})
	var p=t.plan()
	assert(p.steps[0].secs+p.steps[1].secs+p.steps[2].secs+p.steps[3].secs==600)
	t.run_step()
	g.lab.pause()
	g.press_lab("Tiếp tục")
	assert(g.mode==3 and g.lab.solo.is_valid())
	g.lab.pause()
	g.press_lab("Rời bài đo")
	assert(t.plan().index==0 and not g.playing)
	for i in 2:
		t.run_step()
		ready_round()
		g._process(.02)
		assert(g.lab.measured and g.lab.running)
		g.lab.engaged=true
		t.spent=200.
		for j in 100:
			if not g.lab.running:break
			g.lab._finish_trial(true)
		await process_frame
		assert(t.plan().index==i+1 and not g.playing and g.lab.logbook().is_empty())
	t.run_step()
	assert(t.pending=="move" and g.clock==120)
	for i in 5:
		g.shots+=1
		t.shot(false)
	g.finish()
	assert(t.plan().index==3)
	t.run_step()
	assert(t.pending=="duel" and g.clock==180)
	ready_round()
	for i in 5:
		g.cooldown=0.
		g.fire()
		g.bullets.tick(g,.25)
	g.finish()
	assert(t.plan().index==4)
	var rows=t.weekly()
	assert(rows[["move",0]][1]==1 and rows[["lab",0]][1]==2 and rows[["duel",0]][1]==1)
	t.screen()
	var saved=ConfigFile.new()
	assert(saved.parse(g.cfg.encode_to_text())==OK)
	assert(saved.get_value("coach","plan").index==4 and saved.get_value("coach","reports").size()==prior_reports+1)
	g.lab.intro()
	assert(not g.lab.solo.is_valid())
	print("COACH_PLAN_PAUSE_WEEKLY_SAVE_OK")
