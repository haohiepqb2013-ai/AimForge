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
var traces={}
var last_hit={}
var eliminated={}
const BOT_FIELDS=37
const TEAM_BLUE=Color("38c8ff")

func spawns(n):
	var out=[]
	for x in [0.,-1.2,1.2,-2.4,2.4]:
		var pos=home_gate+Vector3.RIGHT.rotated(Vector3.UP,g.cam.rotation.y)*x
		if not g.course.player_safe(pos,.42):continue
		out.append(pos)
		if out.size()==n:break
	return out

func mount():
	home_gate=g.base_pos
	super.mount()
	if ended!="":return
	for id in units:
		var nickname: String=g.room.members[id].name
		scores[id]=[nickname,0]
		mark_teammate(units[id].c,nickname)
	g.squad=preload("res://squad.gd").new(g)
	if g.room.host:
		g.squad.begin(g.DuelCourse.new(g,g.course,g.make_actor()))
	else:
		for slot in g.squad.quota:
			var c=g.DuelCourse.new(g,g.course,g.make_actor())
			c.door=g.squad.gate(c)
			c.actor.visible=false
			g.squad.units.append(c)
			poses.append(null)
	update_badge()

func mark_teammate(character,nickname: String):
	var markers=Node3D.new()
	markers.name="CoopInsignia"
	character.actor.add_child(markers)
	for arm in character.limbs:
		var band=g.mesh(arm[0],Vector3(0,-.065,0),Vector3(.22,.105,.23),TEAM_BLUE,false,true)
		band.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var backing=g.mesh(markers,Vector3(0,-.345,.277),Vector3(.53,.104,.022),TEAM_BLUE,false,true)
	backing.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var plate=g.mesh(markers,Vector3(0,-.345,.291),Vector3(.50,.079,.010),Color("102638"),false,true)
	plate.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rear=g.mesh(markers,Vector3(0,-.49,-.251),Vector3(.37,.07,.024),TEAM_BLUE,false,true)
	rear.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var label=Label3D.new()
	label.name="ChestName"
	label.position=Vector3(0,-.345,.299)
	label.text=nickname
	label.font=ThemeDB.fallback_font
	label.font_size=48
	var width=label.font.get_string_size(nickname,HORIZONTAL_ALIGNMENT_LEFT,-1,label.font_size).x
	label.pixel_size=minf(.0015,.46/maxf(width,1.))
	label.modulate=Color("f4fbff")
	label.outline_size=0
	label.double_sided=false
	label.no_depth_test=false
	markers.add_child(label)

func update_badge():
	g.squad.badge.text="Địch   %d / %d     •     AI Lv %d"%[g.squad.quota-g.squad.progress,g.squad.quota,g.room.level]

func depart(id):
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
	for u in units.values():
		if u.body.hp<=0:continue
		c.opponent=u
		if not c.can_see():continue
		var d=c.actor.position.distance_squared_to(c.sight_point)*(.74 if u==previous else 1.)
		if d<distance:
			distance=d
			best=u
	c.opponent=best
	if previous!=best:
		c.tracking=false
		c.locked_at=-1
		c.aim_set=false
		c.fight.burst_count=0
		c.next_sample=0
	if best:
		c.fight.player=best.body
		c.can_see()

func server(dt):
	if not report.is_empty():
		delay-=dt
		if delay<=0:g.room.complete(report)
		return
	super.server(dt)

func resolve_combat(dt):
	g.elapsed=elapsed
	for u in units.values():
		if u.body.hp>0:u.shoot([])
	g.squad.coordinate()
	for c in g.squad.units:
		if c.phase!=c.Phase.DOWN:choose_target(c)
		c.tick(dt)
		c.animate(dt)
	var win=g.squad.progress==g.squad.quota
	if not win and not living().is_empty():return
	ended="Qua ải" if win else "Thất bại"
	report={"won":win,"ms":maxi(1,roundi(elapsed*1000.)),"cleared":g.squad.progress,"scores":scores.duplicate(true)}
	delay=.75
	g.room.broadcast(frame())
	g.room.broadcast(bot_frame())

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
		for i in poses.size():
			if poses[i]!=null:replicate(g.squad.units[i],poses[i],dt)
	if helmet:helmet.tick(self,dt)
	for pair in traces.values():
		if pair[1]>0:
			pair[1]-=dt
			pair[0].visible=pair[1]>0
	update_badge()
	g.hud.text="CO-OP   /   %02d     •     %s     •     %d còn sống     •     Esc"%[g.room.stage_index+1,g.mission.stamp(maxi(0,int(elapsed*1000))),living().size()]

