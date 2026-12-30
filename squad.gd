extends RefCounted
# One session clock, one shared player, independent AI, gates and ray samples.
const MAX_UNITS=10
const MAX_MISSION_UNITS=15
var g
var units=[]
var director=preload("res://tactics.gd").new()
var cap=MAX_UNITS
var enemy_gates=range(5)
var quota=0
var progress=0
var growing=false
var loss_timer=0.
var banter
var talker:
	get: return -1 if banter.pending.is_empty() else banter.pending.slot
var taunt_wait:
	get: return 0. if banter.pending.is_empty() else maxf(0.,banter.pending.when-banter.clock)
var next_joke:
	get: return banter.per_bot

func queue_taunt(c):
	return banter.enqueue(c,"miss",randf_range(.6,1.2))

func cancel_taunt(c):
	banter.cancel(c)

func joke_tick(dt):
	banter.tick(dt,true)

var focus_delay=0.
var selected
var linger=0.

func _init(game):
	g=game
	banter=preload("res://bot_taunts.gd").new(g)
	if g.custom:enemy_gates=g.custom.opposing_gates()
	cap=(MAX_MISSION_UNITS if g.mission.active or (g.online() and g.room.coop and g.room.drill<0) else MAX_UNITS) if not enemy_gates.is_empty() else 0
	quota=clampi(int(g.opt("Bots")),1,cap)
	growing=bool(g.opt("Waves"))

func assign_rescue():
	for unit in units:
		unit.rescue_target=null
		unit.being_dragged=false
	for patient in units:
		if patient.phase in [patient.Phase.OPEN,patient.Phase.DOWN]:continue
		var urgent=patient.fight.enemy.hp<=55
		var drag=patient.fight.enemy.unarmed() and not patient.blocked(patient.known,patient.actor.position)
		if patient.fight.enemy.heal>0. or (not urgent and not drag):continue
		var escort=null
		var nearest=8.
		for ally in units:
			if ally.psyche.team!=patient.psyche.team or ally==patient or ally.phase in [ally.Phase.OPEN,ally.Phase.DOWN] or ally.rescue_target:continue
			if not ally.fight.enemy.can_attack() or ally.fight.enemy.disabled_legs():continue
			if not drag and (ally.tracking or ally.fight.enemy.meds<=0):continue
			if absf(ally.floor_y-patient.floor_y)>.38:continue
			var distance=ally.anchor().distance_to(patient.anchor())
			if distance<nearest:
				nearest=distance
				escort=ally
		if escort:
			escort.rescue_target=patient
			patient.being_dragged=drag and nearest<1.35 and not escort.blocked(escort.actor.position,patient.actor.position)

func coordinate():
	assign_rescue()
	var ids=[]
	for unit in units:
		if unit.phase!=unit.Phase.DOWN:ids.append(unit.slot)
	director.assign(ids,director.opponents)
	# Coordinate roles only. Never exchange enemy coordinates.
	var ready=[]
	for c in units:
		c.field.role=c.field.NORMAL
		if c.psyche.team==0 and c.skill==4 and c.phase not in [c.Phase.OPEN,c.Phase.DOWN] and not c.fight.recovering and c.fight.enemy.hp>40:
			ready.append(c)
	if ready.size()>1:
		for i in ready.size():
			var c=ready[i]
			c.field.role=c.field.DECOY if i==0 else c.field.FLANK

func noise(kind,origin,source=null):
	if not g.playing or g.elapsed<0:return
	if g.mission.active and source==null and director.LOUD.get(kind,0)==2:
		g.mission.loud+=1
	var radius=preload("res://tactics.gd").audible(g,kind,origin)
	for c in units:
		if source!=null:
			# A friendly footfall can turn a head, never create a player contact.
			if c.actor!=source:director.friendly_cue(c,kind,origin,radius)
			continue
		if director.hear(c,kind,origin,radius):
			if kind=="shot":
				if c.can_see():c.evade()
				else:banter.heard_gunfire(c)
			elif kind in ["out","rack"]:banter.heard_reload(c)
			elif kind in ["step","sneak","sprint"] and c.sight_contact()==null and randf()<.12:
				banter.enqueue(c,"heard",.24)

