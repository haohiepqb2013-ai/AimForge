extends SceneTree
# Run only in debug with --test. No profile or user music is loaded.
class Station extends "res://main.gd":
	func smoke():pass

var g
func _initialize():
	if not OS.get_cmdline_user_args().has("--test") or not OS.is_debug_build():
		quit(2)
		return
	call_deferred("run")

func duel():
	g.start(4)
	assert(g.entrance and g.elapsed<0)
	g._process(.05)
	var pos=g.cam.position
	assert(not g.weapon.visible and not g.reticle.visible)
	var mouse=InputEventMouseMotion.new()
	mouse.screen_relative=Vector2(140,60)
	var orientation=g.cam.rotation
	g._input(mouse)
	g.fire()
	assert(g.cam.rotation==orientation and g.shots==0)
	g._process(1.)
	assert(g.cam.position.distance_to(pos)>.15)
	g._process(.96)
	assert(not g.entrance and g.reticle.visible and g.cam.position.distance_to(g.base_pos+Vector3.UP*1.65)<.1)
	var c=g.course
	c.corner=false
	c.shift=Vector2.ZERO
	c.actor.position=Vector3(0,1.6,-1.6)
	c.actor.rotation=Vector3.ZERO
	c.set_phase(c.Phase.AIM)
	c.known=g.cam.position
	c.animate(.2)
	return c

