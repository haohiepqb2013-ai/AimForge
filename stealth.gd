extends RefCounted
# Shared by the local controller and host simulation. Direction is fixed at entry.
const WALK=2.1
const RUN=5.05
const SLIDE=.58
var direction=Vector3.ZERO
var remaining=0.
var delay=0.
var low_before=false
var quiet_jump=false

func step(dt,low,previous,grounded,can_slide):
	delay=maxf(0.,delay-dt)
	remaining=maxf(0.,remaining-dt) if can_slide and grounded else 0.
	var start=low and not low_before and grounded and can_slide and delay<=0 and previous.length()>3.5
	low_before=low
	if start:
		direction=previous.normalized()
		remaining=SLIDE
		delay=1.25
	return start

func velocity():
	return direction*lerpf(1.1,6.15,remaining/SLIDE)

func landed(low):
	var noisy=not (quiet_jump or low)
	quiet_jump=false
	return noisy

static func surface(theme,point,zones):
	for zone in zones:
		if zone[0].has_point(Vector2(point.x,point.z)):return zone[1]
	if theme in [1,4] and absf(point.x)>4.:return "grass"
	return "stone"

static func ground(game,point):
	return surface(game.custom.theme if game.custom else game.current_map,point,game.custom.surfaces if game.custom else [])
