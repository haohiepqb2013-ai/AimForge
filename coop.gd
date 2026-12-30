extends "res://net_match.gd"
# Positive IDs are network players. Negative IDs are -(bot slot + 1).
# The host is the only simulator. Clients own presentation and local aim.
var helmet
var home_gate
var scores={}
var report={}
var last_bots=-1
var poll_probe=null
var poses=[]
var bot_motion=[]
var latest_seed=-1
var pellet_dirs=[]
var last_hit={}
var eliminated={}
var forest
var schedule_field_bots=false
var next_coordination=0.
var bot_schedule={}
var bot_phase=0
var limb_phase=0
var practice
var respawns={}
var starting_spots={}
var wipe_probe_wait=0.
const BOT_FIELDS=37

func spawns(n):
	var out=[]
	for depth in [0.,1.2,-1.2,2.4,-2.4]:
		for x in [0.,-1.2,1.2,-2.4,2.4]:
			var pos=home_gate+Vector3(x,0.,-depth).rotated(Vector3.UP,g.cam.rotation.y)
			if not g.course.player_safe(pos,.42):continue
			if g.terrain:pos.y=g.ground_y(pos)
			out.append(pos)
			if out.size()==n:return out
	return out

func mount():
	home_gate=g.base_pos
	schedule_field_bots=g.custom!=null and g.custom.get_meta("depot_east",false)
	super.mount()
	if ended!="":return
	for id in units:
		scores[id]=[g.room.members[id].name,0]
		starting_spots[id]=units[id].base
	g.squad=preload("res://squad.gd").new(g)
	g.squad.growing=g.room.drill==3 and g.room.drill_waves
	if g.room.drill>=0:
		g.squad.quota=clampi(g.room.drill_bots,1,g.squad.cap) if g.room.drill==3 and g.squad.cap>0 else 0
		if g.room.drill<3:practice=preload("res://room_practice.gd").new(self,home_gate)
	if g.room.host:
		if g.squad.quota>0:g.squad.begin(g.DuelCourse.new(g,g.course,g.make_actor()))
	else:
		for slot in g.squad.quota:add_remote_bot()
	for c in g.squad.units:add_armband(c,TEAM_RED)
	if g.room.drill<0 and g.mission.trials[g.room.stage_index].objective.type=="intel":
		forest=preload("res://forest_ops.gd").new()
		forest.start(self)

func add_remote_bot():
	var c=g.DuelCourse.new(g,g.course,g.make_actor())
	c.door=g.squad.gate(c)
	c.actor.hide()
	g.squad.units.append(c)
	poses.append(null)
	bot_motion.append(preload("res://net_motion.gd").new())
	if received:add_armband(c,TEAM_RED)


func depart(id):
	respawns.erase(id)
	starting_spots.erase(id)
	for c in g.squad.units:
		if c.opponent and c.opponent.id==id:
			c.opponent=null
			c.tracking=false
			c.locked_at=-1
	super.depart(id)

func choose_target(c):
	# Score only contacts inside this bot's own FOV with an unobstructed head/torso.
	var previous=c.opponent
	var best=null
	var distance=INF
	var best_contact=null
	var candidates=units.values()
	var index=-1
	if forest and forest.split:
		for rival in forest.rivals:
			if rival.c.psyche.team!=c.psyche.team:candidates.append(rival)
		# Test the incumbent first. Keep original ordering on an exact tie.
		index=candidates.find(previous)
		if index>0:
			candidates.remove_at(index)
			candidates.push_front(previous)
	# Forest scans evaluate all candidates from the same pose.
	var batch=forest and forest.split and candidates.size()>1 and c.phase not in [c.Phase.DOWN,c.Phase.OPEN]
	var origin:Vector3=c.actor.position
	var forward:Vector3=c.view_forward() if batch else Vector3.ZERO
	var cone:float=c.view_cone() if batch else 0.
	const Meter=preload("res://frame_recorder.gd")
	for i in candidates.size():
		var u=candidates[i]
		if u.body.hp<=0:continue
		c.opponent=u
		var weight=.74 if u==previous else 1.
		# The only possible contacts are the eye and torso. A farther
		# candidate cannot beat an already visible closer one, even if lit.
		var contact
		if batch:
			var head:Vector3=u.eye()
			var chest:Vector3=u.c.actor.to_global(Vector3(0,-.382,0))
			if best and origin.distance_squared_to(head)*weight>distance and origin.distance_squared_to(chest)*weight>distance:continue
			var stamp=Meter.clock()
			contact=c.contact_in_view(origin,forward,cone,head,chest,forest)
			Meter.finish_part(2,stamp)
		else:
			if forest and best and origin.distance_squared_to(c.target_eye())*weight>distance and origin.distance_squared_to(c.torso())*weight>distance:continue
			contact=c.sight_contact()
		if contact==null:continue
		var d=c.actor.position.distance_squared_to(contact)*weight
		if d<distance or (d==distance and best==previous and i<=index):
			distance=d
			best=u
			best_contact=contact
	c.opponent=best
	if previous!=best:
		c.tracking=false
		c.locked_at=-1
		c.aim_set=false
		c.fight.burst_count=0
		c.next_sample=0
	if best:
		c.fight.player=best.body
		c.sight_point=best_contact

