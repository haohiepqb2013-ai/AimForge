extends SceneTree
# Run with --headless --script res://terrain_test.gd -- --test in a test copy.
class Station extends "res://main.gd":
	func smoke():pass

var g
var m
var site
var terrain

func _initialize():
	if not OS.is_debug_build() or not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	call_deferred("run")

func run():
	seed(77881)
	g=Station.new()
	root.add_child(g)
	g.set_process(false)
	for key in ["Quality","Enemy quality","Volume"]:g.put(key,0)
	m=g.mission
	assert(m.stages.size()>=4)
	g.home()
	g.press_lab("Vượt ải")
	g.press_lab("Trang sau")
	assert(m.stages[m.selected].id=="garage")
	site=m.maps.garage
	terrain=site.terrain
	check_schema()
	for lv in range(1,6):
		g.press_lab("Lv %d"%lv)
		g.press_lab("Bắt đầu")
		assert(g.custom==site and g.squad.units.size()==4 and g.terrain==terrain)
		assert(g.base_pos==Vector3(0,0,19) and g.entrance and not g.entrance.temporary)
		for c in g.squad.units:
			assert(c.skill==lv-1 and c.door in site.opposing_gates())
		for i in 220:g._process(.02)
		assert(g.playing and not g.entrance)
		for c in g.squad.units:assert(c.actor.position.z> -22)
		if lv==1:
			# No contact behind the wall at spawn. The S7 guard uses the far ramp.
			var guard=g.squad.units[2]
			for i in 760:
				guard.tick(.02,10000000+i*20000)
				guard.animate(.02)
				if guard.floor_y>3.55:break
			assert(guard.floor_y>3.55)
			print("TERRAIN_GUARD_PATROL_OK")
		if lv<5:m.screen()
		await process_frame
	print("TERRAIN_LEVELS_GATES_OK")
	check_cancel()
	check_walk()
	check_jump()
	check_brass()
	check_sight()
	check_bot()
	for c in g.squad.units:c.fight.strike(c,false,0)
	g._process(.02)
	assert(m.last_result.won and m.best(m.stages[m.selected])>0)
	g.press_lab("Về chọn ải")
	g.press_lab("Trang trước")
	m.launch()
	assert(g.terrain==null and g.custom==null and g.ground_y(Vector3.UP*4)==0.)
	g.home()
	print("TERRAIN_END_RESTORE_OK")
	await g.close_cleanly()

func check_schema():
	assert(g.maps.parse(g.maps.read("res://examples/harbor.json")).terrain==null)
	for key in ["dir","w","y_high","z"]:
		var bad=site.doc.duplicate(true)
		bad.ramps[0].erase(key)
		assert(not g.maps.parse(JSON.stringify(bad)))
	for value in [null,1,{},[{"y":2}]]:
		var bad=site.doc.duplicate(true)
		bad.platforms=value
		assert(not g.maps.parse(JSON.stringify(bad)))
	var bad=site.doc.duplicate(true)
	bad.props[0].kind="other"
	assert(not g.maps.parse(JSON.stringify(bad)))
	bad=site.doc.duplicate(true)
	bad.ramps[0].y_high=21
	assert(not g.maps.parse(JSON.stringify(bad)))
	assert(g.ground_y(Vector3.ZERO)==0.)
	assert(is_equal_approx(terrain.ground_y(Vector3(0,5,0)),3.6))
	assert(terrain.ground_y(Vector3(0,1,0))==0.)
	assert(is_equal_approx(terrain.ceiling(Vector3.ZERO),3.24))
	print("TERRAIN_SCHEMA_LAYERS_OK")

func place(p):
	g.base_pos=p
	g.cam.position=p+Vector3.UP*1.65
	g.cam.rotation=Vector3.ZERO
	g.jump_y=0.
	g.vy=0.
	g.velocity=Vector3.ZERO
	g.crouch=0.
	g.travel=preload("res://stealth.gd").new()

