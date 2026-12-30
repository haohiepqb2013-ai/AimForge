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
	for level in range(1,6):
		var c=arena(level)
		assert(c.range_ms==[675,500,400,320,250][level-1])
		var wall=AABB(Vector3(-5,0,-1),Vector3(10,3,.3))
		c.solids.append(wall)
		var prior=c.known
		c.observe(.1)
		assert(not c.tracking and prior==c.known)
		assert(not g.squad.director.hear(c,"step",g.cam.position))
		assert(not g.squad.director.hear(c,"out",Vector3(0,1.65,6)))
		assert(c.field.listen(c)==(level>=3))
		if level>=3:
			var pos=c.actor.position
			c.tick(.12)
			assert(c.phase==c.Phase.HOLD_SILENT and c.actor.position==pos and not c.walking and c.momentum==0)
			assert(c.limit==[.95,1.55,2.15][level-3])
		assert(g.squad.director.hear(c,"out",g.cam.position))
		var hint=c.known
		assert(hint!=g.cam.position and hint!=prior and not c.tracking)
		g.squad.director.hear(c,"sprint",g.cam.position)
		assert(c.known==hint and c.field.priority==5)
		c.tick(.02)
		assert(not c.clear_fire() and c.locked_at<0 and c.enemy_shots==0)
		if level in [1,4,5]:assert(c.field.urgent>0 and c.phase==c.Phase.CLOSE)
		if level==1:assert(not c.corner and not c.field.low)
		c.solids.pop_back()
		c.actor.position=g.cam.position+Vector3.FORWARD*1.2
		c.actor.rotation=Vector3.ZERO
		c.set_phase(c.Phase.AIM)
		c.known=g.cam.position
		c.animate(.1)
		c.solution=g.cam.position
		c.locked_at=1
		c.discharge()
		assert(c.blade.active()==(level>=4))
	for cue in ["land","sprint"]:
		var guard=arena(3)
		guard.actor.rotation.y=PI
		assert(guard.field.listen(guard))
		assert(g.squad.director.hear(guard,cue,g.cam.position))
		guard.tick(.02)
		assert(guard.phase==guard.Phase.CLOSE and guard.field.urgent>0 and guard.locked_at<0)
	print("AI_5_TIERS_SOUND_LOS_KNIFE_OK")
	g.put("Damage",false)
	var hidden=arena(2)
	hidden.actor.rotation.y=PI
	var old=hidden.known
	hidden.observe(.8)
	assert(hidden.known==old and not hidden.tracking)
	hidden.route=PackedVector2Array([hidden.anchor()+Vector2.RIGHT])
	hidden.set_phase(hidden.Phase.CLOSE)
	hidden.follow(.1)
	assert(hidden.momentum<=2.1 and not hidden.field.low)
	g.put("Damage",true)
	var bot=arena(5)
	bot.solids=[]
	bot.actor.position.z=3.
	bot.memory=3.
	bot.since_seen=.6
	bot.actor.rotation.y=PI
	bot.field.handle(bot,.02)
	assert(bot.phase==bot.Phase.SOUND_FAKE)
	var origin=bot.anchor()
	for i in 40:
		bot.field.fake_tick(bot,.02)
		if bot.phase!=bot.Phase.SOUND_FAKE:break
	var outward=bot.anchor()-origin
	assert(bot.field.fake_step and outward.length()>=1.27)
	for i in 90:bot.follow(.02)
	assert(bot.field.low and (bot.anchor()-origin).dot(outward)<0)
	for i in 110:
		if bot.route.is_empty():break
		bot.follow(.02)
	assert(bot.route.is_empty() and bot.field.reverse)
	bot.field.round_corner(bot)
	assert(not bot.route.is_empty() and (bot.route[-1]-origin).dot(outward)<0)
	print("AI_REAL_FAKE_AND_REVERSE_OK")
	var team=arena(5,5)
	for c in g.squad.units:c.set_phase(c.Phase.CLOSE)
	g.squad.coordinate()
	assert(team.field.role==team.field.DECOY)
	assert(g.squad.units[1].field.role==team.field.FLANK)
	assert(g.squad.units[1].field.silent(g.squad.units[1]))
	team.set_phase(team.Phase.DOWN)
	g.squad.coordinate()
	assert(g.squad.units[1].field.role==team.field.DECOY)
	var sniper=arena(5)
	sniper.solids=[]
	sniper.observe(.01)
	sniper.animate(.1)
	sniper.engage(1000000)
	assert(not sniper.field.aim_leg and sniper.solution.y>sniper.torso().y-.2)
	sniper.solids.append(AABB(Vector3(-2,0,.7),Vector3(4,1.42,.25)))
	assert(sniper.can_see() and sniper.field.leg_point(sniper)==null)
	sniper.solids.clear()
	# One ARC leg hit adds 23 damage. Start below the current buckle threshold.
	sniper.fight.player.damage[4]=12
	sniper.fight.player.damage[5]=12
	sniper.solution=sniper.field.leg_point(sniper)
	sniper.discharge()
	sniper.g.bullets.tick(sniper.g,.1)
	assert(sniper.fight.player.buckle>0 and sniper.field.finish>0)
	sniper.field.handle(sniper,.02)
	assert(sniper.phase==sniper.Phase.CLOSE)
	sniper.fight.enemy.hp=30
	sniper.field.handle(sniper,.02)
	assert(sniper.fight.recovering and sniper.field.silent(sniper))
	print("AI_ROLE_LEG_PUSH_RETREAT_OK")
	check_contact()
	check_cover()
	check_spacing()
	var data=JSON.parse_string(FileAccess.get_file_as_string("res://examples/harbor.json"))
	data.surfaces=[[-4,4,9,1,"grass"]]
	g.maps.current=g.maps.parse(JSON.stringify(data))
	assert(g.maps.current)
	var slider=arena(3)
	slider.actor.position=Vector3(-4,1.6,5)
	slider.known=Vector3(-4,1.6,1)
	slider.memory=2.
	slider.set_phase(slider.Phase.RUN)
	slider.momentum=5.
	slider.last_step=Vector2.RIGHT
	slider.solids=[AABB(Vector3(-4.6,0,2.8),Vector3(1,2,.3))]
	slider.plan(Vector2(4,5))
	assert(not slider.try_bot_slide())
	slider.bot_ground_velocity=Vector2.RIGHT*5.
	assert(slider.try_bot_slide())
	slider.follow(.02)
	assert(slider.glide.remaining>0)
	var scout=arena(4)
	scout.actor.position=Vector3(-4,1.6,5)
	scout.plan(Vector2(4,5))
	var used=false
	for point in scout.route:
		if point.y<5:used=true
	assert(used and g.custom.nav.get_point_weight_scale(Vector2i(0,10))==1.)
	assert(g.squad.director.audible(g,"sprint",Vector3(0,0,4))<32.)
	scout.known=Vector3(-4,1.6,1)
	scout.memory=2.
	scout.fight.enemy.quiet_time=.75
	scout.solids=[AABB(Vector3(-4.6,0,2.8),Vector3(1,2,.3))]
	scout.follow(.02)
	assert(scout.field.jump_speed>0 and scout.field.low)
	for i in 34:scout.field.handle(scout,.02)
	assert(scout.visual_jump==0 and not scout.glide.quiet_jump)
	print("AI_SOFT_PATH_AND_CROUCH_JUMP_OK")
	var times=[]
	for level in range(1,6):
		arena(level,5)
		g.clock=120.
		for i in 600:
			var t=Time.get_ticks_usec()
			g._process(.02)
			times.append(Time.get_ticks_usec()-t)
		for unit in g.squad.units:
			assert(unit.actor.position.is_finite())
	times.sort()
	print("AI_5_BOTS_3000_TICKS_OK p50_us=",times[1500]," p95_us=",times[2850]," max_us=",times[-1])
	g.home()
	quit()