func server(dt):
	if not report.is_empty():
		delay-=dt
		if delay<=0:g.room.complete(report)
		return
	super.server(dt)

func field_bot_step(bot,dt):
	var recorder=preload("res://frame_recorder.gd")
	if g.room.solo and recorder.active and recorder.comparison=="B":return
	if not bot_schedule.has(bot.slot):
		var offset=(bot.slot%5)*.009
		if forest and g.squad.units.size()>5:
			offset=fposmod(bot.slot*.61803398875,1.)/24.
		bot_schedule[bot.slot]={"next":elapsed+offset,"age":0.}
	var schedule=bot_schedule[bot.slot]
	schedule.age+=dt
	if elapsed<schedule.next:return
	bot.scan_for_tick=false
	target_step(bot)
	var step=schedule.age
	schedule.age=0.
	if forest and g.squad.units.size()>5:
		# Preserve independent phases after a slow frame. Simulate all elapsed time once.
		schedule.next+=(1.+floor((elapsed-schedule.next)*24.))/24.
	else:schedule.next=maxf(schedule.next+1./24.,elapsed)
	bot.tick_scheduled(step)
	bot.scan_for_tick=false
	bot.animate(step)

func target_step(bot):
	if bot.phase in [bot.Phase.DOWN,bot.Phase.OPEN]:return
	const INTERVAL := .125
	if bot.next_target_scan<0.:
		bot.next_target_scan=elapsed+(fposmod(bot.slot*.61803398875,1.) if forest and g.squad.units.size()>5 else (bot.slot%5)/5.)*INTERVAL
	if elapsed<bot.next_target_scan and (not bot.opponent or bot.opponent.body.hp>0):return
	bot.next_target_scan=maxf(bot.next_target_scan+INTERVAL,elapsed+.001)
	choose_target(bot)
	bot.scan_for_tick=forest!=null and bot.opponent!=null

func resolve_combat(dt):
	g.elapsed=elapsed
	for u in units.values():
		if u.body.hp>0:u.shoot([])
	if forest:
		forest.collect()
		forest.politics()
	if (not forest and not schedule_field_bots and not g.room.server_only) or elapsed>=next_coordination:
		g.squad.coordinate()
		next_coordination=elapsed+.1
	g.squad.banter.tick(dt,true)
	# Keep pawn input and projectile sweeps on every 60 Hz step. On large
	# dedicated squads split the ordinary arena bots over two fixed phases.
	var split=g.room.server_only and not forest and not schedule_field_bots and g.squad.units.size()>=10
	bot_phase=1-bot_phase
	for c in g.squad.units:
		if forest or schedule_field_bots:
			field_bot_step(c,dt)
		elif split:
			var step=dt+bot_schedule.get(c.slot,0.)
			if c.slot%2!=bot_phase and step<1./30.:
				bot_schedule[c.slot]=step
				continue
			bot_schedule[c.slot]=0.
			c.scan_for_tick=false
			target_step(c)
			c.tick_scheduled(step)
			c.animate(step)
		else:
			target_step(c)
			c.tick_scheduled(dt)
			c.animate(dt)
	if g.room.drill>=0:
		for pawn in units.values():
			if pawn.body.hp>0:
				respawns.erase(pawn.id)
				continue
			if not respawns.has(pawn.id):respawns[pawn.id]=elapsed+3.
			if elapsed>=respawns[pawn.id]:respawn(pawn)
		if practice:practice.simulate(dt)
		if elapsed>=g.room.duration:
			ended="Hoàn thành bài tập"
			delay=4.
		return
	var win=g.squad.progress==g.squad.quota and (not forest or (forest.progress==3 and not living().is_empty()))
	if not win and (not living().is_empty() or (g.room.solo and g.death_view.waiting(g))):
		wipe_probe_wait=0.
		return
	if not win and not g.room.solo and wipe_probe_wait<8.:
		wipe_probe_wait+=dt
		for bot in g.squad.units:
			if bot.phase!=bot.Phase.DOWN and bot.post_down.state==bot.post_down.State.CHECK:return
	ended="Qua ải" if win else "Thất bại"
	report={"won":win,"ms":maxi(1,roundi(elapsed*1000.)),"cleared":g.squad.progress,"scores":scores.duplicate(true)}
	delay=(0. if g.room.solo else 2.2) if not win else .75
	g.room.broadcast(frame())
	g.room.broadcast(bot_frame())

