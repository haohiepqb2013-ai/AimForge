extends "res://online_test.gd"

func index(r):
	for i in r.g.mission.trials.size():
		if r.g.mission.trials[i].id=="depot_east":return i
	return -1

func send_key(g,slot,pressed):
	var event=InputEventKey.new()
	event.keycode=g.key(slot)
	event.pressed=pressed
	g._input(event)

func run():
	seed(915220)
	var h=add()
	h.solo_menu()
	var depot=index(h)
	assert(depot>=h.g.mission.stages.size())
	h.select_trial(depot)
	assert(h.layout.doc.name=="Bãi Tiếp Vận Đông")
	var terrain=h.layout.terrain
	assert(terrain.baked_graph_loaded and not terrain.heightfield and terrain.ramps.size()==2 and terrain.ladders.size()==1)
	assert(terrain.soil(Vector3(15.,9.,15.))==0.)
	var west_stair=terrain.ramps[0]
	var west_box=h.layout.doc.obstacles[0]
	var box_right=float(west_box[0])+float(west_box[2])*.5
	var stair_left=west_stair.box.position.x+west_stair.frame.origin.x
	assert(stair_left-box_right>=2.5)
	print("DEPOT_STAIR_BOX_GAP ",stair_left-box_right)
	var top=Vector3(0.,2.59,-5.)
	for gate_id in h.layout.opposing_gates():
		var gate=h.layout.gates[gate_id]
		var path=terrain.path(Vector3(gate.entry.x,0.,gate.entry.y),top)
		assert(not path.is_empty() and path[-1].distance_to(top)<.51)
	for r in terrain.ramps:
		for hz in [30,60,120]:
			var feet=r.frame*Vector3(0.,0.,3.3)
			for i in roundi(2.1*hz):
				var dest=feet-r.frame.basis.z*(3./hz)
				feet=terrain.move_feet(feet,dest,terrain.HEIGHT,true)
			assert(absf(feet.y-2.59)<.02)
	print("DEPOT_FLAT_BAKED_TWO_STAIRS_FIVE_GATES_OK")
	var ladder=terrain.ladders[0]
	var low=ladder.frame*Vector3(0.,0.,.72)
	var high=ladder.frame*Vector3(0.,2.59,-.92)
	assert(terrain.ladder_at(low,Vector3.BACK).is_empty())
	assert(terrain.try_climb(h.layout.bounds,low,Vector3.FORWARD)!=null)
	var angled=low+Vector3(.78,0.,.83)
	assert(terrain.try_climb(h.layout.bounds,angled,Vector3.FORWARD)!=null)
	assert(terrain.try_climb(h.layout.bounds,low-Vector3.BACK*.47,Vector3.FORWARD)!=null)
	var high_crate=Vector3(12.8,0.,14.63)
	var dock=Vector3(13.1,0.,4.32)
	var vault=preload("res://vault.gd")
	var low_arc=vault.try_vault(terrain,h.layout.bounds,dock,Vector3.FORWARD)
	assert(low_arc and low_arc.style==vault.PULL and absf(low_arc.finish.y-1.02)<.02)
	assert(not vault.try_vault(terrain,h.layout.bounds,high_crate,Vector3.FORWARD))
	var high_arc=vault.try_vault(terrain,h.layout.bounds,high_crate,Vector3.FORWARD,4.)
	assert(high_arc and high_arc.style==vault.WALL_STEP and absf(high_arc.finish.y-1.97)<.02)
	assert(not vault.try_vault(terrain,h.layout.bounds,Vector3(-.65,0.,-.52),Vector3.FORWARD,6.))
	print("LADDER_OFFSET_AND_STANDING_RUNNING_CLIMB_LIMITS_OK")
	h.launch()
	pump(208)
	for bot in h.g.squad.units:bot.fight.bot_lockout=120.
	var pawn=h.game.me
	pawn.base=angled
	h.g.cam.rotation=Vector3.ZERO
	h.game.action("jump")
	assert(pawn.climb)
	pump(62)
	assert(pawn.climb and pawn.eye().y>low.y+2.)
	pump(100)
	assert(not pawn.climb and pawn.base.distance_to(high)<.08)
	h.g.cam.rotation.y=PI
	h.game.action("jump")
	assert(pawn.climb)
	pump(150)
	assert(not pawn.climb and pawn.base.distance_to(low)<.12)
	print("DEPOT_SOLO_LADDER_UP_DOWN_OK")
	pawn.base=Vector3(12.8,0.,16.3)
	h.g.cam.rotation=Vector3.ZERO
	send_key(h.g,14,true)
	send_key(h.g,0,true)
	pump(3)
	send_key(h.g,4,true)
	send_key(h.g,4,false)
	assert(pawn.pending_jump>0. and pawn.vy==0.)
	pump(35)
	assert(pawn.climb and pawn.climb.style==vault.WALL_STEP)
	send_key(h.g,14,false)
	send_key(h.g,0,false)
	pump(65)
	assert(not pawn.climb and absf(pawn.base.y-1.97)<.03)
	var oblique=Vector3(.49,0.,-.87)
	assert(vault.try_vault(terrain,h.layout.bounds,Vector3(12.5,0.,14.56),oblique,4.)!=null)
	print("DEPOT_EARLY_SPACE_AND_OBLIQUE_APPROACH_OK")
	var climber=h.g.squad.units[0]
	# Manual vault_step freezes every other actor. Keep the test lane clear
	# and use the host pawn as a controlled obstruction instead.
	for other in h.g.squad.units:
		if other==climber:continue
		if other.anchor().distance_to(Vector2(low.x,low.z))<3.:
			print("OTHER_BOT_NEAR_LADDER ",other.anchor(), " y=",other.floor_y)
			other.actor.position.x-=6.
	pawn.base=Vector3(0.,0.,14.)
	climber.actor.position=low+Vector3.UP*climber.LOCK_HEIGHT
	climber.floor_y=low.y
	climber.phase=climber.Phase.RUN
	climber.shift=Vector2.ZERO
	climber.visual_jump=0.
	climber.field.jump_speed=0.
	climber.glide.remaining=0.
	climber.vault_check=0.
	climber.fight.bot_reload=0.
	climber.plan(Vector2(high.x,high.z),high.y)
	assert(climber.route_ladder==ladder)
	pawn.base=high
	assert(not climber.try_climb(Vector2(high.x,high.z)))
	assert(climber.ladder_retry>0. and not climber.route_ladder)
	pawn.base=Vector3(0.,0.,14.)
	climber.ladder_retry=0.
	climber.plan(Vector2(high.x,high.z),high.y)
	climber.follow(.02)
	assert(climber.climb and climber.climb.style==vault.LADDER)
	for i in 160:
		if not climber.climb:break
		climber.vault_step(.02)
	assert(not climber.climb and absf(climber.floor_y-high.y)<.03)
	# Descend, then obstruct the exit after the bot is already climbing.
	for trial in 9:
		var hz=[30,60,120][int(trial/3)]
		var side=-1 if trial%3==0 else 1
		var blocked=trial%3==1
		pawn.base=Vector3(0.,0.,14.)
		var arc=ladder.start(terrain,h.layout.bounds,climber.actor.position-Vector3.UP*climber.LOCK_HEIGHT,side)
		assert(arc)
		climber.begin_traverse(arc,Vector2(arc.finish.x,arc.finish.z),arc.finish.y)
		for i in 8*hz:
			if not climber.climb:break
			if blocked and i==roundi(1.16*hz):pawn.base=high
			var before=climber.actor.position
			climber.vault_step(1./hz)
			assert(before.distance_to(climber.actor.position)<8./hz)
		print("LADDER ",hz," side=",side," blocked=",blocked," floor=",climber.floor_y," active=",climber.climb!=null)
		assert(not climber.climb and absf(climber.floor_y-(0. if blocked or side<0 else high.y))<.03)
	climber.route_ladder=null
	climber.skill=3
	climber.vault_check=0.
	climber.actor.position=high_crate+Vector3.UP*climber.LOCK_HEIGHT
	climber.floor_y=0.
	climber.phase=climber.Phase.RUN
	climber.shift=Vector2.ZERO
	climber.visual_jump=0.
	climber.last_step=Vector2.UP
	climber.sprinting=true
	climber.momentum=4.
	climber.climb_run_up.tick(Vector3.FORWARD*4.,true,.02)
	climber.fight.bot_reload=0.
	assert(climber.try_climb(Vector2(12.8,12.6)))
	assert(climber.climb.style==vault.WALL_STEP)
	for i in 80:
		if not climber.climb:break
		climber.vault_step(.02)
	assert(not climber.climb and absf(climber.floor_y-1.97)<.03)
	print("BOT_LADDER_AND_RUNNING_MANTLE_OK")
	h.close()
	port=31721
	var a=add()
	connect_test(h,true)
	connect_test(a)
	pump()
	h.select_trial(depot)
	pump()
	assert(a.stage_index==depot and a.layout.doc==h.layout.doc)
	a.ready_up()
	pump()
	h.launch()
	pump(208)
	for bot in h.g.squad.units:bot.fight.bot_lockout=120.
	var guest=h.game.units[a.uid]
	h.game.me.base=Vector3(-1.7,0.,3.)
	guest.base=low
	a.g.cam.rotation=Vector3.ZERO
	pump(15)
	a.game.action("jump")
	pump(58)
	assert(guest.climb and a.game.me.climb_weight>.1)
	pump(110)
	assert(not guest.climb and guest.base.distance_to(high)<.08)
	assert(a.game.me.base.distance_to(high)<.15)
	print("DEPOT_COOP_LADDER_OK")
	guest.base=Vector3(12.8,0.,16.3)
	a.g.cam.rotation=Vector3.ZERO
	send_key(a.g,14,true)
	send_key(a.g,0,true)
	pump(5)
	assert(guest.base.z>15.32)
	send_key(a.g,4,true)
	send_key(a.g,4,false)
	pump(4)
	assert(guest.pending_jump>0. or guest.climb)
	pump(28)
	send_key(a.g,14,false)
	send_key(a.g,0,false)
	assert(guest.climb and guest.climb.style==vault.WALL_STEP)
	assert(not a.game.me.climb_pose.is_empty())
	assert(int(a.game.me.climb_pose[0])==vault.WALL_STEP)
	pump(65)
	assert(not guest.climb and absf(guest.base.y-1.97)<.03)
	assert(absf(a.game.me.base.y-1.97)<.05)
	print("COOP_SPRINT_SPACE_MANTLE_POSE_OK")
	var online_bot=h.g.squad.units[0]
	# This case teleports the bot from a live match to a low dock.
	# Start with a fresh route, not a ladder destination on the previous deck.
	online_bot.route_ladder=null
	online_bot.route.clear()
	online_bot.climb=null
	online_bot.vault_left=0.
	online_bot.skill=3
	online_bot.actor.position=dock+Vector3.UP*online_bot.LOCK_HEIGHT
	online_bot.floor_y=dock.y
	online_bot.phase=online_bot.Phase.RUN
	online_bot.shift=Vector2.ZERO
	online_bot.visual_jump=0.
	online_bot.field.jump_speed=0.
	online_bot.glide.remaining=0.
	online_bot.vault_check=0.
	online_bot.fight.bot_reload=0.
	assert(online_bot.try_climb(Vector2(dock.x,1.4)))
	pump(15)
	assert(online_bot.climb and online_bot.climb.style==vault.PULL)
	assert(not a.g.squad.units[0].climb_pose.is_empty())
	assert(int(a.g.squad.units[0].climb_pose[0])==vault.PULL)
	print("COOP_BOT_CLIMB_POSE_OK")
	quit()
