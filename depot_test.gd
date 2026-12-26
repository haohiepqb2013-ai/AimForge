extends "res://online_test.gd"

func index(r):
	for i in r.g.mission.trials.size():
		if r.g.mission.trials[i].id=="depot_east":return i
	return -1

func run():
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
		var feet=r.frame*Vector3(0.,0.,3.3)
		for i in 126:
			var dest=feet-r.frame.basis.z*.05
			feet=terrain.move_feet(feet,dest,terrain.HEIGHT,true)
		assert(absf(feet.y-2.59)<.02)
	print("DEPOT_FLAT_BAKED_TWO_STAIRS_FIVE_GATES_OK")
	var ladder=terrain.ladders[0]
	var low=ladder.frame*Vector3(0.,0.,.72)
	var high=ladder.frame*Vector3(0.,2.59,-.92)
	assert(terrain.ladder_at(low,Vector3.BACK).is_empty())
	assert(terrain.try_climb(h.layout.bounds,low,Vector3.FORWARD)!=null)
	h.launch()
	pump(208)
	for bot in h.g.squad.units:bot.fight.bot_lockout=120.
	var pawn=h.game.me
	pawn.base=low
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
	quit()