func respawn(pawn):
	for point in [starting_spots[pawn.id]]+spawns(g.room.LIMIT):
		var probe=point+Vector3.UP*.08
		if not g.actor_motion(probe,point,1.65,pawn.c).is_equal_approx(point):continue
		pawn.rejoin_practice(point)
		if pawn==me:watching=false
		respawns.erase(pawn.id)
		break

func input(e,code):
	if code==g.key(g.HELMET_KEY):
		if e.pressed and not menu and not g.gear.menu and not waiting and received and elapsed>=0 and ended=="" and not watching and me and me.body.hp>0:
			if not helmet:
				helmet=preload("res://helmet_cam.gd").new()
				helmet.setup(g)
			helmet.cycle(self)
		return
	super.input(e,code)

func tick(dt):
	super.tick(dt)
	if g.room.server_only or not g.room.game or not received or not g.squad:return
	if not g.room.host:
		limb_phase=1-limb_phase
		g.squad.banter.tick(dt,false)
		for i in poses.size():
			if poses[i]!=null:replicate(g.squad.units[i],poses[i],dt,bot_motion[i])
	if helmet:helmet.tick(self,dt)
	if forest:
		forest.trees.tick(dt,elapsed)
		forest.grass.tick(self,dt,forest.trees.wind)
	if g.room.drill>=0:
		if me and me.body.hp<=0 and ended=="":g.cue.text="Đang chờ hồi sinh…"

func send_snapshot():
	if g.room.solo:return
	super.send_snapshot()
	if g.squad:
		var trace=g.room.net_trace
		var start_us=Time.get_ticks_usec() if trace.active else 0
		var packet=bot_frame()
		var built=Time.get_ticks_usec() if trace.active else 0
		g.room.broadcast(packet,true)
		if trace.active:trace.record(5,g.room.uid,host_tick,built-start_us,Time.get_ticks_usec()-built,packet[4].size())
	if practice:g.room.broadcast(practice.frame(),true)

func bot_frame():
	var rows=[]
	var gates=PackedInt32Array()
	for c in g.squad.units:
		gates.append(c.door)
		var p=c.actor.position
		var r=c.base_pose_rotation
		var b=c.fight.enemy
		var flags=(c.psyche.team<<22) | int(c.blade.drawn) | int(c.sprinting)<<1 | int(b.backup)<<2 | int(b.brace)<<3 | roundi(c.climb_weight*255.)<<4
		flags|=int(b.unarmed())<<12 | roundi(c.prone_pose.weight*255.)<<13 | int(b.field_dressing)<<21
		var angles=c.rifle.rotation
		var row=PackedFloat32Array([p.x,p.y,p.z,r.x,r.y,r.z,c.floor_y,c.phase,c.age,c.fight.active_id,
			c.fight.active_scope,b.hp,b.buckle,b.drop,b.heal,b.flinch,b.clutch,c.fight.bot_reload,c.crouched,
			c.visual_jump,c.glide.remaining,c.blade.time,flags,c.load_pose,c.gait,c.moving_weight,
			c.last_step.x,c.last_step.y,c.shift.x,c.shift.y,angles.x,angles.y,
			c.actor_flash,c.doors[c.door].position.y,b.wrapped | b.treatment_zone<<3,c.door_progress,b.pack_visual(c.rig_mantle)])
		if not c.climb_pose.is_empty():row.append_array(c.climb_pose)
		rows.append(row)
	return ["bots",g.room.epoch,host_tick,g.squad.progress,rows,gates]

