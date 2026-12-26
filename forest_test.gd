extends "res://online_test.gd"

func run():
	port=31965 if OS.get_cmdline_user_args().has("--pass") else 31964
	var h=add()
	var a=add()
	var pass_map=OS.get_cmdline_user_args().has("--pass")
	h.g.put("Quality",3 if pass_map else 2)
	a.g.put("Quality",1 if pass_map else 0)
	connect_test(h,true)
	connect_test(a)
	pump()
	var index=h.g.mission.stages.size()+int(OS.get_cmdline_user_args().has("--pass"))
	h.select_trial(index)
	pump()
	print("LOBBY ",h.title," ",a.title)
	assert(a.stage_index==index and h.layout and a.layout)
	a.ready_up()
	pump()
	assert(h.can_start())
	h.launch()
	pump(254)
	var m=h.game
	var forest=m.forest
	assert(forest and a.game.forest and m.units.size()==2)
	assert(m.me.base.z>40. and forest.papers.size()==2)
	print("NIGHT_SPAWN ",m.me.base," ",m.elapsed)
	assert(forest.plant_count>a.game.forest.plant_count)
	print("QUALITY ",forest.quality," ",forest.plant_count," vs ",a.game.forest.quality," ",a.game.forest.plant_count)
	m.me.noise=0
	m.emit_sound(1,"step")
	assert(m.me.noise==0)
	for paper in forest.papers:
		var path=h.g.terrain.path(m.me.base,paper[0].position)
		assert(not path.is_empty() and path[-1].distance_to(paper[0].position)<1.)
	print("QUIET_ENTRY_AND_TWO_PATHS_OK")
	var first=h.g.squad.units[0]
	var second=h.g.squad.units[1]
	var center=forest.lamps[2]-Vector3.UP*1.25
	first.actor.position=center+Vector3(3.,1.65,1.)
	second.actor.position=center+Vector3(3.,1.65,5.)
	first.actor.rotation=Vector3.ZERO
	second.actor.rotation=Vector3(0,PI,0)
	first.phase=first.Phase.AIM
	second.phase=second.Phase.AIM
	first.floor_y=center.y
	second.floor_y=center.y
	first.fight.recovering=false
	first.rescue_target=null
	first.being_dragged=false
	for bot in h.g.squad.units:bot.fight.bot_lockout=120.
	assert(not forest.visible_contact(first,m.me.eye()))
	first.psyche.kind=0
	first.psyche.pressure=1.
	first.psyche.cooldown=0.
	first.psyche.decision=0.
	first.psyche.step(first,.02)
	assert(first.psyche.frozen>0.)
	var mind=first.psyche
	mind.frozen=0.
	mind.clock=4.
	mind.kind=mind.SENTINEL
	mind.cooldown=0.
	mind.decision=0.
	first.memory=3.
	first.known=center+Vector3(3,1.65,10)
	first.tracking=true
	first.corner=false
	mind.step(first,.02)
	assert(mind.guard>0. and mind.pace()<1.)
	mind.kind=mind.HOT
	mind.guard=0.
	mind.cooldown=0.
	mind.decision=0.
	mind.pressure=0.
	mind.success(34)
	mind.step(first,.02)
	assert(mind.push>0.)
	print("CALM_GUARD_HOT_PUSH_OK")
	second.psyche.kind=0
	second.psyche.pressure=1.
	for i in 48:
		forest.next_check=0.
		forest.answer_at=0.
		forest.politics()
		if forest.split:break
	assert(forest.split and first.psyche.team==1 and second.psyche.team==0)
	print("ARGUMENT_AND_SPLIT_OK")
	m.choose_target(first)
	assert(first.opponent and first.opponent.id==-2)
	assert(first.sight_contact()!=null)
	var previous=second.fight.enemy.hp
	m.attack(-1,2,first.actor.position,Vector3.BACK,false)
	assert(second.fight.enemy.hp==previous)
	h.g.bullets.previous.clear()
	h.g.bullets.tick(h.g,.04)
	assert(second.fight.enemy.hp<previous)
	print("RIVAL_LOS_DAMAGE_OK")
	pump(10)
	assert(a.g.squad.units[0].psyche.team==1)
	print("NIGHT_SPLIT_AND_PANIC_OK")
	for c in h.g.squad.units:m.damage(1,-1-c.slot,0,4,100,[c.actor.position,Vector3.FORWARD])
	pump(5)
	assert(m.report.is_empty())
	for i in 2:
		var pawn=m.units[a.uid] if i==1 else m.me
		pawn.base=forest.papers[i][0].position+Vector3(0,-.15,.4)
		pawn.dest=pawn.base
		pawn.velocity=Vector3.ZERO
		forest.collect()
		print("PAPER ",forest.progress)
		pump(8)
		assert(a.game.forest.progress==forest.progress)
	assert(m.report.won and forest.progress==3)
	print("TWO_PLAYERS_INTEL_WIN_OK")
	h.close()
	a.close()
	quit()
