extends SceneTree
# Execute in a test copy with --headless --script res://mission_test.gd -- --test.
class Station extends "res://main.gd":
	func smoke():pass

var g
var m

func _initialize():
	if not OS.is_debug_build() or not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	call_deferred("run")

func run():
	seed(72381)
	g=Station.new()
	root.add_child(g)
	g.set_process(false)
	m=g.mission
	var opts={"Damage":false,"Waves":true,"Bots":1,"Bot level":1,"Weapon":2,"Zone":0,
		"Seconds":30,"Scene":4,"Volume":0.,"Quality":1,"Enemy quality":1}
	for k in opts:g.put(k,opts[k])
	g.home()
	g.press_lab("Vượt ải")
	assert(m.stages.size()>=3 and not g.playing)
	assert(not m.valid({}) and not m.valid(null))
	var invalid=m.stages[0].duplicate(true)
	invalid.enemies.opposing_gates=[2,2.0]
	assert(not m.valid(invalid))
	var large=m.stages[0].duplicate(true)
	large.enemies={"count":15,"weapons":[],"opposing_gates":[]}
	for i in 15:
		large.enemies.weapons.append("ARC")
		large.enemies.opposing_gates.append(i%5)
	assert(m.valid(large))
	large.enemies.opposing_gates[14]=5
	assert(not m.valid(large))
	invalid=m.stages[0].duplicate(true)
	invalid.enemies.weapons[0]="missing"
	assert(not m.valid(invalid))
	var doc=JSON.parse_string(FileAccess.get_file_as_string("res://examples/harbor.json"))
	g.maps.current=g.maps.parse(JSON.stringify(doc))
	var custom=g.maps.current
	assert(custom!=null)
	for i in 3:
		m.choose(i)
		for lv in range(1,6):
			g.press_lab("Lv %d"%lv)
			g.press_lab("Bắt đầu")
			assert(g.playing and g.combat() and m.active and not g.review.active)
			assert(g.custom==null and g.maps.current==custom and g.current_map==int(m.stages[i].map))
			assert(g.fair() and g.free_zone() and not g.squad.growing)
			assert(g.squad.units.size()==[2,3,5][i])
			var gates=[]
			for c in g.squad.units:
				assert(c.skill==lv-1 and c.wave==1)
				assert(c.door not in gates and c.door==m.gate(c.slot) and c.door<5)
				assert(c.actor.position.z< -38 and c.actor.position.z<g.base_pos.z)
				gates.append(c.door)
				c.switch_for(4.)
				assert(c.fight.active_id==m.weapon(c.slot))
			assert(g.entrance!=null)
			for frame in 155:g._process(.02)
			assert(g.playing and g.elapsed>0. and not g.entrance)
			for c in g.squad.units:assert(c.phase!=c.Phase.OPEN)
			var esc=InputEventKey.new()
			esc.keycode=KEY_ESCAPE
			esc.pressed=true
			g._input(esc)
			assert(g.pause_game.opened and m.active and g.playing)
			g.pause_game.leave()
			assert(not m.active and not g.playing and m.best(m.stages[i])==0)
			for k in opts:assert(g.opt(k)==opts[k])
			await process_frame
	print("MISSIONS_15_LOADOUTS_GATES_ESCAPE_OK")
	check_noise_and_down()
	check_records()
	assert(g.history.is_empty() and g.review.last_report().is_empty())
	g.home()
	g.start(4)
	assert(g.custom==custom and g.review.active and not m.active and g.squad.growing)
	assert(not g.fair() and g.squad.units.size()==1)
	g.home()
	g.training.screen()
	assert(not m.active and not g.playing)
	print("MISSIONS_DUEL_COACH_RESTORE_OK")
	await g.close_cleanly()

func ready_round():
	g.entry_pose(1.)
	g.elapsed=1.
	g.cooldown=0.

func check_noise_and_down():
	m.choose(0)
	m.set_level(1)
	m.launch()
	g.squad.noise("shot",g.cam.position)
	assert(m.loud==0)
	ready_round()
	var a=g.squad.units[0]
	var b=g.squad.units[1]
	g.radio.foley(a.actor,"casing",1.)
	for cue in ["sneak","step","swing"]:g.radio.foley(g.cam,cue,1.)
	assert(m.loud==0)
	for cue in ["sprint","skid","land","out","seat","rack","casing"]:
		g.radio.foley(g.cam,cue,1.)
	assert(m.loud==7)
	a.solids=[]
	a.set_phase(a.Phase.AIM)
	a.actor.position=g.cam.position+Vector3.FORWARD*6.
	a.actor.rotation=Vector3.ZERO
	b.set_phase(b.Phase.OPEN,10.)
	g.cam.look_at(a.actor.position)
	g.fire()
	g.bullets.tick(g,.1)
	assert(a.fight.enemy.hp==0 and g.squad.progress==1 and m.loud==8)
	for i in 110:g._process(.02)
	assert(a.phase==a.Phase.DOWN and a.wave==1 and g.playing)
	b.fight.strike(b,true,0)
	g._process(.02)
	assert(g.death_view.waiting(g) and m.active)
	var space=InputEventKey.new()
	space.keycode=KEY_SPACE
	space.pressed=true
	g._input(space)
	assert(not m.active and not g.playing and not m.last_result.won)
	assert(m.last_result.lost==1 and m.last_result.cleared==1 and m.best(m.stages[0])==0)
	g.press_lab("Chơi lại")
	assert(m.active and m.loud==0 and g.squad.progress==0)
	print("MISSIONS_MUTED_NOISE_ONE_LIFE_NO_RESPAWN_OK")

func clear_stage(seconds):
	ready_round()
	g.elapsed=seconds-.02 # Final shot resolves on the next simulation frame.
	var last=g.squad.units.back()
	for c in g.squad.units:
		if c!=last:c.fight.strike(c,false,0)
	last.solids=[]
	last.set_phase(last.Phase.AIM)
	last.actor.position=g.cam.position+Vector3.FORWARD*6.
	last.actor.rotation=Vector3.ZERO
	g.cam.look_at(last.actor.position)
	g.fire()
	g._process(.02)
	assert(not g.playing and not m.active and m.last_result.won)
	assert(m.last_result.loud==1)
	assert(m.last_result.lost==0 and m.last_result.cleared==g.squad.quota)

func check_records():
	clear_stage(23.25)
	assert(m.best(m.stages[0])==23250 and m.last_result.par)
	g.press_lab("Chơi lại")
	clear_stage(92.)
	assert(not m.last_result.par and not m.last_result.improved and m.best(m.stages[0])==23250)
	g.press_lab("Về chọn ải")
	m.set_level(5)
	assert(m.best(m.stages[0])==0)
	m.launch()
	clear_stage(41.)
	g.press_lab("Ải tiếp")
	assert(m.selected==1 and m.level==5 and m.active)
	clear_stage(39.)
	m.next_stage()
	clear_stage(48.)
	assert(m.selected==2 and m.best(m.stages[2])==48000)
	var cfg=ConfigFile.new()
	assert(cfg.parse(g.cfg.encode_to_text())==OK)
	g.cfg=cfg
	var reload_mission=preload("res://mission.gd").new(g)
	assert(reload_mission.level==5 and reload_mission.best(m.stages[0])==41000)
	assert(reload_mission.best(m.stages[1])==39000)
	reload_mission.level=1
	assert(reload_mission.best(m.stages[0])==23250)
	print("MISSIONS_PAR_NEXT_LEVEL_RECORDS_OK")