func replicate(c,s,dt,motion=null):
	c.taunt_pose=maxf(0.,c.taunt_pose-dt)
	c.mercy_pose=maxf(0.,c.mercy_pose-dt)
	var alpha=1.-exp(-dt*32.) if c.actor.visible else 1.
	var waiting_at_gate=int(s[7])==c.Phase.OPEN and s[8]<0.
	c.actor.visible=not waiting_at_gate
	if not waiting_at_gate:c.doors[c.door].position.y=s[33]
	c.door_progress=s[35]
	if waiting_at_gate:return
	var pos=Vector3(s[0],s[1],s[2])
	var seated=false
	var depth:float=s[18]
	if motion and not motion.times.is_empty():
		var can_coast=float(s[19])<=.01 and float(s[20])<=0. and ((int(s[22])>>4)&255)==0
		var stance=lerpf(.62*s[18],1.18,((int(s[22])>>13)&255)/255.)
		# Translate the spring by the displayed stance change, keeping its velocity.
		seated=can_coast and motion.drawing and motion.smooth_clock and alpha<1. and int(s[7])!=c.Phase.DOWN and ((int(s[22])>>13)&255)==0 and c.climb_weight<=.01 and absf(c.floor_y-s[6])<.05
		if seated:
			depth=motion.seat_step(c.crouched,depth,dt,51.,true)
			motion.drawn.y-=motion.BOT_SEAT_DROP*(depth-c.crouched)
		else:motion.seat_speed=0.
		pos=motion.sample_remote(dt,can_coast,c,s[6],1.65-stance,((int(s[22])>>4)&255)!=0,depth if seated else -1.)
	if motion and motion.trial and motion.visuals.size()>=2:
		s=s.duplicate()
		for field in [3,4,5,6,18,19,23,24,25,26,27,28,29,30,31]:
			s[field]=motion.visual(field,s[field],field==4 or field==24)
	var phase=int(s[7])
	var b=c.fight.enemy
	b.hp=int(s[11])
	b.unpack_visual(int(s[36]))
	c.fight.apply_bot_uniform(c)
	c.rig_mantle=bool(int(s[36])&(1<<17))
	c.climb_pose=s.slice(BOT_FIELDS)
	if phase==c.Phase.DOWN:
		if c.phase!=phase:
			if alpha==1.:
				c.actor.position=pos
				c.floor_y=s[6]
			c.phase=phase
			c.age=0.
			c.begin_fall()
		c.age=maxf(c.age+dt,s[8])
		c.pose_fall()
		return
	if c.phase==c.Phase.DOWN:c.reset_death_pose()
	c.phase=phase
	c.actor.position=pos if motion else c.actor.position.lerp(pos,alpha)
	var pose_alpha=1.-exp(-dt*18.) if motion and alpha<1. else alpha
	var pose=Vector3(lerpf(c.base_pose_rotation.x,s[3],pose_alpha),lerp_angle(c.base_pose_rotation.y,s[4],pose_alpha),lerpf(c.base_pose_rotation.z,s[5],pose_alpha))
	c.floor_y=lerpf(c.floor_y,s[6],alpha)
	var flags=int(s[22])
	if forest and c.psyche.team!=((flags>>22)&1):forest.band(c,(flags>>22)&1)
	c.climb_weight=((flags>>4)&255)/255.
	b.remote_unarmed=bool(flags&(1<<12))
	b.field_dressing=bool(flags&(1<<21))
	c.prone_pose.weight=((flags>>13)&255)/255.
	b.backup=bool(flags&4)
	b.left=b.backup
	b.brace=bool(flags&8)
	b.wrapped=int(s[34])&7
	b.treatment_zone=(int(s[34])>>3)&7
	c.fight.primary=int(s[9])
	c.fight.mirror_weapon(c,int(s[10]))
	b.buckle=s[12]
	b.drop=s[13]
	b.heal=s[14]
	b.flinch=s[15]
	b.clutch=s[16]
	c.fight.bot_reload=s[17]
	c.crouched=depth if seated else lerpf(c.crouched,s[18],pose_alpha)
	c.visual_jump=lerpf(c.visual_jump,s[19],pose_alpha)
	c.glide.remaining=s[20]
	c.update_bot_slide_pose(dt)
	c.blade.time=s[21]
	c.blade.drawn=bool(flags&1)
	c.sprinting=bool(flags&2)
	c.load_pose=s[23]
	c.gait=lerp_angle(c.gait,s[24],pose_alpha)
	c.moving_weight=lerpf(c.moving_weight,s[25],pose_alpha)
	c.last_step=Vector2(s[26],s[27])
	c.shift=c.shift.lerp(Vector2(s[28],s[29]),pose_alpha)
	c.actor_flash=s[32]
	c.muzzle.visible=c.actor_flash>0 and g.opt("Flash")
	if c.actor_flash<=0.:
		c.trace.hide()
		c.aim_dot.hide()
	c.frame_pose(pose,dt)
	var yaw=pose.y
	var side=Vector2(cos(yaw),-sin(yaw))
	# Always interpolate the root. Thin only distant limb animation on remote clients.
	var full_pose=poses.size()<10 or dt>.020 or alpha>=1. or c.slot%2==limb_phase or g.ads>.1 or c.actor_flash>0. or not c.climb_pose.is_empty() or c.actor.position.distance_squared_to(g.cam.position)<144.
	if full_pose:c.articulate(c.actor,c.anchor(),side,clampf(c.shift.length()/c.LEAN,0.,1.),0.,-1.,c.actor.basis.z*10.)
	c.rifle.rotation.x=s[30]
	c.rifle.rotation.y=s[31]

