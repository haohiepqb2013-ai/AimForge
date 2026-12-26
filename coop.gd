extends "res://net_match.gd"
# Positive IDs are network players. Negative IDs are -(bot slot + 1).
# The host is the only simulator. Clients own presentation and local aim.
var helmet
var home_gate
var scores={}
var report={}
var last_bots=-1
var poses=[]
var latest_seed=-1
var pellet_dirs=[]
var last_hit={}
var eliminated={}
var forest
var schedule_field_bots=false
var next_coordination=0.
var next_forest_hud=0.
var bot_schedule={}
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
	update_badge()

func add_remote_bot():
	var c=g.DuelCourse.new(g,g.course,g.make_actor())
	c.door=g.squad.gate(c)
	c.actor.hide()
	g.squad.units.append(c)
	poses.append(null)
	if received:add_armband(c,TEAM_RED)

func update_badge():
	g.squad.badge.text="Địch   %d / %d     •     AI Lv %d"%[g.squad.quota-g.squad.progress,g.squad.quota,g.room.level]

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
	if forest and forest.split:
		for rival in forest.rivals:
			if rival.c.psyche.team!=c.psyche.team:candidates.append(rival)
	for u in candidates:
		if u.body.hp<=0:continue
		c.opponent=u
		var contact=c.sight_contact()
		if contact==null:continue
		var d=c.actor.position.distance_squared_to(contact)*(.74 if u==previous else 1.)
		if d<distance:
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
		bot_schedule[bot.slot]={"next":elapsed+(bot.slot%5)*.009,"age":0.}
	var schedule=bot_schedule[bot.slot]
	schedule.age+=dt
	if elapsed<schedule.next:return
	target_step(bot)
	var step=schedule.age
	schedule.age=0.
	schedule.next=maxf(schedule.next+1./24.,elapsed)
	bot.tick_scheduled(step)
	bot.animate(step)

func target_step(bot):
	if bot.phase in [bot.Phase.DOWN,bot.Phase.OPEN]:return
	const INTERVAL := .125
	if bot.next_target_scan<0.:
		bot.next_target_scan=elapsed+(bot.slot%5)*INTERVAL/5.
	if elapsed<bot.next_target_scan and (not bot.opponent or bot.opponent.body.hp>0):return
	bot.next_target_scan=maxf(bot.next_target_scan+INTERVAL,elapsed+.001)
	choose_target(bot)

func resolve_combat(dt):
	g.elapsed=elapsed
	for u in units.values():
		if u.body.hp>0:u.shoot([])
	if forest:
		forest.collect()
		forest.politics()
	if (not forest and not schedule_field_bots) or elapsed>=next_coordination:
		g.squad.coordinate()
		next_coordination=elapsed+.1
	g.squad.banter.tick(dt,true)
	for c in g.squad.units:
		if forest or schedule_field_bots:
			field_bot_step(c,dt)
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
	if not g.room.game or not received or not g.squad:return
	if not g.room.host:
		g.squad.banter.tick(dt,false)
		for i in poses.size():
			if poses[i]!=null:replicate(g.squad.units[i],poses[i],dt)
	if helmet:helmet.tick(self,dt)
	if forest:
		forest.trees.tick(dt,elapsed)
		forest.grass.tick(self,dt,forest.trees.wind)
	if g.room.drill>=0:
		var progress=practice.score_text(me.id) if practice and me else ("%d hạ gục"%me.kills if me else "Quan sát")
		g.squad.badge.text="%d người tập • Đồng đội có thể trúng đạn"%units.size()
		g.hud.text="%s   •   %02d s   •   %s"%[g.room.DRILLS[g.room.drill],ceili(g.clock),progress]
		if g.squad.growing:
			g.squad.badge.text+="  •  Đợt %d, đã hạ %d"%[g.squad.quota,g.squad.progress]
		if me and me.body.hp<=0 and ended=="":g.cue.text="Đang chờ hồi sinh…"
		return
	if forest:
		if elapsed>=next_forest_hud or (g.room.solo and g.hud.text.is_empty()):
			next_forest_hud=elapsed+.1
			update_badge()
			var title=forest.status()+"  •  "+g.mission.stamp(maxi(0,int(elapsed*1000)))
			if not g.room.solo or g.hud.text!=title:g.hud.text=title
		return
	update_badge()
	g.hud.text="%s   /   %02d     •     %s     •     %d còn sống     •     Esc"%["NHIỆM VỤ" if g.room.solo else "CO-OP",g.room.stage_index+1,g.mission.stamp(maxi(0,int(elapsed*1000))),living().size()]