func check_contact():
	for state in [g.course.Phase.HOLD_SILENT,g.course.Phase.SOUND_FAKE]:
		var c=arena(5)
		c.solids=[]
		c.fight.player.hp=1000 # Keep the target alive even on a first-shot headshot.
		c.set_phase(state,2.)
		g.squad.queue_taunt(c)
		assert(g.squad.talker==c.slot)
		c.tick(.02,1000000)
		assert(c.walking and c.tracking and c.locked_at==1000000 and c.phase==c.Phase.STRAFE)
		assert(g.squad.banter.pending.get("kind","")!="miss" and c.reaction_ms()==250)
		assert(g.squad.director.hear(c,"seat",g.cam.position))
		assert(c.reaction_ms()==170)
		for i in range(1,10):
			c.animate(.02)
			c.tick(.02,1000000+20000*i)
		assert(c.enemy_shots==1 and c.aim_set)
		c.solids=[AABB(Vector3(-8,0,-1),Vector3(16,3,.3))]
		for i in range(10,32):
			c.animate(.02)
			c.tick(.02,1000000+20000*i)
			assert(not c.tracking and c.enemy_shots==1 and c.locked_at<0)
	var c=arena(5)
	c.solids=[]
	c.set_phase(c.Phase.HOLD_SILENT,2.)
	g.squad.queue_taunt(c)
	c.fight.strike(c,false,1,10)
	assert(c.field.incoming and g.squad.banter.pending.get("kind","")!="miss" and c.phase!=c.Phase.HOLD_SILENT)
	c.tick(.02,1000000)
	assert(c.walking and c.field.sidestep>0 and not c.fight.recovering)
	var slid=false
	for i in range(1,16):
		c.animate(.02)
		c.tick(.02,1000000+i*20000)
		if c.glide.remaining>0:slid=true
	assert(slid)
	print("AI_VISIBLE_INTERRUPT_PUNISH_LOS_SLIDE_OK")

