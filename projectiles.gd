extends RefCounted
const Recorder=preload("res://frame_recorder.gd")
const F=preload("res://flight.gd")
var rounds=[]
var previous={}
static var use_bounds=not OS.get_cmdline_user_args().has("--legacy-capsules")
static var verify_bounds=OS.is_debug_build() and OS.get_cmdline_user_args().has("--verify-capsules")

# Bound the same translated capsules used by segment(), including the start
# of the tick. An old pose may have different limb orientations.
static func swept_box(parts:Array,old:Array)->AABB:
	if parts.is_empty():return AABB()
	var box:=AABB(parts[0][1],Vector3.ZERO)
	var radius=0.
	for i in parts.size():
		var p:Array=parts[i]
		box=box.expand(p[1]).expand(p[2])
		radius=maxf(radius,p[3])
		if i<old.size() and old[i][0]==p[0]:
			var delta:Vector3=(p[1]+p[2]-old[i][1]-old[i][2])*.5
			if delta.length_squared()<=4.:
				box=box.expand(p[1]-delta).expand(p[2]-delta)
	return box.grow(radius+.001)
var indicator
var visuals
const Effects=preload("res://ballistic_visuals.gd")

# Deterministic gusts use the match clock on both peers. Wind is sampled at launch.
static func wind(t:float)->Vector3:
	return Vector3(4.8*cos(t*.094)+1.2*sin(t*.61),0,3.4*sin(.13*t+.52))

func hud(g):
	if not is_instance_valid(indicator):
		indicator=g.label("",485,494,15,g.accent)
		indicator.size.x=310
		indicator.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		indicator.add_theme_constant_override("outline_size",4)
	indicator.visible=g.ads>.87 and g.active_weapon in [3,4] and g.weapon.visible
	if indicator.visible:
		var across=wind(g.elapsed).dot(g.cam.global_basis.x)
		indicator.text="Gió ngang  %s  %.1f m/s    •    Tâm %d m"%["→" if across>=0 else "←",absf(across),F.ZERO[g.active_weapon]]

func setup_visuals(g):
	if g.room and g.room.server_only:
		visuals=null
		return
	visuals=Effects.new()
	visuals.setup(g.arena)

func paint_shot(g,origin,direction,id,air):
	if visuals:visuals.shot(origin,direction,id,air)

func paint_impact(g,point,normal,tag):
	if visuals and g.visual("Decals"):visuals.impact(point,normal,tag)

func fire(g,source,gun,o,axis,rays,variant=-1):
	Recorder.event(0)
	var group={"count":rays.size(),"hit":false,"axis":axis}
	var limit=g.custom.bounds.size.length()+8. if g.custom else 100.
	var flight_id=gun if variant<0 else variant
	var air=wind(g.elapsed)
	var visible_rays=PackedVector3Array(rays)
	for ray in visible_rays:paint_shot(g,o,ray,flight_id,air)
	if g.online():
		g.room.broadcast(["ballistic_visual",g.room.epoch,o,visible_rays,flight_id,air])
	for ray in rays:
		rounds.append({"source":source,"gun":gun,"id":flight_id,"o":o,"axis":ray,"wind":air,"age":0.,"d":0.,"limit":limit,"group":group})

static func segment(parts:Array,old:Array,a:Vector3,b:Vector3,t0:float,t1:float):
	var best=INF
	var zone=-1
	for i in parts.size():
		var p:Array=parts[i]
		var delta:=Vector3.ZERO
		if i<old.size() and old[i][0]==p[0]:
			delta=(p[1]+p[2]-old[i][1]-old[i][2])*.5
			if delta.length_squared()>4.:delta=Vector3.ZERO
		var start:=a+delta*(1.-t0)
		var finish:=b+delta*(1.-t1)
		var path:=finish-start
		# Both segment and capsule are now in the same moving frame.
		var lo:Vector3=p[1]
		var hi:Vector3=p[2]
		var radius:float=p[3]+.001
		if minf(start.y,finish.y)>maxf(lo.y,hi.y)+radius or maxf(start.y,finish.y)<minf(lo.y,hi.y)-radius:continue
		var length:=path.length()
		if length<.000001:continue
		var dist=preload("res://combat.gd").capsule(start,path/length,lo,hi,p[3])
		if dist<=length and dist/length<best:
			best=dist/length
			zone=p[0]
	return [zone,best]

func tick(g,dt):
	var sample_started=Recorder.clock()
	recorded_tick(g, dt)
	Recorder.finish_part(4,sample_started)

