extends RefCounted
# The director receives IDs, not opponent transforms. A future roster can supply
# human IDs here. Only a unit's own sight/hearing updates its local contact.
const LOUD={"step":1,"sneak":1,"swing":1,"sprint":2,"skid":2,"land":2,
	"drop":2,"out":2,"seat":2,"rack":2,"casing":2,"shot":2}
const RADIUS={"casing":24.,"taunt":28.,"drop":12.,"sprint":32.,"step":3.,"sneak":.85,"land":19.,"skid":22.,"swing":6.,"slash":9.,"shot":52.,"out":12.,"seat":10.,"rack":13.}
var opponents=[0]
var orders={}
var roster=[]

func assign(allies,targets):
	if allies==roster and targets==opponents:return
	roster=allies.duplicate()
	opponents=targets.duplicate()
	orders.clear()
	if targets.is_empty():return
	for i in allies.size():
		var pair=allies.size()==1 and targets.size()==1
		var lane=0.
		if not pair:
			lane=(-1. if i%2==0 else 1.)*(1. if i<2 else .52)
			if i==allies.size()-1 and i%2==0 and i>0:lane=0.
		orders[allies[i]]={"opponent":targets[i%targets.size()],"duel":pair,"lane":lane}

func order(id):
	return orders.get(id,{"opponent":-1,"duel":true,"lane":0.})

func cost(c,point):
	var task=order(c.slot)
	if task.duel:return 0.
	var relative=point-c.pos2(c.known)
	var side=relative.dot(c.axis)
	var penalty=absf(side-task.lane*6.)*.68
	for other in c.g.squad.units:
		if other==c or other.phase==c.Phase.DOWN:continue
		var pos=other.route[-1] if not other.route.is_empty() else other.anchor()
		penalty+=maxf(0.,3.6-pos.distance_to(point))*3.
	return penalty

func friendly_cue(c,kind,source,base_radius=-1.):
	if c.phase==c.Phase.DOWN or c.tracking or c.memory>0:return
	var radius=(audible(c.g,kind,source) if base_radius<0. else base_radius)*c.g.radio.hearing_scale(c.actor.global_position)
	var distance=c.actor.position.distance_to(source)
	# Occlusion only matters in the outer 45% of the hearing radius.
	if distance>radius or (distance>radius*.55 and c.blocked(c.actor.position,source)):return
	var delta=source-c.actor.position
	c.field.bearing=atan2(delta.x,delta.z)
	c.field.turn_time=.18

func hear(c,kind,source,base_radius=-1.):
	if c.phase==c.Phase.DOWN or not RADIUS.has(kind):return false
	var range_m=(audible(c.g,kind,source) if base_radius<0. else base_radius)*c.g.radio.hearing_scale(c.actor.global_position)
	range_m*=lerpf(1.,.65,clampf(c.ear_shock/.76,0.,1.))
	var distance=c.actor.position.distance_to(source)
	if distance>range_m:return false
	var shock=kind=="shot" and distance<4.8
	var outer=distance>range_m*.55
	var muffled=(outer or shock) and c.blocked(c.actor.position,source)
	if outer and muffled:return false
	if shock and not muffled:
		c.ear_shock=maxf(c.ear_shock,.65)
	if not c.field.hear(kind,distance):return true
	if c.skill>=2 and (kind in ["out","drop","seat","rack","land"] or (kind=="shot" and distance<=10.)):
		if c.field.punish<=0:c.field.strafe_time=0.
		c.field.punish=.52 if kind=="shot" else .95
		c.field.next_plan=0.
	if not c.can_see():
		# Do not advance the sight timer or acquire a shot from a noise.
		var radius=.85+distance*.075
		var approx=c.pos2(source)+Vector2.RIGHT.rotated(randf()*TAU)*randf_range(.55*radius,radius)
		c.field.sound(c,kind,approx)
		c.known=c.eye(approx)
		if c.g.terrain:c.known.y=source.y
		c.memory=3.2 if kind=="shot" else 2.1
		c.post_down.follow_sound(c,approx)
		c.tracking=false
		c.search_age=0.
		c.aim_set=false
		c.locked_at=-1
	return true

static func audible(game,kind,source):
	var radius=RADIUS.get(kind,16.)
	if kind in ["step","sneak","sprint"] and preload("res://stealth.gd").ground(game,source)=="grass":
		radius*=.72
	return radius

func patrol(c):
	if c.g.online() and c.g.room.coop and c.g.room.game and c.g.room.game.forest and c.slot in [0,4]:
		var post=Vector2(-6. if c.slot==0 else 6.,c.g.custom.bounds.position.y+randf_range(8.,23.))
		return c.g.custom.ground_point(post)+Vector3.UP*1.55
	var points=[]
	if c.g.custom:points=c.g.custom.cover
	var center=Vector2(c.nav.region.get_center())*.5
	var radius=Vector2(c.nav.region.size)*.38
	var lane=order(c.slot).lane
	var point=center+Vector2(radius.x*lane*.65,0)
	if c.search_age>0. or c.wave>1:
		if not points.is_empty() and randf()<.55:
			point=points.pick_random()
		else:
			point=center+radius*Vector2(clampf(.48*lane+randf_range(-.72,.72),-1.,1.),randf_range(-.95,1.))
	if not c.g.free_zone():point.y=minf(point.y,-1.5)
	return c.eye(Vector2(c.snap(point))*.5)