func actor_for(id):
	if id>0:return units[id].c if units.has(id) else null
	var index=-id-1
	return g.squad.units[index] if index>=0 and index<g.squad.units.size() else null

func sound_contact(id,kind):
	if not g.room.host or id<=0 or not units.has(id):return
	var u=units[id]
	var volume=g.squad.director.LOUD.get(kind,0)
	if volume>0:
		u.noise=volume
		u.noise_time=.48 if volume==2 else .32
	if volume==0:return
	var origin=u.eye()
	var radius=preload("res://tactics.gd").audible(g,kind,origin)
	for c in g.squad.units:
		if c.phase==c.Phase.DOWN:continue
		if g.squad.director.hear(c,kind,origin,radius):
			if kind=="shot":
				if c.can_see():c.evade()
				else:g.squad.banter.heard_gunfire(c)
			elif kind in ["out","rack"]:g.squad.banter.heard_reload(c)
			elif kind in ["step","sneak","sprint"] and c.sight_contact()==null and randf()<.12:
				g.squad.banter.enqueue(c,"heard",.24)

func emit_sound(id,sound,_gun=0,_target=0,_zone=-1):
	if forest and id>0 and sound in ["step","sneak"] and units.has(id) and units[id].base.z>=home_gate.z-10.:return
	sound_contact(id,sound)
	var msg=["cue",g.room.epoch,id,sound]
	if sound=="land":msg.append(_gun)
	g.room.broadcast(msg,sound in ["step","sprint","sneak"])
	if not g.room.server_only:receive_state(msg)

func sync_floor(peer):
	if forest:g.room.send(peer,["intel",g.room.epoch,forest.progress])
	var floor_state=g.casings
	g.room.send(peer,["floor",g.room.epoch,floor_state.now,floor_state.cells,floor_state.anchors])
	if forest:
		var broken=PackedInt32Array()
		for i in forest.trees.branches.size():
			if forest.trees.branches[i].broken:broken.append(i)
		g.room.send(peer,["trees_broken",g.room.epoch,broken])

