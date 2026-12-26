extends SceneTree
# Explicit --test isolates profiles, audio and network bindings. Use a debug Godot build.
class Station extends "res://main.gd":
	func smoke():pass

var stations=[]
var port=31572
var clients=[]
func _initialize():
	if not OS.get_cmdline_user_args().has("--test") or not OS.is_debug_build():
		quit(2)
		return
	call_deferred("run")

func add():
	var station=Station.new()
	root.add_child(station)
	station.set_process(false)
	station.put("Quality",0)
	station.put("Enemy quality",0)
	station.put("Seconds",60)
	stations.append(station)
	return station.room

func connect_test(r,hosting=false,watch=false,passw="abc"):
	r.open()
	r.fields.port.text=str(port)
	r.fields.secret.text=passw
	r.fields.nick.text="Guest"+str(stations.find(r.g))
	r.fields.watch.button_pressed=watch
	r.connect_room(hosting)

func pump(n=20):
	for i in n:
		for s in stations:
			if s.room.active():s.room.tick(.02)
		for r in clients:
			if r.active():r.tick(.02)
		OS.delay_msec(9)

func run():
	var h=add()
	capacity(h)
	assert(not h.active())
	port+=1
	var a=add()
	var b=add()
	connect_test(h,true)
	connect_test(a,false,false,"wrong")
	pump()
	assert(not a.active() and h.members.size()==1)
	connect_test(a)
	connect_test(b,false,true)
	pump()
	assert(h.count_role(false)==2 and h.count_role(true)==1 and not h.can_start())
	a.ready_up()
	pump()
	assert(h.can_start())
	h.select_map(5)
	pump()
	assert(not h.can_start() and h.layout and b.title==h.title)
	a.ready_up()
	pump()
	h.launch()
	pump(30)
	assert(a.game and b.game and b.game.watching and a.g.custom)
	assert(h.game.elapsed<0 and a.game.me.entry and not a.g.weapon.visible)
	pump(152)
	assert(a.game.me.entry.done and a.g.reticle.visible)
	assert(h.game.elapsed>=0 and b.game.follow!=0)
	a.g.actions[0]=true
	a.g.actions[14]=true
	a.g.actions[10]=true
	pump()
	var u=h.game.units[a.uid]
	assert(u.fast and not u.ads and b.game.units[a.uid].fast)
	a.g.actions.clear()
	a.g.actions[5]=true
	a.g.actions[6]=true
	pump()
	assert(u.crouch>.5 and u.lean.x<-.9)
	assert(u.travel.remaining>0 and b.game.units[a.uid].travel.remaining>0)
	a.game.action("knife")
	for attempt in 30:
		pump(1)
		if u.c.blade.drawn and b.game.units[a.uid].c.blade.drawn:break
	assert(u.c.blade.drawn and b.game.units[a.uid].c.blade.drawn)
	a.game.action("fire")
	pump(6)
	assert(u.c.blade.time>0 and u.clip[2]==30)
	pump(33)
	a.game.action("knife")
	pump(6)
	a.game.action("quick")
	pump(6)
	assert(not u.c.blade.drawn and a.g.blade.time>0 and b.game.units[a.uid].c.blade.time>0)
	pump(35)
	assert(not a.g.blade.active() and u.clip[2]==30)
	print("ONLINE_SLIDE_KNIFE_OK")
	a.g.actions.clear()
	a.g.actions[14]=true
	pump(34)
	a.g.actions.clear()
	assert(u.crouch<.1 and not u.prone.hold_latched)
	a.game.action("gun",1)
	pump(29)
	assert(u.gun==1 and a.g.active_weapon==1)
	a.g.cam.rotation.x=.95
	a.game.action("fire")
	pump()
	assert(u.clip[1]==31)
	a.game.action("reload")
	pump()
	assert(a.g.gear.loading>0 and b.game.units[a.uid].reload_time>0)
	pump(70)
	assert(u.clip[1]==32)
	print("SYNC_POSTURE_GUN_RELOAD_OK")
	a.game.action("gun",5)
	pump(40)
	assert(u.gun==5 and a.g.active_weapon==5 and b.game.units[a.uid].gun==5)
	a.game.action("fire")
	pump(15)
	assert(u.clip[5]==7 and b.game.units[a.uid].clip[5]==7)
	assert(not h.g.casings.cells.is_empty())
	assert(not a.g.casings.cells.is_empty() and not b.g.casings.cells.is_empty())
	a.game.action("reload")
	pump(130)
	assert(u.clip[5]==8 and b.game.units[a.uid].clip[5]==8)
	a.game.action("gun",1)
	pump(35)
	print("ONLINE_ENTRY_SG8_SHELLS_OK")
	var e=InputEventKey.new()
	e.pressed=true
	b.game.input(e,KEY_E)
	assert(b.game.follow==a.uid)
	b.game.input(e,KEY_V)
	var here=b.g.cam.position
	b.game.input(e,KEY_W)
	pump()
	assert(b.game.fly and b.g.cam.position.distance_to(here)>1)
	b.game.input(e,KEY_V)
	h.game.me.base=h.g.custom.spawn
	u.base=h.game.me.base+Vector3(0,0,-2)
	a.g.cam.rotation=Vector3(-.24,PI,0)
	pump()
	a.game.action("fire")
	pump()
	assert(h.game.me.body.hp<100 and h.game.me.body.hp>0 and b.game.units[1].body.hp==h.game.me.body.hp)
	pump(65)
	h.game.action("heal")
	pump(145)
	assert(h.game.me.body.hp==100 and b.game.units[1].body.meds==2)
	u.base=h.game.me.base+Vector3(0,0,-1.25)
	a.g.cam.rotation=Vector3(0,PI,0)
	pump(8)
	var bullets=u.clip.duplicate()
	a.game.action("quick")
	pump(8)
	assert(u.clip==bullets and h.game.me.body.hp==0 and b.game.units[1].body.hp==0)
	print("ONLINE_MELEE_DAMAGE_OK")
	pump()
	assert(h.game.watching and h.game.follow==a.uid and a.game.me.kills==1)
	h.game.input(e,KEY_V)
	assert(h.game.fly)
	pump(198)
	assert(not h.game and not a.game and not b.game and not h.can_start())
	print("HEAL_DEATH_FREEFLY_RETURN_OK")
	b.open()
	pump()
	var others=[]
	for i in 3:
		var player=add()
		connect_test(player)
		others.append(player)
	pump()
	h.select_map(1)
	pump()
	for player in others:player.ready_up()
	a.ready_up()
	pump()
	h.launch()
	pump(175)
	assert(h.game.units.size()==5 and h.game.elapsed>0)
	connect_test(b,false,true)
	pump(48)
	print("FIVE_PLUS_LATE_SPECTATOR ",b.game.units.size()," snapshot ",var_to_bytes(h.game.frame()).size())
	assert(var_to_bytes(h.game.frame()).size()<1200)
	assert(not b.g.custom and b.g.current_map==1 and b.game.watching and b.game.units.size()==5)
	for r in others:r.open()
	pump()
	a.open()
	pump()
	assert(h.game.ended!="" and h.count_role(false)==1)
	h.open()
	pump()
	assert(not b.active())
	print("ONLINE_LOOPBACK_OK")
	coop_checks(h,a,b,others)
	quit()

