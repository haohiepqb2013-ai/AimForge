extends RefCounted
## Check only the last contact and nearby angles. Sound supplies an estimate, never a firing solution.
enum State { IDLE, CHECK, RETURN, GUARD }
var state=State.IDLE
var points=PackedVector2Array()
var incident=Vector3.ZERO
var spent=0.
var pause=0.
var reacquire=0.
var reached=0
var stage_slots=0

func reset():
	state=State.IDLE
	points.clear()
	reacquire=0.

func observe_down(c,where: Vector3):
	if c.phase in [c.Phase.OPEN,c.Phase.DOWN] or c.fight.enemy.hp<=0:return
	c.clear_shot_visual()
	incident=where
	state=State.CHECK
	spent=0.
	pause=.30
	reached=0
	stage_slots=0
	c.tracking=false
	c.memory=0.
	c.cached_contact=null
	c.locked_at=-1
	c.aim_set=false
	c.fight.burst_count=0
	c.corner=false
	c.posting=false
	route_sector(c)

func route_sector(c):
	var position=c.pos2(incident)
	var approach=(c.anchor()-position).normalized()
	if approach.is_zero_approx():approach=Vector2.DOWN
	var flank=approach.orthogonal()
	var sign_side=1. if c.slot%2==0 else -1.
	points=PackedVector2Array([position+approach*.65,position+flank*sign_side*2.1])
	if c.skill>=2:points.append(position-flank*sign_side*2.1)
	if c.skill==4:points.append(position-approach*2.1)
	c.known=incident
	plan_next(c)

func plan_next(c):
	c.route.clear()
	if points.is_empty():return
	var destination=points[0]
	if c.anchor().distance_to(destination)>.62:
		c.plan(destination,c.g.ground_y(incident) if c.g.terrain else null)
	c.set_phase(c.Phase.CLOSE)

func follow_sound(c,approx: Vector2):
	if state==State.IDLE:return
	observe_down(c,Vector3(approx.x,c.known.y,approx.y))

func step(c,dt: float) -> bool:
	if state==State.IDLE:return false
	reacquire-=dt
	if reacquire<=0.:
		reacquire=.15
		if c.can_see(true):
			reset()
			c.known=c.sight_point
			c.memory=3.6
			c.tracking=true
			c.aim()
			return false
	c.clear_shot_visual()
	c.walking=false
	c.sprinting=false
	c.locked_at=-1
	c.aim_set=false
	c.fight.burst_count=0
	if c.fight.tick(c,dt):return true
	if state==State.GUARD:return true
	if state==State.RETURN:
		if c.route.is_empty():
			state=State.GUARD
			c.momentum=0.
		else:c.follow(dt)
		return true
	spent+=dt
	if not points.is_empty() and not c.route.is_empty() and spent<7.5:
		c.follow(dt)
		return true
	if not points.is_empty():
		pause-=dt
		var target=points[0]
		var offset=Vector2.RIGHT.rotated(pause*2.8+stage_slots*1.5)
		var watch=target+offset*2.8
		c.known=Vector3(watch.x,c.actor.position.y,watch.y)
		if pause>0. and spent<7.5:return true
		if c.anchor().distance_to(target)<.93 or (c.anchor().distance_to(target)<1.6 and not c.blocked(c.actor.position,c.eye(target))):
			reached+=1
		stage_slots+=1
		points.remove_at(0)
		if not points.is_empty() and spent<7.5:
			pause=[.45,.43,.40,.37,.32][c.skill]
			plan_next(c)
			return true
	if reached<2 and not has_sector_visibility(c):
		state=State.GUARD
		c.route.clear()
		c.momentum=0.
		return true
	state=State.RETURN
	var gate=c.doors[c.door]
	var entry=gate.position+gate.basis.z*.64
	c.known=entry+Vector3.UP*1.4
	c.plan(c.pos2(entry),c.g.ground_y(entry) if c.g.terrain else null)
	c.set_phase(c.Phase.CLOSE)
	return true


func has_sector_visibility(c) -> bool:
	if reached==0:return false
	var target=c.pos2(incident)
	var side=(target-c.anchor()).normalized().orthogonal()
	if side.is_zero_approx():side=Vector2.RIGHT
	for point in [target-side*1.6,target+side*1.6]:
		var view=c.eye(point)
		if c.g.terrain:view.y=c.g.ground_y(view)+1.2
		if c.blocked(c.actor.position,view):return false
	return true