func check_cancel():
	var key=InputEventKey.new()
	for toggle in [false,true]:
		g.set_latch(toggle,5)
		place(Vector3(0,0,18))
		g.actions.clear()
		g.locked.clear()
		key.keycode=g.key(5)
		key.pressed=true
		g._input(key)
		for i in 7:g.move_player(.02,Vector2.ZERO,false,g.raw_held(5),0)
		assert(g.crouch>.6)
		key.keycode=g.key(14)
		g._input(key)
		g.move_player(.02,Vector2.ZERO,false,g.raw_held(5),0)
		assert(g.crouch>0 and g.crouch<.62 and not g.held(5) and not g.sprinting)
		for i in 10:g.move_player(.02,Vector2.DOWN,false,g.raw_held(5),0)
		assert(g.sprinting and g.crouch==0. and g.velocity.length()>4.5 and g.travel.remaining==0.)
		key.pressed=false
		g._input(key)
		for i in 6:g.move_player(.02,Vector2.ZERO,false,g.raw_held(5),0)
		assert(g.held(5)==(not toggle) and g.travel.remaining==0.)
	g.set_latch(false,5)
	g.actions.clear()
	place(Vector3(0,0,18))
	g.crouch=.62
	terrain.boxes.append(AABB(Vector3(-1,1.4,17.5),Vector3(2,.2,1)))
	g.actions[14]=true
	for i in 15:
		g.move_player(.02,Vector2.DOWN,false,false,0)
		assert(g.held(5) and not g.sprinting and g.cam.position.y<1.4)
	for i in 48:g.move_player(.02,Vector2.DOWN,false,false,0)
	assert(g.sprinting and g.crouch==0. and not g.held(5))
	terrain.boxes.pop_back()
	g.actions.clear()
	print("TERRAIN_SPRINT_CANCEL_HOLD_TOGGLE_CLEARANCE_OK")

func check_walk():
	place(Vector3(-5,0,14))
	g.actions[14]=true
	for i in 250:
		g.move_player(.02,Vector2.DOWN,false,false,0)
		assert(g.jump_y==0. and absf(g.base_pos.y-clampf((13.-g.base_pos.z)*.4,0,3.6))<.002)
		if g.base_pos.z<3.4:break
	assert(is_equal_approx(g.base_pos.y,3.6))
	g.actions.clear()
	for i in 330:
		g.move_player(.02,Vector2.UP,false,false,0)
		assert(g.jump_y==0.)
		if g.base_pos.z>13.5:break
	assert(g.base_pos.y==0.)
	for sign_z in [-1.,1.]:
		place(Vector3(-5,1.8,8.5))
		g.velocity=Vector3(0,0,sign_z*5.)
		for i in 20:
			g.move_player(.02,Vector2.ZERO,false,true,0)
			assert(g.travel.remaining>0 and absf(g.base_pos.y-(13.-g.base_pos.z)*.4)<.002)
		assert((g.base_pos.z-8.5)*sign_z>1.)
	place(Vector3(0,0,3.5))
	for i in 180:g.move_player(.02,Vector2.DOWN,false,false,0)
	assert(g.base_pos.z< -3. and g.base_pos.y==0.)
	print("TERRAIN_RUN_SLIDE_UNDERPASS_OK")

func check_jump():
	place(Vector3(6,0,11.75))
	g.vy=5.6
	for i in 38:g.move_player(.02,Vector2.DOWN,false,false,0)
	assert(is_equal_approx(g.base_pos.y,.58) and g.jump_y==0.)
	place(Vector3.ZERO)
	g.vy=12.
	for i in 60:
		g.move_player(.02,Vector2.ZERO,false,false,0)
		assert(g.cam.position.y<3.24 and g.jump_y<=1.381)
	assert(g.jump_y==0.)
	for quiet in [false,true]:
		place(Vector3(-1.8,3.6,3.89))
		g.travel.quiet_jump=quiet
		var initial=m.loud
		var departed=false
		for i in 75:
			g.move_player(.02,Vector2.UP,false,quiet,0)
			if not departed and g.jump_y>0.:
				assert(g.base_pos.z>=4.+terrain.RADIUS-.001 and g.jump_y>3.5 and g.jump_y<3.6)
				departed=true
		assert(departed)
		assert(g.base_pos.y==0. and g.jump_y==0.)
		assert(m.loud==initial+int(not quiet))
	print("TERRAIN_JUMP_CEILING_LANDING_OK")

