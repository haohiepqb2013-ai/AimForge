extends RefCounted

enum { NERVOUS, HOT, SENTINEL, FLANKER, LOYAL, VETERAN }
const NAMES=["Nhút nhát","Nóng tính","Điềm tĩnh","Đánh sườn","Bảo vệ","Lão luyện"]
# Distribution per level. Keep rare outliers even on extreme settings.
const WEIGHTS=[[38,24,12,10,12,4],[29,23,16,11,13,8],[19,21,20,12,13,15],[11,18,24,14,11,22],[5,15,26,14,10,30]]
var kind=-1
var team=0
var pressure=0.
var confidence=0.
var frozen=0.
var guard=0.
var cooldown=0.
var clock=0.
var decision=0.
var state="quan sát"
var push=0.
var lost={}
var previous_incoming=false

func reset(skill):
	kind=RandomNumberGenerator.new().rand_weighted(PackedFloat32Array(WEIGHTS[skill]))
	pressure=0.
	confidence=0.
	team=0
	frozen=0.
	guard=0.
	push=0.
	cooldown=0.
	clock=0.
	decision=0.
	previous_incoming=false
	lost.clear()
	state="quan sát"

func hurt(points):
	pressure=minf(1.,pressure+.14+points*.012)
	confidence=maxf(0.,confidence-.32)

func success(points):
	confidence=minf(1.,confidence+.28+points*.009)

func cautious():
	return kind in [SENTINEL,VETERAN] and push<=0.

func pace():
	if push>0.:return 1.12
	if cautious():return .66
	return .82 if kind==NERVOUS else 1.

func step(c,dt):
	if kind<0 or c.phase in [c.Phase.OPEN,c.Phase.DOWN]:return
	clock+=dt
	frozen=maxf(0.,frozen-dt)
	guard=maxf(0.,guard-dt)
	decision=maxf(0.,decision-dt)
	cooldown=maxf(0.,cooldown-dt)
	push=maxf(0.,push-dt)
	confidence=maxf(0.,confidence-dt*.085)
	pressure=maxf(0.,pressure-dt*(.09+.018*c.skill+(.075 if cautious() else 0.)))
	if c.field.incoming and not previous_incoming:pressure=minf(1.,pressure+.23)
	previous_incoming=c.field.incoming
	if c.g.training and c.g.training.drill!="":return
	if state=="hoảng sợ" and frozen<=0.:state="trấn tĩnh"
	if decision>0. or frozen>0. or c.fight.enemy.busy() or c.climb or c.being_dragged:return
	decision=.38
	var friends=0
	for ally in c.g.squad.units:
		if ally==c or ally.psyche.team!=team or c.actor.position.distance_to(ally.actor.position)>13.:continue
		if c.blocked(c.actor.position,ally.actor.position):continue
		if ally.phase==ally.Phase.DOWN:
			if not lost.has(ally.slot):
				pressure=minf(1.,pressure+.29)
				lost[ally.slot]=true
		else:friends+=1
	if c.fight.recovering or c.rescue_target or c.field.quick_cover:return
	if kind==NERVOUS and pressure>.52 and cooldown<=0.:
		frozen=randf_range(1.35,3.2)
		guard=0.
		cooldown=frozen+4.
		state="hoảng sợ"
		return
	if c.field.incoming or c.field.sidestep>0. or c.field.escape_cd>0.:return
	# Finish the immediate reaction before taking a new tactical decision.
	if clock<.42 or c.phase in [c.Phase.HOLD_SILENT,c.Phase.SOUND_FAKE]:return
	if c.corner or cooldown>0. or (not c.tracking and c.memory<=0.):return
	var gap=c.actor.position.distance_to(c.known)
	if kind==VETERAN and c.tracking and pressure>.48 and friends==0:
		state="rút vào chỗ nấp"
		c.fight.retreat(c)
		cooldown=4.
	elif kind==HOT and c.tracking and gap>4. and (confidence>.34 or friends>=2) and pressure<.82:
		state="áp đảo"
		push=2.2
		c.close_in()
		cooldown=3.4
	elif cautious() and gap>4.:
		state="giữ góc"
		if not c.tracking and c.phase not in [c.Phase.HIDE,c.Phase.AIM] and c.approach(true):
			cooldown=2.
		else:
			guard=randf_range(1.7,3.6)
			cooldown=guard+1.5
	elif kind==FLANKER and gap>6. and c.memory>0.:
		state="đánh sườn"
		c.flank()
		cooldown=5.
	elif kind==LOYAL and friends>0 and pressure>.34:
		state="yểm trợ"
		guard=1.65
		cooldown=4.
	else:state="quan sát"