func receive_state(p):
	match p[0]:
		"tree_fx":
			if forest and not g.room.host and p.size()==5 and p[2] is int and p[3] is Vector3 and p[3].is_finite() and p[4] is bool:
				forest.trees.effect(p[2],p[3],p[4])
		"trees_broken":
			if forest and not g.room.host and p.size()==3 and p[2] is PackedInt32Array:
				for id in p[2]:
					if id<0 or id>=forest.trees.branches.size():continue
					forest.trees.branches[id].broken=true
					forest.trees.branches[id].node.hide()
		"intel":
			if forest and not g.room.host and p.size()==3 and p[2] is int and p[2] in [0,1,2,3]:forest.apply(p[2])
		"drill":
			if practice:practice.apply(p)
		"visual_hit":receive_visual(p)
		"taunt":
			if p.size()==6 and p[2] is int and p[2]<0 and p[3] is String and p[4] is int and p[5] is Vector3:
				g.squad.banter.show_line(actor_for(p[2]),p[3],p[4],p[5])
		"loose":
			apply_loose(p)
			if p[3]<0:
				var actor=actor_for(p[3])
				if actor:
					var bit=1<<int(p[4])
					if p[2]:actor.fight.enemy.missing|=bit
					else:actor.fight.enemy.missing&=~bit
		"state":
			super.receive_state(p)
			if g.room.drill>=0 and me and me.body.hp>0 and watching:
				watching=false
				fly=false
			# A delayed frame must never resurrect a player after a reliable kill.
			for id in eliminated:
				if units.has(id):units[id].body.hp=0
		"bots":
			if p.size()!=6 or p[2]<=last_bots or not p[4] is Array or not p[5] is PackedInt32Array:return
			var count=p[4].size()
			if count<poses.size() or count!=p[5].size() or count>g.squad.cap:return
			if count!=poses.size() and not g.squad.growing:return
			for gate in p[5]:
				if gate<0 or gate>=g.course.doors.size():return
			for row in p[4]:
				if not row is PackedFloat32Array or row.size() not in [BOT_FIELDS,BOT_FIELDS+5]:return
			while poses.size()<count:add_remote_bot()
			var arrival=Time.get_ticks_msec()*.001
			for slot in count:
				var changed_gate=g.squad.units[slot].door!=p[5][slot]
				g.squad.units[slot].door=p[5][slot]
				var row: PackedFloat32Array=p[4][slot]
				var motion=bot_motion[slot]
				if (changed_gate or int(row[7])==g.squad.units[slot].Phase.DOWN
					or (int(row[7])==g.squad.units[slot].Phase.OPEN and row[8]<0.)):
					motion.clear()
				motion.push(p[2],Vector3(row[0],row[1],row[2]),arrival,row)
			if poll_probe!=null:poll_probe.append([p[2],Time.get_ticks_usec()])
			last_bots=p[2]
			g.squad.quota=count
			g.squad.progress=p[3]
			poses=p[4]
		"floor":
			g.casings.clear()
			g.casings.now=p[2]
			g.casings.cells=p[3]
			g.casings.anchors=p[4]
			g.casings.expires=g.casings.now
			g.casings.dirty=true
		"cue":
			var c=actor_for(p[2])
			if not c:return
			if p[2]==g.room.uid and p[3] in ["sprint","step","sneak"]:return
			var listener=g.cam if p[2]==g.room.uid else c.actor

			if p[3]=="land" and p.size()>4:preload("res://fall.gd").sound(listener,g.radio,clampi(p[4],0,2))
			else:g.radio.foley(listener,p[3],.92)
		"ballistic_visual","surface_visual","death_visual":super.receive_state(p)
		"blast":show_blast(p)
		"impact":
			last_hit={"source":p[2],"victim":p[3],"zone":p[4],"hp":p[5]}
			if p[3]>0 and p[5]==0 and units.has(p[3]):
				if g.room.drill<0:eliminated[p[3]]=true
				units[p[3]].body.hp=0
			if p[2]==g.room.uid:

				g.hit_mark=.14
				g.reticle.queue_redraw()


func attack(source,gun,origin,axis,melee,hand_index=-1):
	# Clients send a trigger, never a victim, pellet seed, firing origin or damage.
	var miss=[-1,INF]
	if not g.room.host or waiting or elapsed<0 or ended!="":return miss
	var shooter=actor_for(source)
	if not shooter or shooter.fight.enemy.hp<=0:return miss
	var seed_id=randi_range(1,2147483646) if not melee and gun==5 else -1
	var spread=g.gear.Attachments.SPREAD[units[source].parts.y] if units.has(source) else 1.
	var flight_id=6 if gun==0 and units.has(source) and units[source].wheel else gun
	var rays=g.gear.pattern(axis,seed_id,spread) if seed_id>0 else [axis]
	if not melee:
		g.bullets.fire(g,source,gun,origin,axis,rays,flight_id)
		var floor_pos=units[source].base if source>0 else Vector3(shooter.actor.position.x,shooter.floor_y,shooter.actor.position.z)
		var lengths=PackedFloat32Array()
		if seed_id>0 and not g.room.solo:
			for ray in rays:lengths.append(stop_distance(shooter,origin,ray,18.))
		var msg=["blast",g.room.epoch,source,gun,floor_pos,origin,axis,seed_id,lengths,spread,hand_index]
		g.room.broadcast(msg)
		show_blast(msg)
		sound_contact(source,"shot")
		return miss
	var victims=living()
	for c in g.squad.units:
		if c.fight.enemy.hp>0:victims.append(-c.slot-1)
	victims.erase(source)
	var nearest=shooter.blade.REACH
	var target=0
	var zone=-1
	for id in victims:
		var c=actor_for(id)
		var hit=c.fight.ray(c,false,origin,axis)
		if hit[1]<=nearest:
			target=id
			zone=hit[0]
			nearest=hit[1]
	if not target:return miss
	var back=axis.dot(actor_for(target).actor.global_basis.z)>.45
	damage(source,target,zone,gun,shooter.blade.power(zone,nearest,back),[origin+axis*nearest,axis],true)
	return [zone,nearest]