var soft_nav
func build_soft_nav(c):
	if g.terrain:return # The shared layered graph already contains the ramps.
	# One shared grid per squad. Never mutate the map's navigation or the Online grid.
	var theme=g.custom.theme if g.custom else g.current_map
	var zones=g.custom.surfaces if g.custom else []
	if c.skill<3 or (theme not in [1,4] and zones.is_empty()):return
	soft_nav=AStarGrid2D.new()
	var area=c.nav.region
	soft_nav.region=area
	soft_nav.cell_size=c.nav.cell_size
	soft_nav.diagonal_mode=c.nav.diagonal_mode
	soft_nav.default_compute_heuristic=c.nav.default_compute_heuristic
	soft_nav.default_estimate_heuristic=c.nav.default_estimate_heuristic
	soft_nav.update()
	for box in c.solids:
		var lo=Vector2i(((c.pos2(box.position)-Vector2.ONE*.54)*2.).ceil())
		var hi=Vector2i(((c.pos2(box.end)+Vector2.ONE*.54)*2.).floor())
		var rect=Rect2i(lo,hi-lo+Vector2i.ONE).intersection(area)
		if rect.has_area():soft_nav.fill_solid_region(rect,true)
	var hard=area
	if theme in [1,4]:hard=area.intersection(Rect2i(-8,area.position.y,17,area.size.y))
	if hard.has_area():soft_nav.fill_weight_scale_region(hard,1.55)
	for i in range(zones.size()-1,-1,-1):
		var zone=zones[i]
		var start=Vector2i((zone[0].position*2.).ceil())
		var end=Vector2i((zone[0].end*2.).ceil())
		var patch=Rect2i(start,end-start).intersection(area)
		if patch.has_area():soft_nav.fill_weight_scale_region(patch,1. if zone[1]=="grass" else 1.55)

func begin(lead=null):
	var first=lead if lead else g.course
	build_soft_nav(first)
	director.assign(range(quota),[0])
	units.append(first)
	first.enter()
	while units.size()<quota:add_unit()
	if not lead:focus(units[0])

# One long-range shooter may secure the highest reachable platform on entry.
# This decision only uses the authored geometry and the team's equipment.
func secure_deck(c):
	if not g.terrain or c.memory>0 or not g.mission.active:return false
	for ally in units:
		if ally.fight.active_id in [3,4]:
			if ally!=c:return false
			break
	if c.fight.active_id not in [3,4]:return false
	var post=Vector3.ZERO
	for deck in g.custom.doc.get("platforms",[]):
		if deck.y<=maxf(1.,post.y):continue
		var point=Vector3(deck.x,deck.y,deck.z)
		var id=g.terrain.nearest(point)
		if id>=0 and absf(g.terrain.graph.get_point_position(id).y-deck.y)<.05:post=point
	if post.y==0.:return false
	c.plan(c.pos2(post),post.y)
	if c.route.is_empty():return false
	c.set_phase(c.Phase.CLOSE)
	return true

func gate(c):
	if g.mission.active:return enemy_gates[g.mission.gate(c.slot)]
	var free=enemy_gates.duplicate()
	for other in units:
		if other!=c:free.erase(other.door)
	if free.is_empty():return enemy_gates[c.slot%enemy_gates.size()]
	if free.size()>1:free.erase(c.previous_gate)
	return free.pick_random()

func gate_wait(c) -> float:
	var delay=0.
	for other in units:
		if other==c or other.door!=c.door or other.phase!=other.Phase.OPEN:continue
		delay=maxf(delay,other.limit-other.age+.26)
	return delay

func add_unit():
	var lead=units[0]
	var node=g.make_actor()
	var c=g.DuelCourse.new(g,lead,node)
	units.append(c)
	for key in ["player","rounds","total_damage","tint"]:
		c.fight.set(key,lead.fight.get(key))
	c.enter()

func focus(c):
	g.course=c
	g.bot=c.actor
	g.actor_joints=c.joints
	g.seen=c.seen_at

func single():
	return quota==1 and not growing

