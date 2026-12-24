extends SceneTree
class Station extends "res://main.gd":
	func smoke():pass

var g
func _initialize():
	if not OS.get_cmdline_user_args().has("--test") or not OS.is_debug_build():
		quit(2)
		return
	call_deferred("run")

func arena(level,count=1):
	g.put("Bot level",level-1)
	g.put("Bots",count)
	g.start(4)
	g.elapsed=1.
	var c=g.squad.units[0]
	c.set_phase(c.Phase.AIM)
	c.actor.position=Vector3(0,1.6,-3)
	c.actor.rotation=Vector3.ZERO
	c.known=Vector3(0,1.6,-9)
	c.shift=Vector2.ZERO
	c.corner=false
	return c

func run():
	seed(424242)
	g=Station.new()
	root.add_child(g)
	g.set_process(false)
	g.put("Quality",0)
	g.put("Enemy quality",0)
	g.put("Waves",false)
	g.put("Bot ms",500)
	g.put("Volume",0.)
	g.put("Zone",1)
	g.put("Damage",true)
	g.put("Weapon",2)
	arena(5,5)
	for wave in 16:
		var occupied=[]
		for c in g.squad.units:
			c.enter()
			assert(c.door<5 and c.actor.position.z < -38 and not occupied.has(c.door))
			occupied.append(c.door)
	var doc=JSON.parse_string(FileAccess.get_file_as_string("res://examples/harbor.json"))
	doc.gates.append([0,10,180])
	doc.gates.append([26,-27,-90])
	var layout=g.maps.parse(JSON.stringify(doc))
	assert(layout and layout.opposing_gates()==[0,1,2,3,4])
	doc.gates=[[0,10,180]]
	g.maps.current=g.maps.parse(JSON.stringify(doc))
	assert(g.maps.current and g.maps.current.opposing_gates().is_empty())
	var match_before=g.squad
	g.start(4)
	assert(g.squad==match_before and g.last_help.contains("Duel"))
	g.maps.current=null
	print("OPPOSITE_GATES_OK")
	for quality in 4:
		g.put("Enemy quality",quality)
		var c=arena(4)
		c.glide.step(.01,true,Vector3.RIGHT*5.,true,true)
		c.animate(.1)
		assert(c.glide.remaining>0 and c.actor.position.y<1.)
		c.fight.strike(c,false,0)
		assert(c.phase==c.Phase.DOWN and c.glide.remaining==0 and c.momentum==0)
		var settled
		for i in 90:
			c.age=float(i)/60.
			c.animate(.016)
			assert(c.actor.position.y>=0 and c.mesh_bottom(c.actor)>=0)
			for chain in c.joints:assert(chain[2].global_position.y>=0)
			assert(c.fight.ray(c,false,g.cam.position,Vector3.FORWARD)[0]==-1)
			if i==30:settled=c.actor.transform
			if i>30:assert(settled==c.actor.transform)
		assert(c.actor.position.y<.65)
		c.enter()
		assert(c.rifle.visible and c.glide.remaining==0 and is_equal_approx(c.actor.position.y,c.LOCK_HEIGHT))
	print("SLIDE_DEATH_360_FRAMES_OK")
	var guard=arena(4)
	guard.solids=[AABB(Vector3(-5,0,-1),Vector3(10,3,.3))]
	assert(guard.field.listen(guard))
	var start=guard.anchor()
	var directions=[]
	for i in 60:
		guard.tick(.02)
		guard.animate(.02)
		directions.append(guard.actor.global_basis.z.x)
		assert(guard.anchor()==start and not guard.tracking and guard.enemy_shots==0)
	assert(directions.max()>.7 and directions.min()<-.7)
	assert(g.squad.director.hear(guard,"out",g.cam.position))
	guard.tick(.02)
	guard.animate(.07)
	assert(guard.actor.global_basis.z.z>.8 and not guard.clear_fire())
	print("SILENT_SCAN_AND_TURN_OK")
	for level in [2,3,4,5]:
		var c=arena(level)
		c.actor.rotation.y=PI
		var origin=g.cam.position+Vector3.RIGHT*.8
		var dir=Vector3.FORWARD
		c.solids=[AABB(Vector3(-5,0,-1),Vector3(10,3,.3))]
		g.squad.check_pass(origin,dir,INF)
		assert(not c.field.incoming)
		c.solids=[]
		g.squad.check_pass(origin,dir,2.)
		g.squad.check_pass(origin+Vector3.RIGHT*2.,dir,INF)
		assert(not c.field.incoming)
		var before=c.known
		g.squad.check_pass(origin,dir,INF)
		assert(c.field.incoming==(level>=3) and c.known==before)
		if level>=3:
			c.tick(.02)
			assert(c.fight.recovering and c.visual_jump>0 and c.glide.quiet_jump)
	var runner=arena(3)
	runner.actor.rotation.y=PI
	runner.solids=[]
	runner.momentum=5.
	runner.last_step=Vector2.LEFT
	g.squad.check_pass(g.cam.position+Vector3.RIGHT*.8,Vector3.FORWARD,INF)
	runner.tick(.02)
	assert(runner.glide.remaining>0 and runner.fight.recovering)
	var impact_guard=arena(4)
	impact_guard.actor.rotation.y=PI
	impact_guard.solids=[]
	g.fire_dir=(Vector3(.6,0,-3)-g.cam.position).normalized()
	impact_guard.impact()
	assert(impact_guard.hit_surface)
	g.squad.check_pass(g.cam.position,g.fire_dir,impact_guard.shot_stop,true)
	assert(impact_guard.field.incoming)
	var hit=arena(4)
	hit.solids=[AABB(Vector3(-5,0,-1),Vector3(10,3,.3))]
	hit.fight.strike(hit,false,1,10)
	assert(hit.field.incoming)
	hit.tick(.02)
	assert(hit.fight.recovering and not hit.tracking)
	print("THREAT_OCCLUSION_DAMAGE_OK")
	var scout=arena(5)
	scout.solids=[]
	scout.observe(.05)
	g.cam.position.x+=.2
	scout.observe(.05)
	scout.solids=[AABB(Vector3(-5,0,-1),Vector3(10,3,.3))]
	scout.observe(.05)
	var prediction=scout.field.predicted(scout)
	assert(not scout.tracking and prediction.x>scout.known.x)
	g.cam.position.x-=2.
	assert(scout.field.predicted(scout)==prediction)
	scout.memory=0
	assert(scout.field.predicted(scout)==scout.pos2(scout.known))
	scout.field.sound(scout,"step",Vector2(-1,2))
	scout.field.handle(scout,.25)
	scout.field.sound(scout,"step",Vector2(0,2))
	scout.memory=1.
	assert(scout.field.predicted(scout).x>scout.known.x)
	scout.field.turn_time=0
	scout.set_phase(scout.Phase.HIDE,.44)
	scout.corner=true
	scout.lean_out=Vector2.RIGHT
	for i in 3:
		scout.age=.15*i
		assert(is_equal_approx(scout.field.look(scout,0.,false),[PI*.5,PI*.225,0.][i]))
	print("BOUNDED_PREDICTION_AND_PEEK_OK")
	g.home()
	quit()
