extends "res://online_test.gd"

func key(game,slot:int,pressed:bool):
	var e=InputEventKey.new()
	e.keycode=game.key(slot)
	e.pressed=pressed
	game._input(e)

func set_bindings(game):
	game.cfg.set_value("keys","tap5",true)
	game.cfg.set_value("keys","tap8",false)

func tap(game,slot:int):
	key(game,slot,true)
	key(game,slot,false)

func checks(game,pawn):
	set_bindings(game)
	tap(game,5)
	pump(20)
	assert(pawn.crouch>.58 and pawn.prone.weight==0.)
	var origin: Vector3=pawn.base
	var normal: float=pawn.eye().y
	key(game,8,true)
	key(game,0,true)
	pump(20)
	assert(pawn.eye().y>normal+.12 and pawn.base.distance_to(origin)<.035)
	key(game,0,false)
	key(game,1,true)
	pump(20)
	assert(absf(pawn.eye().y-normal)<.06 and pawn.base.distance_to(origin)<.035 and pawn.prone.weight==0.)
	key(game,1,false)
	key(game,8,false)
	tap(game,game.PRONE_KEY)
	pump(49)
	assert(pawn.prone.weight>.92 and pawn.crouch>1.25)
	tap(game,game.PRONE_KEY)
	pump(37)
	assert(pawn.crouch>.58 and pawn.crouch<.68 and pawn.prone.weight<.03)
	tap(game,5)
	pump(20)
	normal=pawn.eye().y
	origin=pawn.base
	key(game,8,true)
	key(game,1,true)
	pump(23)
	assert(pawn.eye().y<normal-.20 and pawn.base.distance_to(origin)<.035)
	key(game,1,false)
	key(game,8,false)
	pump(12)
	tap(game,5)
	pump(20)

func run():
	var h=add()
	h.solo_menu()
	var depot=h.g.mission.trials.size()-1
	h.select_trial(depot)
	h.launch()
	pump(208)
	for bot in h.g.squad.units:bot.fight.bot_lockout=120.
	var pawn=h.game.me
	checks(h.g,pawn)
	pawn.base=Vector3(13.1,0.,4.32)
	h.g.cam.rotation=Vector3.ZERO
	key(h.g,8,true)
	key(h.g,0,true)
	key(h.g,5,true)
	pump(4)
	tap(h.g,4)
	assert(pawn.climb and pawn.lean.is_zero_approx())
	pump(45)
	assert(not pawn.climb and absf(pawn.base.y-1.02)<.03 and pawn.prone.weight==0.)
	key(h.g,5,false)
	key(h.g,0,false)
	key(h.g,8,false)
	print("SOLO_C_HOLD_CTRL_PEEK_CLIMB_OK")
	var bot=h.g.squad.units[0]
	bot.actor.position=Vector3(13.1,bot.LOCK_HEIGHT,4.32)
	bot.floor_y=0.
	bot.phase=bot.Phase.HIDE
	bot.field.low=true
	bot.shift=Vector2.ZERO
	bot.fight.bot_reload=0.
	bot.visual_jump=0.
	bot.glide.remaining=0.
	bot.vault_check=0.
	bot.field.jump_speed=0.
	for i in 30:bot.animate(.02)
	assert(absf(bot.crouch_peek)<.01)
	bot.phase=bot.Phase.AIM
	bot.tracking=true
	bot.field.incoming=false
	for i in 30:bot.animate(.02)
	assert(bot.crouch_peek>.12)
	bot.phase=bot.Phase.RUN
	assert(bot.try_climb(Vector2(13.1,1.4)) and bot.crouch_peek==0.)
	print("BOT_CROUCH_PEEK_CLIMB_OK")
	h.close()
	port=31789
	var a=add()
	connect_test(h,true)
	connect_test(a)
	pump()
	h.select_trial(depot)
	pump()
	a.ready_up()
	pump()
	h.launch()
	pump(208)
	for enemy in h.g.squad.units:enemy.fight.bot_lockout=120.
	var guest=h.game.units[a.uid]
	checks(a.g,guest)
	assert(a.game.me.crouch>.58 and a.game.me.prone.weight<.03)
	print("COOP_C_HOLD_LATCH_CTRL_PEEK_OK")
	quit()