func send_snapshot():
	super.send_snapshot()
	if g.squad:g.room.broadcast(bot_frame(),true)

func bot_frame():
	var rows=[]
	for c in g.squad.units:
		var p=c.actor.position
		var r=c.actor.rotation
		var b=c.fight.enemy
		var flags=int(c.blade.drawn) | int(c.sprinting)<<1 | int(b.backup)<<2 | int(b.brace)<<3 | roundi(c.climb_weight*255.)<<4
		rows.append(PackedFloat32Array([p.x,p.y,p.z,r.x,r.y,r.z,c.floor_y,c.phase,c.age,c.fight.active_id,
			c.fight.active_scope,b.hp,b.buckle,b.drop,b.heal,b.flinch,b.clutch,c.fight.bot_reload,c.crouched,
			c.visual_jump,c.glide.remaining,c.blade.time,flags,c.load_pose,c.gait,c.moving_weight,
			c.last_step.x,c.last_step.y,c.shift.x,c.shift.y,c.rifle.rotation.x,c.rifle.rotation.y,
			c.actor_flash,c.doors[c.door].position.y,b.wrapped,c.door_progress,b.pack_visual(c.rig_mantle)]))
	return ["bots",g.room.epoch,host_tick,g.squad.progress,rows]

func replicate(c,s,dt):
	var alpha=1.-exp(-dt*32.) if c.actor.visible else 1.
	c.actor.visible=true
	c.doors[c.door].position.y=s[33]
	c.door_progress=s[35]
	var pos=Vector3(s[0],s[1],s[2])
	var phase=int(s[7])
	var b=c.fight.enemy
	b.hp=int(s[11])
	b.unpack_visual(int(s[36]))
	c.rig_mantle=bool(int(s[36])&(1<<17))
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
	c.phase=phase
	c.actor.position=c.actor.position.lerp(pos,alpha)
	c.actor.rotation=Vector3(s[3],lerp_angle(c.actor.rotation.y,s[4],alpha),s[5])
	c.floor_y=lerpf(c.floor_y,s[6],alpha)
	var flags=int(s[22])
	c.climb_weight=((flags>>4)&255)/255.
	b.backup=bool(flags&4)
	b.left=b.backup
	b.brace=bool(flags&8)
	b.wrapped=int(s[34])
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
	var yaw=c.actor.rotation.y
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
		if g.squad.director.hear(c,kind,u.eye()) and kind=="shot" and c.can_see():c.evade()

func emit_sound(id,sound,_gun=0,_target=0,_zone=-1):
	sound_contact(id,sound)
	var msg=["cue",g.room.epoch,id,sound]
	if sound=="land":msg.append(_gun)
	g.room.broadcast(msg,sound in ["step","sprint","sneak"])
	receive_state(msg)

func sync_floor(peer):
	var floor_state=g.casings
	g.room.send(peer,["floor",g.room.epoch,floor_state.now,floor_state.cells,floor_state.anchors])

func receive_state(p):
	match p[0]:
		"visual_hit":receive_visual(p)
		"state":
			super.receive_state(p)
			# A delayed frame must never resurrect a player after a reliable kill.
			for id in eliminated:
				if units.has(id):units[id].body.hp=0
		"bots":
			if p[2]<=last_bots or p[4].size()!=poses.size():return
			for row in p[4]:
				if not row is PackedFloat32Array or row.size()!=BOT_FIELDS:return
			last_bots=p[2]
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
		"blast":show_blast(p)
		"impact":
			last_hit={"source":p[2],"victim":p[3],"zone":p[4],"hp":p[5]}
			if p[3]>0 and p[5]==0 and units.has(p[3]):
				eliminated[p[3]]=true
				units[p[3]].body.hp=0
			if p[2]==g.room.uid:
				g.radio.play("confirm" if p[5]==0 else ("head" if p[4]==0 else "hit"))
				g.hit_mark=.14
				g.reticle.queue_redraw()
			if p[3]==g.room.uid:g.radio.play("hurt")