func capacity(h):
	h.allow=false
	connect_test(h,true)
	var a=preload("res://room.gd").new(h.g)
	clients.append(a)
	connect_test(a,false,true)
	pump()
	assert(not a.active() and h.members.size()==1)
	print("SPECTATOR_DISABLED_OK")
	h.open()
	h.allow=true
	connect_test(h,true)
	for i in 11:
		var r=preload("res://room.gd").new(h.g)
		clients.append(r)
		connect_test(r,false,i>=5)
		pump(18)
		if i in [4,10]:assert(not r.active())
		else:assert(r.uid>=2)
	pump()
	assert(h.count_role(false)==5 and h.count_role(true)==5)
	for r in clients:
		if r.active() and not r.watching:r.ready_up()
	pump()
	assert(h.can_start())
	print("CAP_AND_READY_5_PLUS_5_OK")
	for r in clients:
		r.close()
	pump()
	assert(h.members.size()==1)
	h.close()
	print("LEAVE_ALL_OK")
	clients.clear()


func helmet_key(r):
	var event=InputEventKey.new()
	event.keycode=KEY_T
	event.pressed=true
	r.g._input(event)

func check_helmet(h,a,b):
	helmet_key(b)
	assert(not b.game.helmet)
	for side in [h,a]:
		var game=side.game
		var id=a.uid if side==h else 1
		helmet_key(side)
		var cam=game.helmet
		cam.tick(game,.02)
		var pawn=game.units[id]
		assert(cam.visible and cam.target==id and cam.feed.size==Vector2i(320,180))
		assert(cam.feed.find_world_3d()==side.g.cam.get_world_3d() and not cam.feed.audio_listener_enable_3d)
		assert(cam.lens.position.distance_to(pawn.eye())<.1 and cam.lens.rotation.is_equal_approx(pawn.view()))
		assert(cam.title.text.contains(side.members[id].name) and cam.title.text.contains("100 HP"))
		var mesh=pawn.c.actor.get_child(0)
		assert((mesh.layers & side.g.cam.cull_mask)!=0 and (mesh.layers & cam.lens.cull_mask)==0)
		var own=game.me.c.actor.get_child(0)
		assert((own.layers & side.g.cam.cull_mask)==0 and (own.layers & cam.lens.cull_mask)!=0)
		helmet_key(side)
		assert(not cam.visible and cam.feed.render_target_update_mode==SubViewport.UPDATE_DISABLED)
		assert(mesh.layers==1 and own.layers==1 and not game.me.c.actor.visible)
		helmet_key(side)
	print("COOP_HELMET_TOGGLE_VIEW_AUDIO_OK")

