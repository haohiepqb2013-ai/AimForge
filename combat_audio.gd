extends Node

const DIR="res://sound/combat_voice/"
var game
var radio
var pains=[]
var breaths=[]
var ringing
var ring_player: AudioStreamPlayer
var bus: StringName
var low_pass: AudioEffectLowPassFilter
var ringing_strength=0.
var last_ring=-1000
var rng=RandomNumberGenerator.new()
var performers={}

func setup(owner):
	radio=owner
	game=radio.g
	radio.add_child(self)
	bus=StringName("AimForgeCombat"+str(get_instance_id()))
	AudioServer.add_bus()
	var index=AudioServer.bus_count-1
	AudioServer.set_bus_name(index,bus)
	low_pass=AudioEffectLowPassFilter.new()
	low_pass.cutoff_hz=20500.
	low_pass.resonance=.35
	AudioServer.add_bus_effect(index,low_pass)
	for voice in radio.pool+radio.spatial:voice.bus=bus
	ring_player=AudioStreamPlayer.new()
	add_child(ring_player)
	pains=load_set("pain",52)
	breaths=load_set("breath",13)
	ringing=sample("ring.wav")

func sample(file: String):
	var path=DIR+file
	return AudioStreamWAV.load_from_file(path) if FileAccess.file_exists(path) else null

func load_set(prefix: String,count: int):
	var clips=[]
	for i in count:
		var clip=sample("%s_%02d.wav"%[prefix,i+1])
		if clip:clips.append(clip)
	return clips

func register(actor):
	if not performers.has(actor):
		performers[actor]={"next":0.,"last":-1,"breath_last":-1,"breath_at":1.,"hurt_for":0.,"voice":null,"fatigue":0.,"critical_at":3.,"critical":false,"dead":false,"body":null,"hp":100}
	return performers[actor]

func variant(clips:Array,previous:int,start:int=0,end:int=-1):
	if clips.is_empty():return -1
	if end<0:end=clips.size()-1
	var count=end-start+1
	if count<=1:return start
	var candidate=rng.randi_range(start,end)
	if candidate==previous:candidate=start+(candidate-start+1)%count
	return candidate

func make_voice(actor):
	var voice
	if actor==game.cam:
		voice=AudioStreamPlayer.new()
	else:
		voice=AudioStreamPlayer3D.new()
		voice.unit_size=3.2
		voice.max_distance=23.
		voice.attenuation_filter_cutoff_hz=4200.
	voice.bus=bus
	actor.add_child(voice)
	return voice

func play_voice(actor,state,stream,gain:float,pitch:float):
	if not stream or game.opt("Volume")<=0.:return
	if not is_instance_valid(state.voice):state.voice=make_voice(actor)
	var voice=state.voice
	voice.stream=stream
	voice.pitch_scale=pitch
	voice.volume_db=linear_to_db(float(game.opt("Volume"))*gain)
	if voice is AudioStreamPlayer3D:
		var covered=game.course and game.course.blocked(actor.global_position,game.cam.global_position)
		voice.max_distance=12. if covered else 23.
		if covered:voice.volume_db-=5.
	voice.play()

func hurt(actor,force:int,fatal:bool,critical:bool=false):
	if not is_instance_valid(actor):return
	var state=register(actor)
	var first_critical=critical and not state.critical
	if state.dead or (state.next>0. and not fatal and not first_critical):return
	state.critical=state.critical or critical
	if fatal:state.dead=true
	state.next=.42 if force<35 and not critical else .65
	state.breath_at=1.05
	state.critical_at=4.8
	state.hurt_for=4.4 if not fatal else 0.
	var use_bank=not pains.is_empty()
	var slot=-1
	if use_bank:
		var count=pains.size()
		var middle=count/2
		var last_quarter=count*3/4
		if fatal:slot=variant(pains,state.last,last_quarter,count-1)
		elif critical:slot=variant(pains,state.last,middle,count-1)
		else:slot=variant(pains,state.last,middle if force>=35 else 0,count-1 if force>=35 else maxi(0,middle-1))
	state.last=slot
	var clip=pains[slot] if use_bank else radio.effects.get("hurt")
	var pitch=rng.randf_range(.92,1.07) if use_bank else rng.randf_range(.74,1.28)
	play_voice(actor,state,clip,.78 if actor==game.cam else .62,pitch)

