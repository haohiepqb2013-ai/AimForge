extends SceneTree
class Station extends "res://main.gd":
	func smoke():pass

var g
var t

func _initialize():
	if not OS.is_debug_build() or not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	call_deferred("run")

func run():
	g=Station.new()
	root.add_child(g)
	g.set_process(false)
	g.put("Volume",0.)
	g.put("Quality",0)
	g.put("Enemy quality",0)
	g.put("Zone",1)
	g.put("Bots",3)
	g.put("Waves",false)
	g.put("Damage",true)
	var lib=g.maps
	lib.open()
	g.press_lab("Cầu thang")
	var site=lib.check()
	assert(site,lib.report)
	t=site.terrain
	lib.current=site
	g.start(4)
	for i in 140:g._process(.02)
	assert(g.playing and g.squad.units.size()==3)
	curve()
	ledges()
	local()
	stairs()
	bots()
	fatal()
	g.home()
	quit()

func curve():
	for hz in [30,60,144]:
		for pair in [[2.19,0],[2.2,0],[3.5,0],[3.51,10],[5.,27],[7.,58],[9.,98],[40.,100]]:
			var f=preload("res://fall.gd").new()
			var state=[pair[0],0.,false]
			for i in hz*4:
				state=f.step(state[0],state[1],0.,INF,1./hz)
				if state[2]:break
			assert(state[2] and absf(f.distance-pair[0])<.001)
			assert(absf(f.impact_speed-minf(28.,sqrt(48.*pair[0])))<.001)
			assert(f.tier==(2 if pair[0]>3.5 else (1 if pair[0]>=2.2 else 0)))
			assert(f.apply(g.course.fight.player,false,true)==pair[1],str(pair))
	print("FALL_CURVE_30_60_144_OK")

func place(p):
	g.actions.clear()
	g.reset_motion()
	g.base_pos=p
	g.cam.position=p+Vector3.UP*1.65
	g.cam.rotation=Vector3.ZERO
	g.crouch=0.
	g.jump_y=0.
	g.vy=0.
	g.radio.set_noise(0)

func drop(h,low=false):
	place(Vector3(0,h,15))
	for i in 200:
		g.move_player(.01,Vector2.ZERO,false,low,0)
		if g.jump_y==0.:break
	assert(g.base_pos.y==0. and absf(g.fall.distance-h)<.001)

func ledges():
	g.put("Damage",false)
	for jump in [false,true]:
		place(Vector3(1.8,3.6,-6.91))
		if jump:g.vy=5.6
		for i in 150:
			g.move_player(.01,Vector2.DOWN,false,false,0)
			if g.base_pos.y==0. and g.jump_y==0.:break
		var peak=3.6+(5.6*5.6/38. if jump else 0.)
		assert(absf(g.fall.distance-peak)<.001,str([g.base_pos,g.fall.distance]))
		assert(g.fall.tier==2 and g.radio.noise_level==2)
	g.put("Damage",true)
	print("WALK_OFF_AND_JUMP_FROM_DECK_OK")

func local():
	var body=g.course.fight.player
	for low in [false,true]:
		place(Vector3(0,0,15))
		g.vy=5.6
		g.travel.quiet_jump=low
		for i in 70:g.move_player(.01,Vector2.ZERO,false,low,0)
		assert(g.jump_y==0 and body.hp==100 and g.fall.remaining==0.)
		assert(g.radio.noise_level==(0 if low else 2))
	drop(2.8,true)
	assert(body.hp==100 and g.radio.noise_level==2 and g.fall.pace()<1.)
	g.put("Damage",false)
	drop(5.)
	g.course.fight.render(g.course)
	assert(body.hp==100 and g.course.fight.small[0].text=="Rơi -27 HP (miễn)")
	g.move_player(.06,Vector2.ZERO,false,false,0)
	assert(g.cam.position.y<1.5 and absf(g.cam.rotation.z)>.001)
	g.put("Damage",true)
	drop(5.)
	assert(body.hp==73)
	drop(5.,true)
	assert(body.hp==50 and g.radio.noise_level==2)
	print("FALL_NOISE_IMMUNITY_CAMERA_HP_OK")

func stairs():
	place(Vector3(0,3.6,-.65))
	g.actions[14]=true
	var hp=g.course.fight.player.hp
	var slid=false
	for i in 120:
		g.move_player(.02,Vector2.UP,false,i>=9,0)
		if g.travel.remaining>0.:slid=true
		assert(g.jump_y<.001 and g.fall.fall_peak_y==-INF,str([i,g.base_pos,g.jump_y]))
	assert(slid and g.base_pos.y==0. and g.course.fight.player.hp==hp)
	print("STAIR_SLIDE_NO_FALL_OK")

func bots():
	var c=g.squad.units[0]
	c.set_phase(c.Phase.HOLD_SILENT,10.)
	c.shift=Vector2.ZERO
	c.floor_y=5.
	c.actor.position=Vector3(0,5.+c.LOCK_HEIGHT,15)
	for i in 90:c.gravity_step(.01)
	assert(c.fight.enemy.hp==73 and c.floor_y==0. and c.visual_jump==0.)
	var lip=Vector3(1.8,3.6,-7.37)
	c.floor_y=lip.y
	assert(c.safe_move(lip,lip+Vector3.FORWARD*.1,.02)==lip)
	c.floor_y=10.
	c.actor.position=Vector3(0,10.+c.LOCK_HEIGHT,15)
	for i in 110:
		c.gravity_step(.01)
		if c.phase==c.Phase.DOWN:break
	assert(c.fight.enemy.fell and c.phase==c.Phase.DOWN)
	print("BOT_IMPACT_EDGE_AND_DEATH_OK")

func fatal():
	g.squad.focus(g.squad.units[1])
	drop(10.,true)
	assert(g.course.fight.player.hp==0 and g.squad.loss_timer>0.)
	assert(g.review.data.deaths[-1].cause=="Rơi từ độ cao")
	g.squad.tick(.01)
	assert("Rơi từ độ cao" in g.cue.text)
	print("FALL_REVIEW_OK")
