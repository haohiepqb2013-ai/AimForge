extends SceneTree
# Reuse Classic's authority in a separate process. No menu input, saves or rendering.
class ServerStation extends "res://main.gd":
	func smoke():pass

var bench=false
var times=[]
var station
var started=0
var joined=false
var accumulator=0.
const STEP=1./60.

func _initialize():
	var config=Marshalls.base64_to_variant(OS.get_environment("AIMFORGE_SESSION"))
	OS.unset_environment("AIMFORGE_SESSION")
	if not config is Dictionary or DisplayServer.get_name()!="headless" or not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	Engine.max_fps=60
	call_deferred("boot",config)

func boot(config):
	var node=ServerStation.new()
	root.add_child(node)
	node.set_process(false)
	for key in config.rules:node.put(key,config.rules[key])
	node.put("Quality",1)
	node.put("Enemy quality",1)
	var r=node.room
	if not config.local:node.maps.root="res://maps"
	r.server_only=true
	r.local_only=config.local
	bench=config.local and OS.get_environment("AF_LOAD13") in ["10","15"]
	if bench:
		seed(915220)
		node.mission.trials=preload("res://load13.gd").setup(node)
	r.owner_key=config.key
	r.open("",false)
	r.fields.nick.text=config.nick
	r.fields.tag.text=config.tag
	r.fields.port.text=str(config.port)
	r.fields.secret.text=config.password
	r.fields.allow.button_pressed=config.allow
	r.connect_room(true)
	if not r.wire:
		quit(3)
		return
	started=Time.get_ticks_msec()
	station=node
	var marker=FileAccess.open(config.marker,FileAccess.WRITE)
	if marker:marker.close()
	print("SERVER_READY ",r.port)

func _process(dt):
	if not station:return false
	var r=station.room
	if not r.wire or (not joined and Time.get_ticks_msec()-started>20000):
		r.close()
		return true
	accumulator=minf(accumulator+dt,STEP*4.)
	while accumulator>=STEP and r.wire:
		accumulator-=STEP
		var start_us=Time.get_ticks_usec() if bench else 0
		if bench and r.game and r.game.elapsed>=0:
			r.game.measure_server=true
			for pawn in r.game.units.values():
				if pawn.body.hp>0:pawn.body.hp=100
		r.tick(STEP)
		if bench and r.game and r.game.elapsed>0:
			if station.pause_game.frozen:
				if not times.is_empty():
					print("TRACE13 ",JSON.stringify(times))
					print("SLOW13 ",JSON.stringify(r.game.slow_steps))
					times.clear()
			else:
				times.append([r.game.host_tick,start_us,Time.get_ticks_usec()])
		if r.owner_connected:joined=true
		elif joined:
			r.close()
			return true
	return false