func near_shot(strength:float):
	if strength<=.08 or not game.opt("Impact effects") or game.opt("Volume")<=0.:return
	ringing_strength=maxf(strength,ringing_strength)
	var now=Time.get_ticks_msec()
	if now-last_ring<680:return
	last_ring=now
	if ringing:
		ring_player.stream=ringing
		ring_player.pitch_scale=rng.randf_range(.95,1.05)
		ring_player.volume_db=linear_to_db(float(game.opt("Volume"))*lerpf(.12,.35,strength))
		ring_player.play()

func step(dt:float,active:bool):
	var local_body=null
	var audible={}
	if active:
		if game.online():
			var match_game=game.room.game
			if match_game and match_game.me:
				local_body=match_game.me.body
				for pawn in match_game.units.values():
					if pawn!=match_game.me:audible[pawn.c.actor]=[pawn.body,pawn.fast]
				audible[game.cam]=[local_body,match_game.me.fast]
		else:
			if game.combat():local_body=game.course.fight.player
			var running=game.sprinting or (game.held(14) and game.velocity.length_squared()>18.)
			audible[game.cam]=[local_body,running]
		if game.squad:
			for bot in game.squad.units:
				var running=bot.sprinting or (bot.walking and bot.momentum>=4.3)
				audible[bot.actor]=[bot.fight.enemy,running]
	ringing_strength=move_toward(ringing_strength,0.,dt*.9) if local_body and game.opt("Impact effects") and game.opt("Volume")>0. else 0.
	if not local_body or not game.opt("Impact effects") or game.opt("Volume")<=0.:ring_player.stop()
	low_pass.cutoff_hz=lerpf(20500.,2100.,ringing_strength)
	for actor in performers.keys():
		if not is_instance_valid(actor):
			performers.erase(actor)
			continue
		var state=performers[actor]
		state.next=maxf(0.,state.next-dt)
		state.hurt_for=maxf(0.,state.hurt_for-dt)
		if not is_instance_valid(state.voice):continue
		if not active or game.opt("Volume")<=0.:
			state.voice.stop()
	for actor in audible:
		var sample_state=audible[actor]
		var body=sample_state[0]
		var running=sample_state[1]
		var state=register(actor)
		var hp=body.hp if body else 100
		if body!=state.body:
			if state.body!=null:state.dead=false
			state.body=body
		if hp<=0:
			if state.hp>0 and not state.dead:hurt(actor,100,true)
			state.hp=0
			state.fatigue=0.
			continue
		if state.hp<=0:state.dead=false
		state.hp=hp
		state.fatigue=clampf(state.fatigue+dt*(1. if running else -.72),0.,8.)
		if actor!=game.cam and actor.global_position.distance_squared_to(game.cam.global_position)>400.:continue
		var critical=hp<=22
		if critical:
			state.critical_at-=dt
			if state.critical_at<=0. and state.next<=0.:
				hurt(actor,42,false,true)
				state.critical_at=rng.randf_range(6.2,8.1)
				continue
		else:
			state.critical_at=3.
			state.critical=false
		var injured=body and (hp<=68 or body.wound>0. or state.hurt_for>0.)
		var winded=state.fatigue>=4.4
		if (not injured and not winded) or breaths.is_empty():
			state.breath_at=minf(state.breath_at,.75)
			continue
		state.breath_at-=dt
		if state.breath_at>0. or state.next>0.:continue
		if is_instance_valid(state.voice) and state.voice.playing:continue
		var slot=variant(breaths,state.breath_last)
		state.breath_last=slot
		state.breath_at=rng.randf_range(1.35,2.20) if winded or hp<35 else rng.randf_range(2.65,4.05)
		play_voice(actor,state,breaths[slot],.39 if actor==game.cam else .31,rng.randf_range(.93,1.07))

func clear():
	for state in performers.values():
		if is_instance_valid(state.voice):
			state.voice.stop()
			state.voice.queue_free()
	performers.clear()
	last_ring=-1000
	ringing_strength=0.
	if low_pass:low_pass.cutoff_hz=20500.
	if ring_player:ring_player.stop()

func _exit_tree():
	var index=AudioServer.get_bus_index(bus)
	if index>0:AudioServer.remove_bus(index)
