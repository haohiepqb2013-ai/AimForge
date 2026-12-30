extends RefCounted
# A fixed-rate snapshot clock keeps packets delivered in a burst spaced apart.
const INTERVAL=1./30.
const GAP_LIMIT=15
const TELEPORT_DISTANCE=3.0

var times: Array[float]=[]
var positions: Array[Vector3]=[]
var filtered:Array[Vector3]=[]
var visuals=[]
var cursor=0.

# Only continuous visual fields use this clock. Health, shots and actions stay authoritative.
func visual(index,fallback,angle=false):
	if not trial or visuals.size()<2:return fallback
	var a=visuals[0]
	var b=visuals[1]
	if a==null or b==null:return fallback
	var t=clampf(inverse_lerp(times[0],times[1],cursor),0.,1.)
	return lerp_angle(a[index],b[index],t) if angle else lerpf(a[index],b[index],t)

var latest_tick=-1
var arrival_gap=0.
var last_arrival=-1.
var drawn=Vector3.ZERO
var draw_velocity=Vector3.ZERO
var drawing=false
var trial=true
var smooth_clock=true
var history:Array[Vector3]=[]
var stamps:Array[int]=[]
var trend:=Vector3.ZERO
var lead_velocity:=Vector3.ZERO
var silence:=0.
var correction:=Vector3.ZERO
var turn_time:=0.
const BOT_SEAT_DROP:=.47
var sway_height:=0.
var sway_ready:=false
var seat_speed:=0.

# Shared by remote players and bots. Depth is normalized from standing to seated.
func seat_step(current:float,goal:float,dt:float,accel:=67.,bot:=false)->float:
	var step:=clampf(dt,0.,.05)
	var gap:=goal-current
	# Brake early enough to stop at the target even on the next discrete step.
	# Begin from rest, with more acceleration while rising. Taper as speed builds.
	var drive:=accel+(1.-smoothstep(1.,5.,absf(seat_speed)))*accel*.5
	if gap<0.:drive+=maxf(0.,84.-drive)*smoothstep(0.,1.5,absf(seat_speed))*(1.-smoothstep(3.,6.,absf(seat_speed)))
	if bot:
		# 0.47 m travel: at 50 Hz this caps the starting change below 2.4 cm.
		drive=126. if gap<0. else 108.
		accel=104.
	var half:=accel*step*.5
	var speed:=signf(gap)*minf(10. if bot else 7.5,sqrt(half*half+2.*accel*absf(gap))-half)
	seat_speed=move_toward(seat_speed,speed,drive*step)
	if seat_speed*gap<=0.:
		seat_speed=0.
		return current
	if absf(seat_speed*step)>=absf(gap) or absf(gap)<.0001:
		seat_speed=0.
		return goal
	return current+seat_speed*step

var stride_velocity:=Vector3.ZERO
var curve:=0.
var lead_time:=.072

func clear():
	sway_ready=false
	seat_speed=0.
	times.clear()
	positions.clear()
	filtered.clear()
	visuals.clear()
	latest_tick=-1
	last_arrival=-1.
	arrival_gap=0.
	drawing=false
	lead_velocity=Vector3.ZERO
	history.clear()
	stamps.clear()
	trend=Vector3.ZERO
	silence=0.
	correction=Vector3.ZERO
	turn_time=0.
	curve=0.
	lead_time=.072