func down(c,human):
	if human:
		for unit in units:
			if unit==c or (unit.tracking and unit.sight_point.distance_to(g.cam.position)<1.1 and not unit.blocked(unit.actor.position,g.cam.position)):
				unit.post_down.observe_down(unit,g.cam.position)
		loss_timer=1.68
		banter.streaks.erase(0)
		if not c.fight.player.fell:banter.victim(c,0)
		focus(c)
		return
	progress+=1
	if growing and progress>=quota and quota<cap:
		progress=0
		quota+=1

func pick(firing=false):
	var chosen=null
	var best=INF
	var origin=g.cam.position
	var dir=g.fire_dir if firing else -g.cam.global_basis.z
	for c in units:
		if c.phase==c.Phase.DOWN:continue
		var d=c.actor.position-origin
		var surface=INF
		if dir.dot(d)>-1. and (firing or d.cross(dir).length_squared()<4.):
			surface=c.fight.bullet(c,false,origin,dir,g.active_weapon)[1] if firing else c.fight.ray(c,false,origin,dir)[1]
		# A direct hit always wins, then prioritize visible close threats near the crosshair.
		var score=surface
		if surface==INF:
			score=10000.+d.length()+(1.-dir.dot(d.normalized()))*24.
			var preferred=not firing and c==selected and linger>0.
			if score-(140. if preferred else 0.)>=best:continue
			if not c.visible_to_player():score+=60.
		if not firing and surface==INF and c==selected and linger>0.:score-=140.
		if score<best:
			best=score
			chosen=c
	return chosen

func trigger():
	if g.climb:return
	if units[0].fight.player.hp<=0:return
	g.fire_dir=g.shot_direction()
	var c=pick(true)
	if not c:return
	focus(c)
	var before=g.shots
	c.trigger()
	if g.shots==before:return
	if c.fight.player.hp<=0:return
	noise("shot",g.cam.position)
	
	selected=c
	linger=.55
	

# Local fly-by, bounded by the first victim and by cover. Expose only a bearing.
func check_pass(origin,dir,stop,hit_surface=false):
	for unit in units:
		if unit.phase in [unit.Phase.DOWN,unit.Phase.OPEN]:continue
		var chest=unit.actor.position-Vector3.UP*.3
		var t=(chest-origin).dot(dir)
		if t<=0:continue
		if hit_surface:
			# Sample just before impact. Never propagate a cue through the struck wall.
			var impact=g.Flight.point(origin,dir,g.active_weapon,stop-.015)
			if impact.distance_squared_to(unit.actor.position-Vector3.UP*.7)<1.96 and not unit.blocked(impact,chest):
				unit.ear_shock=maxf(unit.ear_shock,.56)
				unit.field.threat(unit,impact-chest)
				continue
		if t>=stop:continue
		var closest=g.Flight.point(origin,dir,g.active_weapon,t)
		if closest.distance_squared_to(chest)>1.21:continue
		if unit.blocked(origin,closest) or unit.blocked(closest,chest):continue
		unit.ear_shock=maxf(unit.ear_shock,.76)
		unit.field.threat(unit,-dir)

func tick(dt):
	joke_tick(dt)
	var lead=units[0].fight
	if g.death_view.waiting(g):
		for c in units:
			c.tick_scheduled(dt)
		return
	if g.mission.active and (loss_timer>0. or progress>=quota):return
	if loss_timer>0.:
		loss_timer=maxf(0.,loss_timer-dt)
		g.cue.text=("Rơi từ độ cao" if lead.player.fell else "Bạn bị hạ")+"   /   %.1f s"%loss_timer
		g.course.fight.render(g.course)
		if loss_timer<=0.:
			if not single():lead.reset_player()
			for c in units:
				c.fight.player=lead.player
				c.enter()
			focus(units[0])
		return
	lead.player_tick(dt)
	linger=maxf(0.,linger-dt)
	while units.size()<quota:add_unit()
	coordinate()
	# Only stagger passive focus. Shots still pick immediately.
	focus_delay-=dt
	if focus_delay<=0. or not g.course or g.course.phase==g.course.Phase.DOWN:
		var target=pick()
		if target:focus(target)
		focus_delay=.05
	var scheduled=g.shared_combat_path()
	for c in units:
		if scheduled:c.tick_scheduled(dt)
		else:c.tick(dt)
		if loss_timer>0:
			c.fight.render(c)
			break

func total(key):
	var n=0
	for c in units:n+=c.get(key)
	return n
