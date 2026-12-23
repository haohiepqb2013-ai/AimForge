extends RefCounted
# Free practice only. The paired lab has its own reproducible, seeded target tape.
var g
var random=RandomNumberGenerator.new()
var angle=0.
var progress=0.
var fake_timer=0.
var fake_side=0.
var spin=1.
var goal=0.
var velocity=0.
var next=0.
var radius=10.
var arc=0.
var climb=0.
var high=0.
var side=1.
var phase=0
var reacted=0.
var total=0.
var beat=0.
var turns=0
var travel=0.
var life=0.
var wait=0.
const CENTER=Vector3(0,0,-17)
func _init(game):
	g=game
	random.randomize()
func locked_center():
	return g.mode==1 and g.free_zone()
func anchor():
	g.base_pos=CENTER
	g.cam.position=CENTER+Vector3.UP*1.65
	g.cam.rotation.z=0
	g.vy=0.
	g.jump_y=0.
	g.crouch=0.
	g.lean=Vector2.ZERO
func reset():
	var peek=g.mode==2
	side=1. if random.randf()>.5 else -1.
	angle=random.randf_range(-PI,PI) if peek else random.randf_range(-.43,.43)
	velocity=side*.55
	spin=side
	phase=0
	progress=0.
	fake_timer=0.
	reacted=0.
	next=0.
	total=0.
	travel=0.
	turns=0
	wait=random.randf_range(.28,1.18) if peek else 0.
	life=random.randf_range(2.45,5.17)
	beat=random.randf_range(.4,3.1)
	arc=random.randf_range(7.5,12.8)
	radius=arc
	high=g.bot.position.y
	climb=high
	g.bot.visible=not peek
	g.visible_age=0.
	if locked_center():
		anchor()
		high=maxf(3.3,1.66*g.opt("Size"))
		climb=high
	if g.free_zone():circle()
	else:
		g.bot.position.x=0.
		g.bot.position.z=-9.5
func circle():
	var center=CENTER if g.mode==1 else Vector3(0,0,-16)
	var radial=Vector3(sin(angle),0,-cos(angle))
	var r=radius if g.mode==1 else 16.
	var p=center+radial*r
	g.bot.position=Vector3(p.x,high,p.z)
	g.bot.rotation.y=atan2(g.cam.position.x-p.x,g.cam.position.z-p.z)
func feint():
	# Never move mid-shot. Misses and a sustained laser lock cue the next acceleration.
	if reacted>0. or not g.bot.visible:return
	reacted=random.randf_range(.48,.94)
	next=0.
	if g.mode==2 and not g.free_zone() and travel>2.65:
		if random.randf()<.6:phase=2
		else:phase=1
func step(dt):
	var speed=g.opt("Speed")*g.difficulty
	var t=dt*speed
	reacted=maxf(0.,reacted-dt)
	if wait>0.:
		wait-=dt
		if wait>0.:return
		g.bot.visible=true
		if not g.free_zone():velocity=0.
	total+=t
	next-=t
	if g.mode==1 and g.gear.lock and g.gear.streak>.34 and reacted<=0.:feint()
	if g.mode==2 and not g.free_zone():
		slide_out(t)
		return
	if next<=0.:
		next=random.randf_range(.32,1.07)
		beat=random.randf_range(.88,2.26)
		var flight=locked_center()
		var flip=.14 if flight else .43
		if reacted>.34:flip=.52
		if random.randf()<flip and (not flight or progress>=TAU):
			progress=0.
			spin*=-1.
			turns+=1
		if g.free_zone():
			goal=spin*random.randf_range(.32,1.14 if flight else .87)
			if flight:
				arc=random.randf_range(6.8,13.3)
				climb=random.randf_range(maxf(2.18,1.65*g.opt("Size")+.16),5.8)
		else:
			goal=spin*random.randf_range(2.4,8.4)
			climb=maxf(1.62*g.opt("Size"),random.randf_range(1.15,3.94))
		if random.randf()<(.48 if reacted>.34 else .23):
			# Brake, briefly slip against the previous direction, then accelerate away.
			fake_timer=random.randf_range(.19,.36)
			fake_side=-signf(velocity)
			next=maxf(next,fake_timer+.23)
	if fake_timer>0.:
		fake_timer=maxf(0.,fake_timer-t)
	var target_speed=goal
	if fake_timer>.13:target_speed=0.
	elif fake_timer>0.:target_speed=fake_side*(.41 if g.free_zone() else 3.85)
	if g.free_zone():
		velocity=move_toward(velocity,target_speed,t*(5.95 if fake_timer>0. else 3.65))
		angle+=velocity*t
		progress+=velocity*t*spin
		radius=lerpf(radius,arc,1.-exp(-t*.91))
		if locked_center():
			high=lerpf(high,climb,1.-exp(-t*1.9))
		circle()
		if g.mode==2 and total>life:g.spawn()
	else:
		var x=g.bot.position.x
		if absf(x)>4.9 and signf(goal)==signf(x):
			spin=-signf(x)
			goal=spin*random.randf_range(4.,7.8)
			next=.68
		velocity=move_toward(velocity,target_speed,t*31.)
		g.bot.position.x=clampf(x+velocity*t,-6.45,6.45)
		high=lerpf(high,climb,1.-exp(-t*2.4))
		g.bot.position.y=high
func slide_out(t):
	if next<=0.:
		next=random.randf_range(.18,.55)
		if phase==0 and travel>3.05:phase=1
		if phase==1 and (total>life*.55 or travel>5.94):phase=2
		if phase==2:goal=-random.randf_range(4.3,8.4)
		elif phase==0:goal=random.randf_range(4.15,8.45)
		else:
			goal=random.randf_range(-5.2,6.6) if travel>3.35 else random.randf_range(2.,6.)
			if random.randf()<.28:
				goal=0.
				next=random.randf_range(.125,.29)
	if total>=life:
		phase=2
		goal=-7.
	velocity=move_toward(velocity,goal,t*38.)
	travel+=velocity*t
	if phase==2 and travel<=.03:
		g.spawn()
		return
	g.bot.position.x=side*maxf(0.,travel)
	g.bot.position.z=-9.5+.41*sin(total*beat)