func coop_checks(h,a,b,others):
	port+=1
	connect_test(h,true)
	connect_test(a)
	connect_test(b,false,true)
	pump()
	h.g.press_lab("Vượt ải")
	h.select_trial(3)
	pump()
	assert(h.coop and a.coop and b.coop and a.title=="Nhà xe 07" and a.layout.terrain)
	a.ready_up()
	pump()
	assert(h.can_start())
	h.choose_level(5)
	pump()
	assert(not h.can_start() and a.level==5 and b.stage_index==3)
	h.choose_level(1)
	pump()
	a.ready_up()
	pump()
	h.launch()
	pump(36)
	assert(h.game and a.game and b.game.watching and h.g.terrain and a.g.terrain)
	assert(a.game.me.entry and not a.game.me.entry.temporary)
	assert(h.game.me.entry.gate==h.game.units[a.uid].entry.gate)
	assert(h.g.squad.units.size()==4 and a.g.squad.units.size()==4)
	assert(h.g.squad.units[0].skill==0 and a.g.squad.units[0].skill==0)
	pump(133)
	assert(h.game.elapsed>=0 and a.game.me.entry.done)
	print("COOP_LOBBY_LOAD_GATES_OK")
	for c in h.g.squad.units:c.fight.bot_lockout=90.
	var guest=h.game.units[a.uid]
	var host=h.game.me
	check_helmet(h,a,b)
	guest.base=Vector3(0,0,18)
	a.g.actions[5]=true
	pump(10)
	assert(guest.crouch>.6)
	for i in 6:h.g.casings.drop(guest.base)
	a.g.actions[0]=true
	a.g.actions[14]=true
	pump(14)
	assert(guest.fast and guest.travel.remaining==0. and guest.crouch==0. and guest.noise==2)
	assert(a.game.me.fast and a.game.me.crouch==0. and b.game.units[a.uid].fast)
	assert(h.g.casings.ready.has(a.uid))
	a.g.actions[5]=false
	pump(5)
	a.g.actions[5]=true
	pump(7)
	assert(guest.travel.remaining>0 and a.game.me.travel.remaining>0 and not guest.fast)
	a.g.actions.clear()
	pump(35)
	h.g.casings.clear()
	print("COOP_SPRINT_CANCEL_CASINGS_SLIDE_OK")
	# Real client command. The host computes the target and sends only the pose.
	guest.base=Vector3(6,0,12.2)
	a.g.cam.rotation=Vector3.ZERO
	pump(6)
	var rounds=guest.clip[guest.gun]
	a.game.action("jump")
	pump(10)
	assert(guest.climb and guest.climb.mantle and a.game.me.climb_weight>.2)
	a.game.action("fire")
	pump(5)
	assert(guest.clip[guest.gun]==rounds and b.game.units[a.uid].climb_weight>.2)
	pump(17)
	assert(not guest.climb and is_equal_approx(guest.base.y,.58) and a.game.me.climb_weight==0.)
	print("COOP_MANTLE_HOST_SNAPSHOT_NO_SHOT_OK")
	guest.base=Vector3(-5,0,13.3)
	a.g.cam.rotation=Vector3.ZERO
	a.g.actions[0]=true
	a.g.actions[14]=true
	pump(54)
	a.g.actions.clear()
	assert(guest.base.y>1. and a.game.me.base.y>1. and b.game.units[a.uid].base.y>1.)
	assert(guest.noise==2 and guest.reported_noise==2)
	var before=guest.base
	var fake=["control",h.epoch,guest.seq+1,0,0.,0.,"",0,true,1,2,Vector3(12,30,5),7,2]
	h.game.receive_input(a.uid,fake)
	assert(guest.base==before and guest.reported_pose==7)
	h.game.receive_input(a.uid,["control",h.epoch,1])
	assert(guest.base==before)
	print("COOP_RAMP_AUTHORITY_NOISE_OK")
	guest.base=Vector3(0,0,0)
	guest.pose(.01)
	var attacker=h.g.squad.units[0]
	attacker.set_phase(attacker.Phase.AIM,50.)
	attacker.actor.position=Vector3(0,5.2,0)
	attacker.floor_y=3.6
	h.game.attack(-1,2,attacker.actor.position,Vector3.DOWN,false)
	h.g.bullets.tick(h.g,.03)
	assert(guest.body.hp==100)
	attacker.actor.position=Vector3(0,1.6,4)
	attacker.floor_y=0.
	attacker.actor.rotation=Vector3(0,PI,0)
	h.game.choose_target(attacker)
	assert(attacker.opponent==guest and attacker.can_see())
	attacker.fight.bot_lockout=0.
	attacker.fight.burst_count=1
	attacker.sprinting=false
	attacker.locked_at=1
	attacker.solution=guest.eye()
	attacker.discharge()
	assert(guest.body.hp>0)
	h.g.bullets.previous.clear()
	h.g.bullets.tick(h.g,.03)
	assert(guest.body.hp==0 and host.body.hp==100)
	attacker.fight.bot_lockout=90.
	for i in 55:
		pump(1)
		if a.game.watching and b.game.units[a.uid].body.hp==0 and not a.game.last_hit.is_empty():break
	assert(a.game.watching and a.game.follow==1 and not h.game.watching and h.game.ended=="",str([a.game.watching,a.game.follow,h.game.watching,h.game.ended,h.game.living(),a.game.living()]))
	assert(a.game.last_hit.victim==a.uid and b.game.units[a.uid].body.hp==0)
	assert(not a.game.helmet.visible and h.game.helmet.signal_loss.visible)
	pump(53)
	assert(not h.game.helmet.visible and h.game.helmet.target==0)
	helmet_key(h)
	assert(not h.game.helmet.visible)
	print("COOP_HELMET_DEATH_SPECTATE_OFF_OK")
	host.base=Vector3(0,0,0)
	host.pose(.01)
	h.game.attack(-1,2,Vector3(0,1.6,4),Vector3.FORWARD,false)
	pump(54)
	assert(h.game and h.game.ended=="Thất bại", "Giữ cảnh hạ gục trước khi hiện kết quả")
	for i in 105:
		pump(1)
		if not h.game and not a.game and not b.game:break
	assert(not h.game and not a.game and not b.game)
	assert(not h.result.won and not a.result.won and not b.result.won and h.best()==0)
	print("COOP_OCCLUSION_SPECTATE_WIPE_OK")
	h.replay()
	a.replay()
	for i in 250:
		pump(1)
		if a.game and a.game.elapsed>=0.:break
	assert(h.game and a.game and a.game.elapsed>=0. and h.game.me.body.hp==100)
	assert(h.game.units[a.uid].body.hp==100 and h.g.squad.progress==0)
	for c in h.g.squad.units:c.fight.bot_lockout=90.
	a.game.action("gun",5)
	pump(48)
	guest=h.game.units[a.uid]
	assert(guest.gun==5)
	guest.base=Vector3(0,0,18)
	a.g.cam.rotation=Vector3.ZERO
	var bot=h.g.squad.units[0]
	bot.actor.position=Vector3(0,1.60,16.25)
	bot.shift=Vector2.ZERO
	bot.actor.rotation=Vector3.ZERO
	bot.set_phase(bot.Phase.AIM,40.)
	bot.fight.enemy.hurt(4,0,5)
	assert(not bot.fight.enemy.limp())
	bot.fight.enemy.buckle=1.05
	pump(13)
	assert(a.g.squad.units[0].fight.enemy.buckle>0)
	bot.fight.enemy.buckle=0.
	# Leave a damage margin for the randomized spread in this network fixture.
	bot.fight.enemy.hp=70
	bot.actor.position=Vector3(0,1.60,16.25)
	a.g.cam.rotation.x=-.2
	a.game.action("fire")
	pump(22)
	assert(h.game.latest_seed>0 and a.game.latest_seed==h.game.latest_seed and b.game.latest_seed==h.game.latest_seed)
	assert(a.game.pellet_dirs.size()==9)
	for i in 9:assert(a.game.pellet_dirs[i].is_equal_approx(h.game.pellet_dirs[i]))
	assert(guest.kills==1 and h.g.squad.progress==1 and a.g.squad.progress==1,str([guest.kills,h.g.squad.progress,a.g.squad.progress,bot.fight.enemy.hp]))
	assert(b.g.squad.units[0].fight.enemy.hp==0)
	assert(a.g.casings.cells.size()==1 and a.g.casings.cells.keys()==b.g.casings.cells.keys())
	assert(a.g.squad.units[0].last_visual>0)
	assert(a.g.squad.units[0].fight.enemy.pack_visual()==bot.fight.enemy.pack_visual())
	assert(b.g.squad.units[0].fight.enemy.pack_visual()==bot.fight.enemy.pack_visual())
	print("COOP_SHOTGUN_SEED_HIT_OK")
	# Move the guest out of the host's lane before the final three shots.
	var shooting_guest=guest.base
	guest.base=Vector3(1.2,0.,17.)
	guest.pose(.01)
	var old_hp=guest.body.hp
	var friend_origin=guest.eye()+Vector3(0.,0.,1.1)
	var friend_aim=guest.c.actor.to_global(Vector3(0.,-.43,0.))
	h.game.attack(1,0,friend_origin,(friend_aim-friend_origin).normalized(),false)
	assert(guest.body.hp==old_hp)
	h.g.bullets.previous.clear()
	h.g.bullets.tick(h.g,.02)
	assert(guest.body.hp<old_hp and h.game.me.kills==0)
	guest.base=shooting_guest+Vector3.RIGHT*2.
	guest.pose(.01)
	print("COOP_MISSION_FRIENDLY_FIRE_OK")
	for slot in range(1,4):
		var c=h.g.squad.units[slot]
		c.actor.position=Vector3(0,1.6,14)
		c.set_phase(c.Phase.AIM)
		h.game.attack(1,2,h.game.me.eye(),Vector3.FORWARD,false)
		h.g.bullets.previous.clear()
		h.g.bullets.tick(h.g,.05)
	pump(56)
	assert(h.result.won and a.result.won and b.result.won)
	assert(a.result.scores[1][1]==3 and b.result.scores[a.uid][1]==1)
	assert(h.best()>0 and a.best()==h.best() and b.best()==0)
	assert(not h.g.cfg.has_section_key("missions",h.best_key()))
	assert(h.g.mission.selected==0 and not h.g.mission.active)
	print("COOP_WIN_SCORE_RECORD_OK")
	h.return_lobby()
	pump()
	b.open()
	for other in others:connect_test(other)
	pump()
	h.select_trial(2)
	h.choose_level(5)
	pump()
	for other in others:other.ready_up()
	a.ready_up()
	pump()
	h.launch()
	pump(169)
	assert(h.game.units.size()==5 and a.g.squad.units.size()==5 and a.g.squad.units[0].skill==4)
	assert(var_to_bytes(h.game.frame()).size()<1200 and var_to_bytes(h.game.bot_frame()).size()<1200)
	h.game.attack(1,2,h.game.me.eye(),Vector3.UP,false)
	connect_test(b,false,true)
	pump(26)
	assert(b.game and b.game.watching and b.game.units.size()==5 and b.g.squad.units.size()==5)
	assert(not b.g.casings.cells.is_empty())
	for c in h.g.squad.units:c.fight.bot_lockout=90.
	var ids=h.game.living()
	ids.erase(1)
	ids.sort()
	for id in ids:
		helmet_key(h)
		assert(h.game.helmet.target==id)
	helmet_key(h)
	assert(not h.game.helmet.visible)
	helmet_key(h)
	helmet_key(h)
	var lost_id=h.game.helmet.target
	for other in others:
		if other.uid==lost_id:other.open()
	pump(15)
	assert(h.game.helmet.signal_loss.visible and not h.game.helmet.picture.visible)
	pump(52)
	assert(h.game.helmet.visible and h.game.helmet.target==a.uid)
	print("COOP_HELMET_CYCLE_DISCONNECT_OK")
	for other in others:
		if other.active():other.open()
	pump()
	assert(h.game.units.size()==2 and h.game.ended=="")
	h.finish("Test")
	pump()
	h.select_map(1)
	pump()
	assert(not a.coop and not h.coop and not a.g.mission.active)
	h.open()
	pump()
	print("COOP_FIVE_PLAYERS_LATE_WATCH_RETURN_OK")