func check_cover():
	var c=arena(5)
	c.fight.player.hp=1000
	c.actor.position=Vector3(2.4,1.6,-5)
	c.solids=[AABB(Vector3(-.8,0,-3.3),Vector3(1.6,2.,.6))]
	c.nav.fill_solid_region(c.nav.region,false)
	c.nav.fill_solid_region(Rect2i(-2,-7,5,3),true)
	c.observe(.02)
	assert(c.tracking)
	g.squad.check_pass(g.cam.position,g.cam.position.direction_to(c.actor.position+Vector3(.6,-.3,0)),INF)
	assert(c.field.incoming)
	c.tick(.02,1000000)
	assert(c.field.quick_cover and c.fight.recovering and c.field.cover_side.x<0)
	var peek=false
	var started=false
	for i in range(1,130):
		c.animate(.02)
		c.tick(.02,1000000+i*20000)
		if c.corner and c.phase==c.Phase.SWING:
			assert(c.lean_out.x<0 and c.tuck.x<0)
			peek=true
		if c.corner and c.phase==c.Phase.AIM and c.shift.length()>.28:started=true
		if started and c.shift.length()<.12:break
	assert(peek and started and c.shift.length()<.12)
	print("AI_VISIBLE_PASS_OPPOSITE_JIGGLE_OK")

func check_spacing():
	for gun in [2,5]:
		var c=arena(5)
		c.solids=[]
		c.nav.fill_solid_region(c.nav.region,false)
		c.actor.position=g.cam.position+Vector3.FORWARD*8.
		c.fight.primary=gun
		c.fight.mirror_weapon(c)
		c.observe(.02)
		assert(c.tracking)
		c.field.duel_step(c,.02)
		assert(not c.route.is_empty())
		var delta=c.route[-1].distance_to(c.pos2(c.known))-8.
		if gun==2:
			assert(delta>0.)
			c.actor.position=g.cam.position+Vector3.FORWARD*4.
			c.decision=0.
			c.tactics(.02)
			assert(c.fight.active_id==5 and c.fight.bot_lockout>0.)
		else:
			assert(delta<0.)
			c.actor.position=g.cam.position+Vector3.FORWARD*19.
			c.decision=0.
			c.tactics(.02)
			assert(c.fight.active_id==3 and c.fight.bot_lockout>0.)
		c.decision=0.
		c.fight.bot_lockout=0.
		c.fight.burst_count=2
		c.actor.position=g.cam.position+Vector3.FORWARD*30.
		var prior=c.fight.active_id
		c.tactics(.02)
		assert(c.fight.active_id==prior and c.fight.burst_count==2)
	var guard=arena(5)
	guard.solids=[]
	guard.observe(.02)
	assert(not g.squad.director.hear(guard,"land",Vector3(90,0,90)))
	assert(guard.field.punish==0.)
	for cue in ["land","shot","out","seat","rack"]:
		guard.field.attention=0.
		guard.field.punish=0.
		assert(g.squad.director.hear(guard,cue,g.cam.position))
		assert(guard.field.punish>0. and guard.reaction_ms()==170)
	guard.field.punish=0.
	g.cam.rotation.y=PI
	guard.field.handle(guard,.02)
	assert(guard.field.punish>0.)
	g.cam.rotation.y=0.
	print("AI_RANGE_SWITCH_BURST_HEARING_BACK_OK")