func damage(source,target,zone,gun,amount,contact=[],melee=false):
	var c=actor_for(target)
	var body=c.fight.enemy
	if body.hp<=0:return true
	var dealt=body.hurt(zone,gun,amount)
	if measure_server and target>0:body.hp=maxi(body.hp,1)
	confirm_visual(target,c,zone,-1 if melee else gun,dealt,amount,contact)
	if body.hp<=0:death_visual(source,target,c,dealt,contact,zone)
	if target<0:
		if body.hp<=0:
			c.set_phase(c.Phase.DOWN,1.68)
			c.begin_fall()
			c.marker.visible=false
			g.squad.down(c,false)
			if g.squad.units.size()<g.squad.quota:
				g.squad.add_unit()
				add_armband(g.squad.units.back(),TEAM_RED)
			if source>0:
				units[source].kills+=1
				scores[source][1]=units[source].kills
		else:
			if body.drop>0:c.fight.bot_reload=0.
			c.field.threat(c)
			g.squad.banter.struck(c)
			if not c.fight.recovering and (body.drop>0 or (c.skill>0 and body.hp<=58 and c.fight.backoff<=0 and not c.field.incoming)):
				c.fight.retreat(c)
	elif body.hp<=0:
		var location=units[target].eye()
		for bot in g.squad.units:
			if -bot.slot-1==source or (bot.opponent==units[target] and bot.tracking and not bot.blocked(bot.actor.position,location)):
				bot.post_down.observe_down(bot,location)
		units[target].keys=0
		units[target].trigger=false
		units[target].quick=false
		c.actor.visible=false
	if source>0 and target>0 and body.hp<=0 and g.room.drill>=0:
		units[source].kills+=1
	if source<0 and actor_for(source).tracking:actor_for(source).psyche.success(dealt)
	if source<0 and target>0:
		g.squad.banter.victim(actor_for(source),body.hp,target)
	var msg=["impact",g.room.epoch,source,target,zone,body.hp]
	g.room.broadcast(msg)
	receive_state(msg)
	return body.hp<=0

func stop_distance(c,origin,dir,limit):
	for box in c.segment_solids(origin,origin+dir*limit):
		var hit=box.intersects_segment(origin,origin+dir*limit)
		if hit!=null:limit=origin.distance_to(hit)
	if g.terrain:
		var slope=g.terrain.surface_hit(origin,origin+dir*limit,true)
		if not slope.is_empty():limit=origin.distance_to(slope[0])
	if dir.y<0 and (not g.terrain or not g.terrain.heightfield):limit=minf(limit,-origin.y/dir.y)
	return limit

func show_blast(p):
	var id=p[2]
	var c=actor_for(id)
	if g.room.server_only:
		if c:c.actor_flash=.065
		return
	g.casings.drop(p[4])
	if not c:return
	c.actor_flash=.065
	if id==g.room.uid:
		g.radio.note_noise("shot")
		if p.size()>10 and p[10] in [0,1]:
			g.radio.shot(0)
			g.gear.inspect_left=0.
			workshop.pistol_flash(p[10])
		else:g.shoot_fx()
		if p[3]==5 and g.opt("Recoil"):g.cam.rotation.x=minf(1.4,g.cam.rotation.x+.074)
	else:
		g.radio.shot(p[3],p[5])
		g.near_bullet(p[5],p[6],INF)
	if p[3]!=5:return
	latest_seed=p[7]
	pellet_dirs=g.gear.pattern(p[6],latest_seed,p[9] if p.size()>9 else 1.)
