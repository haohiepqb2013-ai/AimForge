extends RefCounted
# World-space feet. Split each step at the apex and at terminal speed.
const UP_G=19.
const DOWN_G=24.
const TERMINAL=28.
const MEDIUM=2.2
const HIGH=3.5
const AIR_ACCEL=14.
const RECOVERY=[0.,.20,.38]
const PACE=[1.,.78,.42]
const DIP=[0.,.105,.22]
const GAIN=[.94,1.16,1.32]
const PITCH=[1.,.88,.74]
var fall_peak_y=-INF
var impact_speed=0.
var distance=0.
var tier=0
var remaining=0.

func tick(dt):
	remaining=maxf(0.,remaining-dt)

func pace():
	return PACE[tier] if remaining>0. else 1.

func dip():
	if remaining<=0. or tier==0:return 0.
	var t=1.-remaining/RECOVERY[tier]
	return DIP[tier]*sin(PI*sqrt(t))

func shake():
	return .022*sin(remaining*65.)*remaining/RECOVERY[2] if tier==2 and remaining>0 else 0.

func steer(start,goal,previous,air,dt):
	var desired=(goal-start)*pace()
	if not air or dt<=0:return start+desired
	return start+previous.move_toward(desired/dt,AIR_ACCEL*dt)*dt

func step(y,v,floor_y,limit,dt):
	fall_peak_y=maxf(y,fall_peak_y)
	if v>0:
		var up=minf(dt,v/UP_G)
		y+=up*(v-.5*UP_G*up)
		v=maxf(0.,v-UP_G*up)
		dt-=up
		if y>=limit:
			y=limit
			v=0.
		fall_peak_y=maxf(y,fall_peak_y)
		if v>0:return [y,v,false]
	var speed=clampf(-v,0.,TERMINAL)
	var accel=minf(dt,(TERMINAL-speed)/DOWN_G)
	var descent=accel*(speed+.5*DOWN_G*accel)+TERMINAL*(dt-accel)
	if y-descent>floor_y+.00001:
		return [y-descent,-minf(TERMINAL,speed+DOWN_G*dt),false]
	# Velocity at contact, before the remaining fraction of the tick.
	impact_speed=minf(TERMINAL,sqrt(speed*speed+2.*DOWN_G*maxf(0.,y-floor_y)))
	distance=maxf(0.,fall_peak_y-floor_y)
	fall_peak_y=-INF
	tier=2 if distance>HIGH+.00001 else (1 if distance>=MEDIUM-.00001 else 0)
	remaining=RECOVERY[tier]
	return [floor_y,0.,true]

func apply(body,low,immune):
	if tier!=2 or body.hp<=0:return 0
	var excess=maxf(0.,impact_speed*impact_speed/(2.*DOWN_G)-HIGH)
	var loss=mini(100,roundi(10.+10.*excess+1.1*excess*excess))
	if low and loss<body.hp:loss=roundi(.85*loss)
	body.flinch=maxf(body.flinch,.27)
	if not immune:
		body.hp=maxi(0,body.hp-loss)
		body.heal=0.
		body.fell=body.hp==0
	return loss

static func sound(owner,radio,tier):
	radio.foley(owner,"land",GAIN[tier])
	var player=owner.get_node_or_null("Magazine_land")
	if player:player.pitch_scale=PITCH[tier]