func check_brass():
	var casings=g.casings
	casings.clear()
	var p=Vector3(.5,3.6,.5)
	for i in 6:casings.drop(p)
	casings.tick(.01)
	assert(is_equal_approx(casings.anchors[casings.cell(p)].y,3.6))
	if DisplayServer.get_name()!="headless":
		assert(casings.mesh.multimesh.get_instance_transform(0).origin.y>3.6)
	assert(not casings.crossed(0,Vector3.ZERO,Vector3(1,0,1),true))
	assert(casings.crossed(0,p,p+Vector3.RIGHT*.5,true))
	print("TERRAIN_CASINGS_OK")

func check_sight():
	var c=g.squad.units[0]
	var low=Vector3(0,1.6,0)
	var high=Vector3(0,5.2,0)
	assert(c.blocked(low,high) and c.blocked(high,low))
	assert(not c.blocked(low,Vector3(0,1.6,6)))
	assert(c.blocked(Vector3(2,.8,6),Vector3(2,.8,8)))
	assert(not c.blocked(Vector3(2,1.65,6),Vector3(2,1.65,8)))
	assert(c.blocked(Vector3(-5,1.,8.5),Vector3(-5,4.,8.5)))
	assert(not c.blocked(Vector3(-5,1.9,8.5),Vector3(-5,2.,10.)))
	assert(c.blocked(Vector3(-5,.2,14),Vector3(-5,.2,7)))
	assert(c.blocked(Vector3(-16,1.,-2),Vector3(-16,1.,2)))
	assert(c.blocked(Vector3(-11,5,4),Vector3(-11,9,4)))
	g.cam.position=Vector3(-5,4.,8.5)
	g.fire_dir=Vector3.DOWN
	c.impact()
	assert(absf(c.shot_stop-2.2)<.001)
	place(Vector3.ZERO)
	c.actor.position=high
	c.floor_y=3.6
	c.set_phase(c.Phase.AIM)
	assert(c.fight.ray(c,false,low,Vector3.UP)[0]<0)
	assert(c.fight.ray(c,true,high,Vector3.DOWN)[0]<0)
	place(Vector3(-5,0,14))
	c.actor.position=Vector3(-5,5.2,3.8)
	c.actor.rotation=Vector3.ZERO
	assert(c.can_see())
	var line=(g.cam.position-c.actor.position).normalized()
	assert(c.fight.ray(c,true,c.actor.position,line)[0]>=0)
	assert(c.fight.ray(c,false,g.cam.position,-line)[0]>=0)
	print("TERRAIN_RAYS_PITCH_OK")

func check_bot():
	var c=g.squad.units[0]
	c.skill=0
	c.shift=Vector2.ZERO
	c.floor_y=0.
	c.actor.position=Vector3(-5,1.6,16)
	c.set_phase(c.Phase.CLOSE)
	c.tracking=false
	c.field=c.Field.new()
	c.glide=preload("res://stealth.gd").new()
	for dest in [Vector3(-5,3.6,2),Vector3(-5,0,16)]:
		c.known=dest+Vector3.UP*1.6
		c.memory=3.
		c.plan(c.pos2(dest))
		assert(not c.route.is_empty())
		var slope=false
		for i in 700:
			c.follow(.02)
			c.animate(.02)
			if c.floor_y>.2 and c.floor_y<3.4:slope=true
			assert(absf(c.actor.position.y-c.floor_y-1.6)<1.)
			if c.route.is_empty():break
		assert(slope and c.anchor().distance_to(c.pos2(dest))<.2 and absf(c.floor_y-dest.y)<.01)
	var stacked=terrain.path(Vector3.ZERO,Vector3(0,3.6,0))
	assert(stacked.size()>30)
	print("TERRAIN_AI_ASCEND_DESCEND_OK")