func recorded_tick(g,dt):
	if not (g.room and g.room.server_only):hud(g)
	if visuals:visuals.tick(dt,g.course)
	if dt<=0 or (g.online() and not g.room.host):return
	if rounds.is_empty():
		previous.clear()
		return
	var actors={}
	var match_game=g.room.game if g.online() else null
	if match_game:
		for u in match_game.units.values():
			if u.body.hp>0:actors[u.id]=u.c
	if not match_game or g.room.coop:
		for c in g.squad.units:
			if c.phase==c.Phase.DOWN or (c.phase==c.Phase.OPEN and c.door_progress<=.62):continue
			actors[-c.slot-1]=c
	if not match_game:actors[0]=g.course
	var current={}
	var bounds={}
	for id in actors:
		var c=actors[id]
		current[id]=c.fight.volumes(c,id==0)
		if use_bounds:bounds[id]=swept_box(current[id],previous.get(id,[]))
	var pending=rounds
	rounds=[]
	for r in pending:
		if match_game and r.source>0 and not match_game.units.has(r.source):continue
		if advance(g,match_game,actors,current,r,dt,bounds):
			r.group.count-=1
			if r.group.count==0 and r.source>=0 and (not match_game or g.room.coop):
				g.squad.banter.shot(r.source,r.o,r.group.hit)
				if not match_game and not r.group.hit:
					r.group.owner.feedback="Trượt"
					r.group.owner.alert=.24
					if g.review and g.review.active:g.review.shot(r.group.owner,-1,r.d)
		else:rounds.append(r)
	previous=current

func advance(g,m,actors,current,r,dt,bounds={}):
	var age=r.age
	r.age+=dt
	var end=minf(r.limit,F.distance_at(r.id,r.age))
	var a=F.point(r.o,r.axis,r.id,r.d,r.wind)
	var t0=0.
	var checker=actors.get(r.source,g.course)
	while r.d<end:
		var d=minf(end,r.d+F.STEP)
		var b=F.point(r.o,r.axis,r.id,d,r.wind)
		var t1=clampf((F.seconds(r.id,d)-age)/dt,t0,1.)
		var first=1.
		var victim=null
		var zone=-1
		var sweep:=AABB(a,Vector3.ZERO).expand(b)
		for key in current:
			if key==r.source or (not m and r.source<0 and key<0):continue
			if not bounds.is_empty() and (not sweep.intersects(bounds[key]) or bounds[key].intersects_segment(a,b)==null):
				if verify_bounds:assert(segment(current[key],previous.get(key,[]),a,b,t0,t1)[0]<0)
				continue
			if key!=0 and actors[key].fight.enemy.hp<=0:continue
			var hit=segment(current[key],previous.get(key,[]),a,b,t0,t1)
			if hit[0]>=0 and hit[1]<=first:
				first=hit[1]
				victim=key
				zone=hit[0]
		var p=a.lerp(b,first)
		if m and g.room.coop and m.forest:
			m.forest.tree_impact(checker,a,p,r.group)
		if m and g.room.coop and m.practice and r.source>0:
			var mark=m.practice.ray(checker,a,(b-a).normalized(),a.distance_to(p))
			if mark[0]>=0:
				if not r.group.hit:m.practice.hit(r.source,mark[0])
				r.group.hit=true
				return true
		if checker.blocked(a,p):
			var surface=checker.surface_contact(a,p)
			if not surface.is_empty():
				var tag=surface[2] if surface.size()>2 else "concrete"
				paint_impact(g,surface[0],surface[1],tag)
				if m:g.room.broadcast(["surface_visual",g.room.epoch,surface[0],surface[1],tag])
			if not m and r.source==0:checker.impact(r.o,r.axis,r.gun,r.wind,r.d,d)
			return true
		if r.source>=0 and (not m or g.room.coop):
			for key in actors:
				if key>=0 or key==victim or r.group.has(key):continue
				var bot=actors[key]
				var chest=bot.actor.position-Vector3.UP*.3
				var near=Geometry3D.get_closest_point_to_segment(chest,a,p)
				if near.distance_squared_to(chest)<1.21 and not bot.blocked(near,chest):
					r.group[key]=true
					bot.ear_shock=maxf(bot.ear_shock,.76)
					if not m:bot.field.threat(bot,-r.axis)
		if victim!=null:
			Recorder.event(1)
			var depth=lerpf(r.d,d,first)
			var contact=[p,(b-a).normalized()]
			var amount=g.gear.pellet(zone,depth) if r.gun==5 else 0
			r.group.hit=true
			if m:
				if g.room.coop:m.damage(r.source,victim,zone,r.gun,amount,contact)
				else:
					var u=m.units[victim]
					var dealt=u.body.hurt(zone,r.gun,amount)
					m.confirm_visual(victim,u.c,zone,r.gun,dealt,amount,contact)
					if u.body.hp<=0:
						m.units[r.source].kills+=1
						m.death_visual(r.source,victim,u.c,dealt,contact,zone)
					var msg=["confirmed",g.room.epoch,r.source]
					g.room.broadcast(msg)
					m.receive_state(msg)
			else:
				var c=actors[victim] if victim!=0 else g.squad.units[-r.source-1]
				c.projectile_hit(victim==0,zone,depth,amount,contact,r)
			return true
		a=b
		t0=t1
		r.d=d
	return r.d>=r.limit