func push(tick: int, point: Vector3, arrival=-1.,row=null):
	if tick<=latest_tick or not point.is_finite():return
	if not positions.is_empty() and (tick-latest_tick>GAP_LIMIT or positions.back().distance_to(point)>TELEPORT_DISTANCE):
		clear()
	if arrival>=0.:
		if last_arrival>=0.:
			var gap=maxf(0.,arrival-last_arrival-INTERVAL)
			arrival_gap=maxf(gap,arrival_gap*.94)
		last_arrival=arrival
	var stamp=tick*INTERVAL
	if smooth_clock and trial:
		silence=0.
		if tick-latest_tick>4:
			history.clear()
			stamps.clear()
			trend=Vector3.ZERO
			lead_velocity=Vector3.ZERO
			correction=Vector3.ZERO
		curve=0.
		history.append(point)
		stamps.append(tick)
		if history.size()>6:
			history.pop_front()
			stamps.pop_front()
		# Repeated bot positions are normal at 24 Hz. Two stationary
		# intervals mean a stop. Never regress the vertical jump component.
		if history.size()>=3 and point==history[-2] and point==history[-3]:
			trend=Vector3.ZERO
			lead_velocity=Vector3.ZERO
			correction=Vector3.ZERO
		elif history.size()>=3:
			var mean:=Vector3.ZERO
			var center:=0.
			for i in history.size():
				mean+=history[i]
				center+=stamps[i]-tick
			mean/=history.size()
			center/=history.size()
			var slope:=Vector3.ZERO
			var denom:=0.
			for i in history.size():
				var x:=stamps[i]-tick-center
				slope+=(history[i]-mean)*x
				denom+=x*x
			# Extra lead only on a bend, never for collinear reversals.
			if history.size()>=5 and turn_time<=0.:
				var early:=history[2]-history[0]
				var late:=point-history[2]
				early.y=0.
				late.y=0.
				if early.dot(late)>.002:
					curve=smoothstep(.015,.09,absf(early.normalized().cross(late.normalized()).y))
			trend=trend.lerp((slope/(denom*INTERVAL)).limit_length(7.5),.35+.13*curve)
			trend.y=0.
			correction=((mean-slope/denom*center-point)*.95).limit_length(.12)
			correction.y=0.
			var stride:=point-history[-2]
			stride.y=0.
			if stride.length_squared()>.0025 and lead_velocity.length_squared()>6.25 and stride.normalized().dot(lead_velocity.normalized())<.55:
				# Discard samples on the old leg of a turn.
				trend=(stride/((tick-stamps[-2])*INTERVAL)).limit_length(5.)
				lead_velocity=trend
				correction=Vector3.ZERO
				turn_time=.14
				while history.size()>2:
					history.pop_front()
					stamps.pop_front()
	if times.is_empty():cursor=stamp
	times.append(stamp)
	positions.append(point)
	filtered.append(point+correction)
	if trial:visuals.append(row)
	latest_tick=tick
	if times.size()>18:
		times.pop_front()
		positions.pop_front()
		filtered.pop_front()
		if not visuals.is_empty():visuals.pop_front()

func standing_height(_target_y:float,feet_y:float,dt:float)->float:
	# Estimate standing height separately, so changes of the support
	# surface and knee flexion are never averaged together.
	var upright:float=positions.back().y+BOT_SEAT_DROP*visuals.back()[18]-feet_y
	if not sway_ready or absf(upright-sway_height)>.25:
		sway_height=upright
	sway_ready=true
	sway_height=lerpf(sway_height,upright,1.-exp(-dt*28.))
	return feet_y+sway_height

func sample_remote(dt: float, can_coast=true,course=null,feet_y=0.,height=1.65,climbing=false,seat_depth:float=-1.) -> Vector3:
	# Reserve more history when deliveries are irregular, then gradually shrink it.
	var delay=clampf(.038+arrival_gap*.15,.038,.18) if trial else clampf(.13+arrival_gap*.55,.13,.24)
	if smooth_clock:delay=clampf(.026+arrival_gap*.10,.026,.10)
	var target=sample(dt,delay,(.045 if trial else .072) if can_coast else 0.,true,smooth_clock and can_coast)
	if smooth_clock:
		silence+=dt
		var speed_factor=smoothstep(3.6,4.6,trend.length())
		lead_time=lerpf(lead_time,.078+.012*curve+.015*speed_factor,1.-exp(-dt*10.))
		lead_velocity=lead_velocity.lerp(trend,1.-exp(-dt*18.)) if can_coast else Vector3.ZERO
		if can_coast:
			var fade=1.-smoothstep(.10,.21,silence)
			var offset:Vector3=target+lead_velocity*lead_time-positions.back()
			target=positions.back()+offset.limit_length(.66)*fade
			if course:target=guard_wall(course,target,feet_y,height)
	if not drawing:
		drawn=target
		stride_velocity=Vector3.ZERO
		draw_velocity=Vector3.ZERO
		drawing=true
		return drawn
	# Bot snapshots already include crouch in root height. Only the residual
	# (ground and body sway) should be handled by the movement spring.
	if seat_depth>=0. and not visuals.is_empty() and visuals.back()!=null:
		target.y=standing_height(target.y,feet_y,dt)-BOT_SEAT_DROP*seat_depth
	else:sway_ready=false
	# Critically damped playback preserves motion through packet boundaries.
	var RESPONSE=28. if trial else 25.
	if smooth_clock:RESPONSE=20.
	if turn_time>0.:
		turn_time=maxf(0.,turn_time-dt)
		if can_coast:RESPONSE=26.
	# Follow ladder poses without carrying run momentum.
	if climbing and smooth_clock:
		RESPONSE=18.
		# Compensate spring lag only along the ladder, using several snapshots.
		if history.size()>=3 and silence<.12:
			var rise:float=history.back().y-history.front().y
			var rate:=clampf(rise/((stamps.back()-stamps.front())*INTERVAL),-4.,4.)
			target.y+=rate*.068*(1.-smoothstep(.06,.12,silence))
		if draw_velocity.dot(target-drawn)<0.:draw_velocity=Vector3.ZERO
	var step=minf(dt,.0667 if smooth_clock else 1./30.)
	var error=drawn-target
	var slope=draw_velocity+error*RESPONSE
	var decay=exp(-RESPONSE*step)
	var next=target+(error+slope*step)*decay
	var previous:Vector3=drawn
	var previous_y:float=drawn.y
	if climbing and smooth_clock and step>0.:
		# Limit abrupt changes in displayed speed at the ladder entrance.
		var desired:Vector3=(next-drawn)/step
		if desired.distance_squared_to(stride_velocity)<1. and desired.y*stride_velocity.y>=0.:
			next=drawn+stride_velocity.move_toward(desired,20.*step)*step
			next.y=drawn.y+move_toward(stride_velocity.y,(next.y-drawn.y)/step,15.*step)*step
	drawn=drawn.move_toward(next,7.5*step)
	draw_velocity=((draw_velocity-slope*RESPONSE*step)*decay).limit_length(7.5)
	if climbing and smooth_clock and not history.is_empty():
		# Never cross the most recent confirmed rung.
		var rung:float=history.back().y
		drawn.y=clampf(drawn.y,minf(rung,previous_y),maxf(rung,previous_y))
	if course and can_coast:
		var safe=guard_wall(course,drawn,feet_y,height)
		if safe.x!=drawn.x:draw_velocity.x=0.
		if safe.z!=drawn.z:draw_velocity.z=0.
		drawn=safe
	if step>0.:stride_velocity=((drawn-previous)/step).limit_length(7.5)
	return drawn

