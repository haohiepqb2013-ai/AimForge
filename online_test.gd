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

