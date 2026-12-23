extends RefCounted
# One session clock, one shared player, independent AI, gates and ray samples.
const MAX_UNITS=5
var g
var units=[]
var director=preload("res://tactics.gd").new()
var cap=MAX_UNITS
var quota=0
var progress=0
var growing=false
var badge
var loss_timer=0.
var selected
var linger=0.

func _init(game):
	g=game
	if g.custom:cap=mini(MAX_UNITS,g.custom.gates.size())
	quota=clampi(int(g.opt("Bots")),1,cap)
	growing=bool(g.opt("Waves"))
	g.panel(19,128,306,33,Color(.025,.05,.09,.84)).z_index=2
	badge=g.label("",31,133,16,g.accent)
	badge.z_index=3

func coordinate():
	var ids=[]
	for unit in units:
		if unit.phase!=unit.Phase.DOWN:ids.append(unit.slot)
	director.assign(ids,director.opponents)

func noise(kind,origin):
	if not g.fair() or not g.playing or g.elapsed<0:return
	for c in units:
		if director.hear(c,kind,origin) and kind=="shot":c.evade()

func begin():
	director.assign(range(quota),[0])
	units.append(g.course)
	g.course.enter()
	while units.size()<quota:add_unit()
	focus(units[0])

func gate(c,bank):
	var free=range(c.doors.size()) if g.custom else [bank,bank+1,bank+2,bank+3,bank+4]
	for other in units:
		if other!=c:free.erase(other.door)
	if free.size()>1:free.erase(c.previous_gate)
	return free.pick_random()

func add_unit():
	var lead=units[0]
	var node=g.make_actor()
	var c=g.DuelCourse.new(g,lead,node)
	units.append(c)
	for key in ["player","rounds","total_damage","hp_panels","life_text","small","tint"]:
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
		loss_timer=1.68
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
		if dir.dot(d)>-1. and d.cross(dir).length_squared()<4.:
			surface=c.fight.ray(c,false,origin,dir)[1]
		# A direct hit always wins, then prioritize visible close threats near the crosshair.
		var score=surface if surface<INF else 100.+d.length()+(1.-dir.dot(d.normalized()))*24.+(0. if c.visible_to_player() else 60.)
		if not firing and surface==INF and c==selected and linger>0.:score-=140.
		if score<best:
			best=score
			chosen=c
	return chosen

func trigger():
	if units[0].fight.player.hp<=0:return
	g.fire_dir=g.shot_direction()
	var c=pick(true)
	if not c:return
	focus(c)
	var before=g.shots
	c.trigger()
	if g.shots==before:return
	if c.fight.player.hp<=0:return
	selected=c
	linger=.55
	if g.fair():noise("shot",g.cam.position)
	else:
		for other in units:
			if other.phase!=other.Phase.DOWN:other.evade()

func tick(dt):
	var lead=units[0].fight
	if loss_timer>0.:
		loss_timer=maxf(0.,loss_timer-dt)
		g.cue.text="Bạn bị hạ   /   %.1f s"%loss_timer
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
	var target=pick()
	if target:focus(target)
	var living=0
	for c in units:
		c.tick(dt)
		if loss_timer>0:
			c.fight.render(c)
			break
		if c.phase!=c.Phase.DOWN:living+=1
	badge.text="Địch   %d / %d"%[living,quota]
	if growing:badge.text+=("    •    Đợt sau   %d / %d"%[progress,quota]) if quota<cap else "    •    Tối đa"

func total(key):
	var n=0
	for c in units:n+=c.get(key)
	return n