func attack(source,gun,origin,axis,melee):
	# Clients send a trigger, never a victim, pellet seed, firing origin or damage.
	var miss=[-1,INF]
	if not g.room.host or waiting or elapsed<0 or ended!="":return miss
	var shooter=actor_for(source)
	if not shooter or shooter.fight.enemy.hp<=0:return miss
	var seed_id=randi_range(1,2147483646) if not melee and gun==5 else -1
	var rays=g.gear.pattern(axis,seed_id) if seed_id>0 else [axis]
	var victims=[]
	if source>0:
		for c in g.squad.units:
			if c.fight.enemy.hp>0:victims.append(-c.slot-1)
	else:victims=living()
	var hits={}
	var contacts={}
	var ranges=PackedFloat32Array()
	var nearest=INF
	var first=-1
	for ray in rays:
		var dist=INF
		var target=0
		var zone=-1
		for id in victims:
			var c=actor_for(id)
			var hit=c.fight.ray(c,false,origin,ray)
			if hit[1]<dist:
				dist=hit[1]
				zone=hit[0]
				target=id
		if seed_id>0:ranges.append(stop_distance(shooter,origin,ray,minf(18.,dist)))
		if not target or (melee and dist>shooter.blade.REACH):continue
		if dist<nearest:
			nearest=dist
			first=zone
		var amount=g.gear.pellet(zone,dist) if seed_id>0 else 0
		if melee:
			var back=ray.dot(actor_for(target).actor.global_basis.z)>.45
			amount=shooter.blade.power(zone,dist,back)
		if not hits.has(target):
			hits[target]={}
			contacts[target]={}
		contacts[target][zone]=[origin+ray*dist,ray]
		hits[target][zone]=hits[target].get(zone,0)+amount
	if not melee:
		var floor_pos=units[source].base if source>0 else Vector3(shooter.actor.position.x,shooter.floor_y,shooter.actor.position.z)
		var msg=["blast",g.room.epoch,source,gun,floor_pos,origin,axis,seed_id,ranges]
		g.room.broadcast(msg)
		show_blast(msg)
		sound_contact(source,"shot")
	for target in hits:
		for zone in [4,5,2,3,1,0]:
			if not hits[target].has(zone):continue
			if damage(source,target,zone,gun,hits[target][zone],contacts[target][zone],melee):break
	return [first,nearest]

func damage(source,target,zone,gun,amount,contact=[],melee=false):
	var c=actor_for(target)
	var body=c.fight.enemy
	if body.hp<=0:return true
	var dealt=body.hurt(zone,gun,amount)
	confirm_visual(target,c,zone,-1 if melee else gun,dealt,amount,contact)
	if target<0:
		if body.hp<=0:
			c.set_phase(c.Phase.DOWN,1.68)
			c.begin_fall()
			c.marker.visible=false
			g.squad.progress+=1
			units[source].kills+=1
			scores[source][1]=units[source].kills
		else:
			if body.drop>0:c.fight.bot_reload=0.
			c.field.threat(c)
			if not c.fight.recovering and (body.drop>0 or (c.skill>0 and body.hp<=58 and c.fight.backoff<=0 and not c.field.incoming)):
				c.fight.retreat(c)
	elif body.hp<=0:
		units[target].keys=0
		units[target].trigger=false
		units[target].quick=false
		c.actor.visible=false
	var msg=["impact",g.room.epoch,source,target,zone,body.hp]
	g.room.broadcast(msg)
	receive_state(msg)
	return body.hp<=0

func stop_distance(c,origin,dir,limit):
	for box in c.solids:
		var hit=box.intersects_segment(origin,origin+dir*limit)
		if hit!=null:limit=origin.distance_to(hit)
	if g.terrain:
		var slope=g.terrain.surface_hit(origin,origin+dir*limit)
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
		g.shoot_fx()
		if p[3]==5 and g.opt("Recoil"):g.cam.rotation.x=minf(1.4,g.cam.rotation.x+.074)
	else:g.radio.shot(p[3],p[5])
	if p[3]!=5:return
	latest_seed=p[7]
	pellet_dirs=g.gear.pattern(p[6],latest_seed)
	if not g.opt("Flash"):return
	if not traces.has(id):
		var node=MultiMeshInstance3D.new()
		var batch=MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.mesh=BoxMesh.new()
		var mat=StandardMaterial3D.new()
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color=Color("ffc983")
		batch.mesh.material=mat
		batch.instance_count=pellet_dirs.size()
		node.multimesh=batch
		g.arena.add_child(node)
		traces[id]=[node,0.]
	var trail=traces[id]
	trail[0].visible=true
	trail[1]=.075
	for i in pellet_dirs.size():
		var dir=pellet_dirs[i]
		var length=p[8][i]
		var start=minf(length,.65)
		var basis=Basis(Quaternion(Vector3.BACK,dir)) * Basis.from_scale(Vector3(.008,.008,maxf(.001,length-start)))
		trail[0].multimesh.set_instance_transform(i,Transform3D(basis,p[5]+dir*(length+start)*.5))