func run():
	seed(801)
	g=Station.new()
	root.add_child(g)
	g.set_process(false)
	g.put("Volume",0.)
	g.put("Damage",true)
	g.put("Bot level",4)
	g.put("Bot ms",500)
	g.put("Weapon",5)
	g.put("Bots",1)
	g.put("Zone",1)
	g.put("Quality",0)
	g.put("Enemy quality",0)
	g.put("Recoil",true)
	var c=duel()
	assert(g.effective_ms()==250 and c.range_ms==250)
	assert(g.gear.items.size()==6 and g.gear.ammo[5]==8)
	print("MVP_ENTRY_MS_OK")
	var deck=g.radio
	for key in ["step","sneak","swing"]:
		deck.foley(g.cam,key,1.)
		assert(deck.noise_level==1)
	for key in ["sprint","skid","land","out","drop","seat","rack","casing"]:
		deck.foley(g.cam,key,1.)
		assert(deck.noise_level==2)
		deck._process(.6)
		assert(deck.noise_level==0)
	assert(not g.travel.landed(true))
	c.actor.rotation.y=PI
	c.memory=0.
	c.field.attention=0.
	c.field.priority=0
	deck.foley(g.cam,"casing",1.)
	assert(c.memory>0. and not c.tracking)
	print("MVP_MUTED_NOISE_OK")
	var p=Vector3(-.4,0,2.)
	var q=p+Vector3.RIGHT*.05
	var grid=g.casings
	for i in 5:grid.drop(p)
	assert(not grid.crossed(1,p,q,true))
	grid.tick(44.)
	grid.drop(p)
	grid.tick(1.1)
	assert(grid.mesh.multimesh.visible_instance_count==6)
	assert(not grid.crossed(1,p,q,false) and grid.crossed(1,p,q,true))
	assert(grid.crossed(2,p,q,true) and not grid.crossed(1,p,q,true))
	grid.tick(.601)
	assert(grid.crossed(1,p,q,true))
	grid.tick(43.3)
	assert(grid.cells.is_empty() and grid.mesh.multimesh.visible_instance_count==0)
	print("MVP_CASING_TTL_COOLDOWN_OK")
	deck.speaker.stream=deck.effects.laser
	deck.speaker.play()
	deck.fade=1.
	await physics_frame
	await physics_frame
	assert(deck.hearing_scale(deck.speaker.position)==.6)
	assert(deck.hearing_scale(deck.speaker.position+Vector3.RIGHT*14)==1.)
	deck.paused=true
	assert(deck.hearing_scale(deck.speaker.position)==1.)
	deck.paused=false
	deck.speaker.stop()
	assert(deck.YouTube.lookup("Test_Aim123",[{"title":"A","file":"test","video_id":"Test_Aim123"}])==1)
	g.put("Polite",true)
	g.squad.queue_taunt(c)
	assert(g.squad.talker<0)
	g.put("Polite",false)
	g.squad.queue_taunt(c)
	assert(g.squad.taunt_wait>=.6 and g.squad.taunt_wait<=1.2)
	g.squad.joke_tick(1.21)
	g.squad.queue_taunt(c)
	assert(g.squad.talker<0)
	print("MVP_SPEAKER_POLITE_LINK_OK")
	c=duel()
	g.cam.rotation.x=1.2
	for i in 4:
		g.cooldown=0.
		g.fire()
	assert(g.hits==0 and g.squad.talker==0)
	g.squad.joke_tick(1.3)
	assert(g.squad.next_joke.has(0))
	g.casings.clear()
	for i in 6:g.casings.drop(g.base_pos)
	deck.set_noise(0)
	g.actions[14]=true
	g.move_player(.06,Vector2(0,1),false,false,0)
	assert(g.casings.ready.has(0) and deck.noise_level==2)
	g.actions.clear()
	c.fight.reset_player()
	assert(g.casings.cells.is_empty())
	print("MVP_MISSED_SERIES_RUSH_RESET_OK")
	c=duel()
	assert(c.weapon_for_range(5.)==5 and c.weapon_for_range(15.)==2 and c.weapon_for_range(30.)==4)
	assert(g.gear.pellet(1,2.)>g.gear.pellet(1,16.)*5)
	g.cam.look_at(c.actor.to_global(Vector3(0,-.54,0)))
	var angle=g.cam.rotation.x
	g.fire()
	assert(g.shots==1 and g.hits==1 and g.gear.ammo[5]==7 and g.cam.rotation.x>angle)
	assert(g.casings.cells.values()[0].x==1 and c.fight.enemy.hp<100 and deck.noise_level==2)
	c=duel()
	c.solids.append(AABB(Vector3(-2,0,0),Vector3(4,4,.2)))
	g.cam.look_at(c.actor.position)
	g.fire()
	assert(g.hits==0 and c.fight.enemy.hp==100)
	c.solids.pop_back()
	var leg
	for part in c.fight.volumes(c,false):
		if part[0]>=4:
			leg=part[1].lerp(part[2],.6)
			break
	assert(leg!=null)
	g.cooldown=0.
	g.cam.look_at(leg)
	g.fire()
	assert(c.fight.enemy.damage[4]+c.fight.enemy.damage[5]>0)
	c=duel()
	c.solution=c.torso()
	c.locked_at=1
	c.discharge()
	assert(c.fight.bot_ammo[5]==7 and c.fight.player.hp<100)
	g.casings.clear()
	assert(g.casings.cells.is_empty())
	print("MVP_SG8_PLAYER_AI_LEG_COVER_OK")
	c=duel()
	c.actor.position=g.cam.position+Vector3.FORWARD*1.25
	c.actor.rotation=Vector3.ZERO
	c.solution=g.cam.position
	c.locked_at=1
	c.fight.bot_ammo[5]=0
	c.discharge()
	assert(c.blade.active() and c.fight.player.hp==0 and g.squad.talker==0)
	print("MVP_EMPTY_KNIFE_TAUNT_OK")
	c=duel()
	c.set_phase(c.Phase.RUN)
	c.actor.position=Vector3(0,1.6,2)
	c.solids=[AABB(Vector3(-1,0,-.4),Vector3(2,2.,1.))]
	c.field.jump_cd=0.
	c.vault_check=0.
	assert(not c.try_vault(Vector2(0,-2)))
	c.solids[0]=AABB(Vector3(-1,0,-.4),Vector3(2,1.2,1.))
	c.vault_check=0.
	assert(c.try_vault(Vector2(0,-2)))
	c.vault_step(.42)
	assert(c.visual_jump>1.35)
	c.vault_step(.43)
	assert(c.visual_jump==0 and c.actor.position.z<-.9 and not c.glide.quiet_jump)
	print("MVP_VAULT_OK")
	g.put("Quality",3)
	g.put("Enemy quality",3)
	c=duel()
	g.gear.show_menu(true)
	g.gear.choose(2)
	g.gear.step(.75)
	g.gear.choose(5)
	g.gear.step(.75)
	assert(g.active_weapon==5)
	g.fire()
	g.gear.reload_mag()
	for i in 150:
		g.gear.step(.02)
		g.pose_weapon(.02)
	assert(g.gear.ammo[5]==8)
	for mode in [0,1,2]:
		g.start(mode)
		for frame in 110:g._process(.02)
		assert(not g.entrance)
		if mode!=1:
			g.fire()
			assert(g.shots==1)
	print("MVP_ULTRA_WEAPONS_PRACTICE_OK")
	await g.close_cleanly()