func guard_wall(course,point:Vector3,feet_y:float,height:float)->Vector3:
	var anchor:Vector3=positions.back()
	var world=course.g.terrain
	var foot:=Vector3(point.x,feet_y,point.z)
	if world:
		# Ignore the change of soil elevation along a slope.
		if world.heightfield:
			foot.y=maxf(foot.y,world.soil(foot))
		if world.clear_body(foot,height,.38):return point
		var base:=Vector3(anchor.x,feet_y,anchor.z)
		if not world.clear_body(base,height,.38):return point
		var along_x:=Vector3(point.x,feet_y,anchor.z)
		var along_z:=Vector3(anchor.x,feet_y,point.z)
		if world.heightfield:
			along_x.y=maxf(feet_y,world.soil(along_x))
			along_z.y=maxf(feet_y,world.soil(along_z))
		var x_ok=world.clear_body(along_x,height,.38)
		var z_ok=world.clear_body(along_z,height,.38)
		if x_ok and (not z_ok or absf(point.x-anchor.x)>absf(point.z-anchor.z)):return Vector3(point.x,point.y,anchor.z)
		if z_ok:return Vector3(anchor.x,point.y,point.z)
		return Vector3(anchor.x,point.y,anchor.z)
	for box:AABB in course.solids:
		if box.end.y<=feet_y+.001 or box.position.y>=feet_y+height:continue
		var lo:=box.position-Vector3.ONE*.38
		var hi:=box.end+Vector3.ONE*.38
		if point.x<=lo.x or point.x>=hi.x or point.z<=lo.z or point.z>=hi.z:continue
		var x:=lo.x if anchor.x<=lo.x else (hi.x if anchor.x>=hi.x else INF)
		var z:=lo.z if anchor.z<=lo.z else (hi.z if anchor.z>=hi.z else INF)
		if absf(point.x-x)<absf(point.z-z):point.x=x
		elif is_finite(z):point.z=z
	return point

func sample(dt: float, delay: float, extra=0.,steady=false,use_filter=false) -> Vector3:
	var newest: float=times.back()
	var behind=newest-cursor
	var pace=clampf(1.+(behind-delay)*(2. if steady else 4.),.85 if steady else .75,1.08 if steady else 1.20)
	cursor=clampf(cursor+dt*pace,times[0],newest+maxf(extra,0.))
	while times.size()>2 and times[1]<cursor:
		times.pop_front()
		positions.pop_front()
		filtered.pop_front()
		if not visuals.is_empty():visuals.pop_front()
	var points=filtered if use_filter else positions
	if points.size()==1:return points[0]
	if cursor<=newest:
		return points[0].lerp(points[1],clampf(inverse_lerp(times[0],times[1],cursor),0.,1.))
	var segment: Vector3=points[1]-points[0]
	var movement=segment/maxf(INTERVAL,times[1]-times[0])
	return points[1]+movement.limit_length(7.5)*(cursor-newest)

# At most one send per frame. Carry fractional overshoot but never replay a stall.
static func schedule(remaining: float, compensated: bool):
	if not compensated:return INTERVAL
	return INTERVAL+clampf(remaining,-INTERVAL,0.)