func send_snapshot():
	super.send_snapshot()
	if g.squad:g.room.broadcast(bot_frame(),true)
	if practice:g.room.broadcast(practice.frame(),true)

func bot_frame():
	var rows=[]
	for c in g.squad.units:
		var p=c.actor.position
		var r=c.base_pose_rotation
		var b=c.fight.enemy
		var flags=(c.psyche.team<<22) | int(c.blade.drawn) | int(c.sprinting)<<1 | int(b.backup)<<2 | int(b.brace)<<3 | roundi(c.climb_weight*255.)<<4
		flags|=int(b.unarmed())<<12 | roundi(c.prone_pose.weight*255.)<<13 | int(b.field_dressing)<<21
		rows.append(PackedFloat32Array([p.x,p.y,p.z,r.x,r.y,r.z,c.floor_y,c.phase,c.age,c.fight.active_id,
			c.fight.active_scope,b.hp,b.buckle,b.drop,b.heal,b.flinch,b.clutch,c.fight.bot_reload,c.crouched,
			c.visual_jump,c.glide.remaining,c.blade.time,flags,c.load_pose,c.gait,c.moving_weight,
			c.last_step.x,c.last_step.y,c.shift.x,c.shift.y,c.rifle.rotation.x,c.rifle.rotation.y,
			c.actor_flash,c.doors[c.door].position.y,b.wrapped | b.treatment_zone<<3,c.door_progress,b.pack_visual(c.rig_mantle)])+c.climb_pose)
	var gates=PackedInt32Array()
	for c in g.squad.units:gates.append(c.door)
	return ["bots",g.room.epoch,host_tick,g.squad.progress,rows,gates]

func replicate(c,s,dt):
	c.taunt_pose=maxf(0.,c.taunt_pose-dt)
	c.mercy_pose=maxf(0.,c.mercy_pose-dt)
	var alpha=1.-exp(-dt*32.) if c.actor.visible else 1.
	var waiting_at_gate=int(s[7])==c.Phase.OPEN and s[8]<0.
	c.actor.visible=not waiting_at_gate
	if not waiting_at_gate:c.doors[c.door].position.y=s[33]
	c.door_progress=s[35]
	if waiting_at_gate:return
	var pos=Vector3(s[0],s[1],s[2])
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
	c.actor.position=c.actor.position.lerp(pos,alpha)
	var pose=Vector3(s[3],lerp_angle(c.base_pose_rotation.y,s[4],alpha),s[5])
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
	c.crouched=s[18]
	c.visual_jump=s[19]
	c.glide.remaining=s[20]
	c.update_bot_slide_pose(dt)
	c.blade.time=s[21]
	c.blade.drawn=bool(flags&1)
	c.sprinting=bool(flags&2)
	c.load_pose=s[23]
	c.gait=s[24]
	c.moving_weight=s[25]
	c.last_step=Vector2(s[26],s[27])
	c.shift=Vector2(s[28],s[29])
	c.actor_flash=s[32]
	c.muzzle.visible=c.actor_flash>0 and g.opt("Flash")
	if c.actor_flash<=0.:
		c.trace.hide()
		c.aim_dot.hide()
	c.frame_pose(pose,dt)
	var yaw=pose.y
	var side=Vector2(cos(yaw),-sin(yaw))
	c.articulate(c.actor,c.anchor(),side,clampf(c.shift.length()/c.LEAN,0.,1.),0.,-1.,c.actor.basis.z*10.)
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
	for c in g.squad.units:
		if c.phase==c.Phase.DOWN:continue
		if g.squad.director.hear(c,kind,u.eye()):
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
	receive_state(msg)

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
			for slot in count:g.squad.units[slot].door=p[5][slot]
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
		if seed_id>0:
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
	for box in c.solids:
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
