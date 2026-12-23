extends RefCounted
# Door, cover and pursuit controller. World XZ maps to a half-metre navigation grid.
enum Phase { OPEN, RUN, HIDE, SWING, AIM, CLOSE, DOWN, STRAFE, RETURN }
const NAMES=["Mở cửa","Di chuyển","Ẩn nấp","Ló góc","Đang ngắm","Áp sát","Trúng","Đảo vị trí","Thu người"]
const BOUNDS=Rect2i(-39,-73,79,85)
const LOCK_HEIGHT=1.60
var g
var solids=[]
var doors=[]
var door=-1
var nav=AStarGrid2D.new()
var phase=Phase.OPEN
var age=0.0
var limit=0.0
var route=PackedVector2Array()
var pick=-1
var walking=false
var gait=0.0
var load_pose=0.0
var crouched=0.0
var last_step=Vector2.ZERO
var muzzle
var rifle
var limbs=[]
var actor_flash=0.0
var alert=0.0
var feedback=""
var attempts=0
var locked_at=-1
var wave=0
var previous_gate=-1
var range_ms=200
var marker
var door_progress=0.0
var aim_dot
var repath=0.0
var impact_fx
var impact_age=1.0
var impact_velocities=[]

var enemy_shots=0
var skill=1
var known=Vector3.ZERO
var memory=0.0
var holding=0.0
var held_angle=false
var direction=Vector2.ZERO
var lean_out=Vector2.ZERO
var shift=Vector2.ZERO
var corner=false
var tuck=Vector2.ZERO
var trace
var trace_left=0.
var sight_point=Vector3.ZERO
var solution=Vector3.ZERO
var next_sample=0
var error=Vector3.ZERO
var last_known=Vector3.ZERO
var since_seen=0.
var side_turn=1
var strafe_count=0
var keep_angle=0.0
var last_hit=false
var seen_at=-1
var aim_set=false

func reset_brain():
	known=g.cam.position
	shift=Vector2.ZERO
	direction=Vector2.ZERO
	corner=false
	lean_out=Vector2.ZERO
	memory=0
	holding=0
	since_seen=0
	keep_angle=0
	strafe_count=0
	held_angle=false
	aim_set=false
	trace.visible=false
	trace_left=0.
	seen_at=-1
func anchor():
	return pos2(g.bot.position)-shift
func aim_from():
	return rifle.to_global(Vector3(0,.02,.03))
func torso():
	var center=g.base_pos.lerp(g.cam.position,.50)
	center.y=g.cam.position.y-(.36 if g.crouch>.26 else .43)
	return center
func can_see():
	if phase in [Phase.DOWN,Phase.OPEN]:return false
	var d=g.cam.position-g.bot.position
	var f=g.bot.global_basis.z
	if d.length()>2.4 and f.dot(d.normalized())<.23:return false
	if not blocked(g.bot.position,g.cam.position):
		sight_point=g.cam.position
		return true
	var body=torso()
	if not blocked(g.bot.position,body):
		sight_point=body
		return true
	return false
func clear_fire():
	return can_see() and not blocked(aim_from(),sight_point) and not blocked(g.bot.position,aim_from())
func observe(dt):
	since_seen+=dt
	keep_angle=maxf(0.,keep_angle-dt)
	if can_see():
		var steady=known.distance_to(sight_point)<.018
		var facing=-g.cam.global_basis.z.dot((g.bot.position-g.cam.position).normalized())>.965
		holding=holding+dt if facing and steady else 0.
		if holding>.27:keep_angle=2.1
		known=sight_point
		since_seen=0
	else:
		holding=0
		# Nearby footsteps supply a coarse search point. They cannot create a lock.
		if since_seen>.72 and pos2(g.cam.position).distance_to(anchor())<10. and g.base_pos.distance_to(last_known)>.56:
			var pos=g.base_pos.snapped(Vector3(1.6,1.,1.6))
			known=Vector3(pos.x,1.55,pos.z)
			last_known=g.base_pos
func sample_aim(now):
	# Track the last visible point at a finite rate. More lateral movement can dodge a shot.
	if now<next_sample:return
	next_sample=now+[225000,157000,97000][skill]
	var point=sight_point
	var mid=torso()+Vector3.UP*.10
	if not blocked(g.bot.position,mid) and not blocked(aim_from(),mid):point=mid
	solution=point+error
	aim_set=true
func engage(now):
	locked_at=now
	var distance=g.bot.position.distance_to(sight_point)
	var sigma=[.209,.137,.083][skill]+distance*[.017,.010,.006][skill]
	error=Vector3(randfn(0.,sigma),randfn(0.,sigma*.91),randfn(0.,sigma))
	next_sample=0
	sample_aim(now)
func intersects_player(o,d):
	# Actual head and torso hit tests at discharge. A blocked hit cannot score.
	var best=INF
	for point in [g.cam.position,torso()]:
		var head=point==g.cam.position
		var extent=Vector3(.188,.185,.188) if head else Vector3(.242,.278 if g.crouch>.26 else .35,.242)
		var hit=AABB(point-extent,extent*2.).intersects_ray(o,d)
		if hit==null or blocked(o,hit):continue
		if head:
			var diff=point-o
			var t=diff.dot(d)
			if t<=0 or (diff-d*t).length()>.188:continue
		best=minf(best,hit.distance_to(o))
	return best
func discharge():
	if locked_at<0 or not clear_fire():
		locked_at=-1
		return
	var origin=aim_from()
	var dir=(solution-origin).normalized()
	var struck=intersects_player(origin,dir)
	enemy_shots+=1
	last_hit=struck!=INF
	if last_hit:
		g.late+=1
		feedback="Bạn quá chậm"
	else:
		feedback="Bot bắn trượt"
	alert=.69 if last_hit else .42
	actor_flash=.067
	muzzle.visible=g.opt("Flash")
	var length=minf(48.,struck)
	for b in solids:
		var h=b.intersects_segment(origin,origin+dir*length)
		if h!=null:length=origin.distance_to(h)
	if not g.free_zone():
		var h=g.range_wall.intersects_segment(origin,origin+dir*length)
		if h!=null:length=origin.distance_to(h)
	trace_left=.054
	trace.visible=g.opt("Flash")
	if length>.25:
		trace.transform=Transform3D(Basis(Quaternion(Vector3.BACK,dir)).scaled_local(Vector3(.011,.011,length)),origin+dir*length*.5)
	set_phase(Phase.AIM,.23)
func flank():
	# Reposition at fighting distance, occasionally breaking contact to reacquire an angle.
	var p=anchor()
	var enemy=pos2(known)
	var range_now=p.distance_to(enemy)
	if range_now>10.5 or (range_now>7. and strafe_count%3==0):
		approach()
		return
	if strafe_count%3!=2 and approach(true):
		strafe_count+=1
		side_turn*=-1
		return
	var axis=(p-enemy).normalized()
	if axis==Vector2.ZERO:axis=Vector2.UP
	side_turn*=-1
	var best=INF
	var goal=p
	var reset=strafe_count%3==1 and range_now<8. and skill>0
	strafe_count+=1
	for delta in [.78,-.89,1.26,-1.32,.37,-.44]:
		var dest=enemy+axis.rotated(delta*side_turn)*randf_range(3.8,7.9)
		if not g.free_zone():dest.y=minf(-1.5,dest.y)
		var safe=Vector2(snap(dest))*.5
		var travel=safe.distance_to(p)
		if travel<1.35 or travel>10. or safe.distance_to(enemy)<2.3:continue
		var sheltered=blocked(eye(safe),known)
		var cost=abs(travel-4.5)+(0. if reset==sheltered else 4.)+randf()
		if cost<best:
			best=cost
			goal=safe
	if best==INF:
		close_in()
		return
	corner=false
	plan(goal)
	repath=.6
	set_phase(Phase.STRAFE)
func take_cover():
	held_angle=keep_angle>0 and skill>0
	var wait=randf_range(.22,.49)
	if held_angle:wait+=randf_range(.36,.77)
	set_phase(Phase.HIDE,wait)
func aim():
	set_phase(Phase.AIM)
	if corner:held_angle=keep_angle>0 and skill>0
func lock_step(now):
	if limit>0:
		if age>=limit:
			if corner:withdraw()
			else:flank()
		return
	if corner:
		if shift.length()<LEAN-.018 or abs(g.bot.rotation.z)<.45:
			if age>.64:withdraw()
			return
		if can_see() and not protects(solids[pick],anchor(),lean_out,sight_point):
			withdraw()
			return
	if clear_fire():
		if load_pose>=.9:
			if locked_at<0:engage(now)
			if now-locked_at>=range_ms*1000:
				discharge()
			else:sample_aim(now)
	else:
		# Hold the angle briefly if the opponent ducked back into cover.
		if locked_at>=0:
			held_angle=true
			age=0.
		locked_at=-1
		aim_set=false
		if age>(1.3 if held_angle else .51):
			if corner:withdraw()
			else:flank()

func _init(game):
	g=game
	skill=int(g.opt("Bot level"))
	trace=g.mesh(g.arena,Vector3.ZERO,Vector3.ONE,Color("ffad55"),false,true)
	trace.visible=false
	range_ms=int(g.opt("Bot ms"))
	var index=g.current_map
	var layout=JSON.parse_string(FileAccess.get_file_as_string("res://art/routes.json"))[index]
	for item in layout:
		var span=Vector3(item[2],item[3],item[4])
		var start=Vector3(item[0],0,item[1])-span*Vector3(0.5,0,0.5)
		solids.append(AABB(start,span))
	for end in 2:
		for k in 5:
			var leaf=g.art(g.arena,"gate")
			leaf.position=Vector3((k-2)*7.5,0,-38 if not end else 7)
			leaf.rotation.y=PI*end
			doors.append(leaf)
	# Door light is a visual cue only. All player and AI rays use the same blockers.
	marker=g.mesh(g.arena,Vector3.ZERO,Vector3(2.3,0.11,0.15),Color("ff6637"),false,true)
	marker.visible=false
	nav.region=BOUNDS
	nav.cell_size=Vector2.ONE*.5
	nav.default_compute_heuristic=AStarGrid2D.HEURISTIC_OCTILE
	nav.default_estimate_heuristic=AStarGrid2D.HEURISTIC_OCTILE
	nav.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav.update()
	for box in solids:
		var lo=Vector2i(ceil((box.position.x-.54)*2),ceil((box.position.z-.54)*2))
		var hi=Vector2i(floor((box.end.x+.54)*2),floor((box.end.z+.54)*2))
		nav.fill_solid_region(Rect2i(lo,hi-lo+Vector2i.ONE),true)
	rifle=g.art(g.bot,"enemy_rifle")
	muzzle=g.art(rifle,"flash")
	muzzle.rotation.y=PI
	muzzle.position=Vector3(0,.02,.89)
	muzzle.visible=false
	aim_dot=g.mesh(rifle,Vector3(0,.112,.235),Vector3.ONE*.066,Color("ff5522"),true,true)
	aim_dot.visible=false
	for j in 2:
		limbs.append([g.art(g.bot,"upper"),g.art(g.bot,"lower")])
	if g.opt("Quality")>0 and g.opt("Flash"):
		impact_fx=MultiMeshInstance3D.new()
		var sparks=MultiMesh.new()
		sparks.transform_format=MultiMesh.TRANSFORM_3D
		sparks.mesh=BoxMesh.new()
		sparks.instance_count=9
		var metal=StandardMaterial3D.new()
		metal.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		metal.albedo_color=Color("ffd37b")
		impact_fx.material_override=metal
		impact_fx.multimesh=sparks
		impact_fx.visible=false
		impact_fx.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.arena.add_child(impact_fx)

func impact():
	if not impact_fx:
		return
	var origin=g.cam.position
	var ray=-g.cam.global_basis.z
	var stop=origin+ray*80
	var surfaces=solids.duplicate()
	if not g.free_zone():
		surfaces.append(g.range_wall)
	surfaces.append(AABB(Vector3(-21,-.4,-39),Vector3(42,.4,47)))
	var nearest=INF
	var normal=Vector3.ZERO
	for b in surfaces:
		var pt=b.intersects_segment(origin,stop)
		if pt==null:
			continue
		var d=pt.distance_to(origin)
		if d>=nearest or d<.18:
			continue
		nearest=d
		var plane=((pt-b.get_center())/b.size).abs().max_axis_index()
		normal=Vector3.ZERO
		normal[plane]=-sign(ray[plane])
	if nearest==INF:
		return
	impact_age=0.0
	impact_fx.position=origin+ray*nearest+normal*.045
	impact_fx.visible=true
	impact_velocities.clear()
	var ortho=normal.cross(Vector3.UP if normal.y==0 else Vector3.RIGHT)
	for i in 9:
		var theta=2.4*i+g.shots
		impact_velocities.append(ortho.rotated(normal,theta)*(1.4+.63*(i%4))+normal*(.73+.28*(i%5)))
	sparks_step(.006)

func sparks_step(dt):
	if not impact_fx or not impact_fx.visible:
		return
	impact_age+=dt
	if impact_age>=.17:
		impact_fx.visible=false
		return
	var fade=1.0-impact_age/.17
	for j in impact_velocities.size():
		var vel=impact_velocities[j]
		var n=vel+Vector3.DOWN*(impact_age*9.8)
		var pos=vel*impact_age+Vector3.DOWN*(4.9*impact_age*impact_age)
		var axis=Basis(Quaternion(Vector3.UP,n.normalized())).scaled_local(Vector3(.014,.097,.014)*fade)
		impact_fx.multimesh.set_instance_transform(j,Transform3D(axis,pos))

func pos2(p):
	return Vector2(p.x,p.z)
func eye(v):
	return Vector3(v.x,LOCK_HEIGHT,v.y)
func blocked(a,b):
	for box in solids:
		if box.intersects_segment(a,b)!=null:
			return true
	if not g.free_zone() and g.range_wall.intersects_segment(a,b)!=null:
		return true
	return false
func valid(id):
	return BOUNDS.has_point(id) and not nav.is_point_solid(id)
func snap(v):
	var id=Vector2i((v*2.0).round()).clamp(BOUNDS.position,BOUNDS.end-Vector2i.ONE)
	if valid(id):
		return id
	for radius in range(1,9):
		for x in range(-radius,radius+1):
			for z in range(-radius,radius+1):
				var cell=id+Vector2i(x,z)
				if valid(cell):
					return cell
	return Vector2i.ZERO
func player_safe(p,pad):
	for box in solids:
		if p.x>box.position.x-pad and p.x<box.end.x+pad and p.z>box.position.z-pad and p.z<box.end.z+pad:
			return false
	return true
func slide(p,goal,pad):
	# Axis separation and substeps prevent tunneling while sprinting or leaning.
	var steps=maxi(1,ceili(p.distance_to(goal)/.18))
	var inc=(goal-p)/steps
	for j in steps:
		var n=p+Vector3(inc.x,0,0)
		if player_safe(n,pad):p.x=n.x
		n=p+Vector3(0,0,inc.z)
		if player_safe(n,pad):p.z=n.z
	p.y=goal.y
	return p

func set_phase(next,t=0.0):
	phase=next
	age=0
	limit=t
	locked_at=-1
	aim_set=false
func plan(dest):
	var p=anchor()
	var start=snap(p)
	var stop=snap(dest)
	route=nav.get_point_path(start,stop)
	# Keep the initial grid waypoint if the bot is between cells.
	if route.size()>0 and p.distance_to(route[0])<.025:
		route.remove_at(0)
func enter():
	reset_brain()
	if door>=0:
		doors[door].position.y=0
	var bank=5 if g.free_zone() and g.cam.position.z< -15.5 else 0
	var options=[]
	for j in 5:
		var idx=bank+j
		if idx!=previous_gate:
			options.append(idx)
	door=options.pick_random()
	previous_gate=door
	wave+=1
	pick=-1
	var entry=doors[door].position
	var face=1 if door<5 else -1
	# Keep the entire lowered rifle behind the moving door until it opens.
	g.bot.position=Vector3(entry.x,LOCK_HEIGHT,entry.z-1.22*face)
	g.bot.rotation=Vector3(0,0 if face==1 else PI,0)
	g.bot.visible=true
	g.seen=-1
	marker.position=entry+Vector3(0,3.96,.66*face)
	marker.visible=true
	route.clear()
	crouched=0
	load_pose=0
	door_progress=0
	actor_flash=0
	muzzle.visible=false
	alert=0
	set_phase(Phase.OPEN,.87)

const LEAN=.57
# Project both front and back corners into the observer's view. Offset the feet
# toward the shadow of the obstacle, not past its geometric end.
func firing_slot(b,normal,side):
	if b.size.y<1.80:return []
	var center=pos2(b.get_center())
	var half=pos2(b.size)*.5
	var depth=abs(half.dot(normal))
	var width=abs(half.dot(side))
	var watcher=pos2(known)
	var observer=watcher-center
	var front=observer.dot(normal)
	if front<=depth+.45:return []
	var along=observer.dot(side)
	var line=-depth-1.0
	var lateral=-INF
	for wall in [-depth,depth]:
		lateral=maxf(lateral,along+(width-along)*(front-line)/(front-wall))
	var rim=center+normal*line+side*lateral
	var out=(rim-watcher).normalized().orthogonal()
	if out.dot(side)<0:out=-out
	var feet=rim-out*.515
	var head=feet+out*LEAN
	if abs(feet.x)>19.15 or feet.y< -36.1 or feet.y>5.0:return []
	if not g.free_zone() and feet.y> -1.25:return []
	if not player_safe(eye(feet),.48) or not player_safe(eye(head),.25):return []
	if Vector2(snap(feet)).distance_to(feet*2.)>1.12:return []
	if blocked(known,eye(head)-Vector3.UP*.22):return []
	if not protects(b,feet,out,known):return []
	return [feet,out]
func protects(b,feet,out,observer):
	for q in [feet+out*.29,feet-out*.18]:
		if b.intersects_segment(observer,Vector3(q.x,.69,q.y))==null:return false
	return b.intersects_segment(observer,Vector3(feet.x+out.x*.23,1.01,feet.y+out.y*.23))!=null
func withdraw():
	locked_at=-1
	aim_set=false
	set_phase(Phase.RETURN,.21)
func approach(short_move=false):
	corner=false
	var p=anchor()
	var target=pos2(known)
	var distance=p.distance_to(target)
	var score=INF
	var best=-1
	var best_cell
	for i in solids.size():
		if i==pick:continue
		var b=solids[i]
		if b.size.y<1.80:continue
		var middle=pos2(b.get_center())
		var to_cam=target-middle
		var half=pos2(b.size)*.5
		var normal=Vector2(sign(to_cam.x),0) if abs(to_cam.x/half.x)>abs(to_cam.y/half.y) else Vector2(0,sign(to_cam.y))
		var r=abs(half.dot(normal))
		var shelter=Vector2(snap(middle-normal*(r+.95)))*.5
		var remaining=shelter.distance_to(target)
		var gain=distance-remaining
		var travel=p.distance_to(shelter)
		if travel<1.25 or remaining<2.8:continue
		if short_move:
			if remaining>10.8 or travel>12.:continue
		elif gain<1.5 or travel>distance+3:continue
		if b.intersects_segment(known,eye(shelter)-Vector3.UP*.32)==null:continue
		for side in [-1,1]:
			var slot=firing_slot(b,normal,normal.orthogonal()*side)
			if slot.is_empty():continue
			var rating=(abs(remaining-6.2) if short_move else abs(gain-7.6)*.74)+travel*.4+randf_range(0.,1.5)
			if side*side_turn>0:rating-=.37
			if rating<score:
				score=rating
				best=i
				best_cell=shelter
				tuck=slot[0]
				lean_out=slot[1]
	if best!=-1:
		pick=best
		corner=true
		plan(best_cell)
		set_phase(Phase.RUN)
		return true
	if not short_move:close_in()
	return false
func close_in():
	var p=anchor()
	corner=false
	var t=pos2(known)
	var diff=(p-t).normalized()
	if diff.length_squared()<0.1:
		diff=Vector2.UP
	var near=t+diff*3.8
	if p.distance_to(t)<3.2:
		near=t+diff.rotated([-1.15,1.15].pick_random())*2.1
	if not g.free_zone():
		near.y=minf(-1.4,near.y)
	if blocked(known,eye(near)):
		near=t+diff*1.14
		if not g.free_zone():
			near.y=minf(-1.35,near.y)
	plan(near)
	repath=.52
	set_phase(Phase.CLOSE)
func follow(dt):
	var p=anchor()
	var initial=p
	var budget=dt*float(g.opt("Speed"))*(4.4 if phase==Phase.SWING else 6.35)
	while not route.is_empty() and budget>0:
		var dest=route[0]
		var gap=p.distance_to(dest)
		p=p.move_toward(dest,budget)
		budget-=gap
		if p.distance_squared_to(dest)<.00001:
			route.remove_at(0)
	var displacement=p-initial
	if displacement.length_squared()>.0000001:
		last_step=displacement.normalized()
		walking=true
		gait+=displacement.length()*4.6
	g.bot.position.x=p.x+shift.x
	g.bot.position.z=p.y+shift.y
func visible_to_player():
	if phase==Phase.DOWN or (phase==Phase.OPEN and door_progress<=.62) or not g.bot.visible:return false
	var p=g.bot.position
	if g.cam.is_position_in_frustum(p) and not blocked(g.cam.position,p):return true
	if g.opt("Head only"):return false
	var chest=g.bot.to_global(Vector3(0,-.46,0))
	return g.cam.is_position_in_frustum(chest) and not blocked(g.cam.position,chest)
func screen_contact(now):
	if visible_to_player():
		if g.seen<0:g.seen=now
	else:
		g.seen=-1
func trigger():
	if phase==Phase.DOWN:return
	var now=Time.get_ticks_usec()
	screen_contact(now)
	if locked_at>=0 and now-locked_at>=range_ms*1000:discharge()
	if not g.gear.consume():return
	g.shots+=1
	g.cooldown=[.23,.075,.105,.35,.82][g.active_weapon]
	g.shoot_fx()
	if g.on_target():
		var prefix=""
		if g.seen>=0 and now>g.seen:
			var ms=(now-g.seen)/1000.0
			g.reaction+=ms/1000.
			attempts+=1
			prefix="%.0f ms  ·  "%ms
		g.hits+=1
		g.hit_mark=.105
		g.reticle.queue_redraw()
		if g.opt("Volume")>0:
			g.audio.volume_db=linear_to_db(g.opt("Volume"))
			g.audio.play()
		feedback=prefix+"Trúng"
		alert=.68
		set_phase(Phase.DOWN,.75)
		marker.visible=false
		g.seen=-1
	else:
		impact()
		if alert<=0:
			feedback="Trượt"
			alert=.24
		# A miss no longer interrupts an armed bot. The shot is a coarse sound cue.
		if since_seen>.3:
			known=g.cam.position.snapped(Vector3(1.75,.5,1.75))
		if phase==Phase.HIDE and keep_angle<=0:limit=minf(limit,age+.16)
	if g.opt("Recoil"):
		g.cam.rotation.x=min(1.4,g.cam.rotation.x+[.018,.008,.012,.023,.042][g.active_weapon])
func tick(dt,simulated_usec=-1):
	var now=Time.get_ticks_usec() if simulated_usec<0 else simulated_usec
	sparks_step(dt)
	trace_left=maxf(0.,trace_left-dt)
	if trace_left<=0:trace.visible=false
	observe(dt)
	age+=dt
	walking=false
	alert=maxf(0,alert-dt)
	actor_flash=maxf(0,actor_flash-dt)
	muzzle.visible=actor_flash>0 and g.opt("Flash")
	aim_dot.visible=phase==Phase.AIM and locked_at>=0
	if aim_dot.visible:
		aim_dot.scale=Vector3.ONE*(.058+.057*clampf((now-locked_at)/(range_ms*1000.0),0,1))
	if phase==Phase.OPEN:
		door_progress=smoothstep(.1,.8,age)
		doors[door].position.y=door_progress*2.98
		if age>=limit:
			approach()
	elif phase==Phase.DOWN:
		if age>=limit:
			enter()
	else:
		if abs(doors[door].position.z-g.bot.position.z)>2.2:
			doors[door].position.y=move_toward(doors[door].position.y,0,dt*4.0)
			marker.visible=false
		match phase:
			Phase.RUN:
				follow(dt)
				if route.is_empty():take_cover()
			Phase.HIDE:
				if age>=limit:
					plan(tuck)
					route.append(tuck)
					set_phase(Phase.SWING)
			Phase.RETURN:
				if age>=limit:
					corner=false
					flank()
			Phase.SWING:
				follow(dt)
				if route.is_empty() or (not corner and age>.16 and can_see()):
					aim()
			Phase.CLOSE,Phase.STRAFE:
				follow(dt)
				repath-=dt
				var distance=anchor().distance_to(pos2(known))
				if route.is_empty() or (phase==Phase.CLOSE and distance<6.3 and age>.23 and clear_fire()):
					aim()
				elif phase==Phase.CLOSE and repath<=0 and route[-1].distance_to(pos2(known))>6.5 and distance>7.:
					close_in()
			Phase.AIM:
				lock_step(now)
	screen_contact(now)
	if alert>0:g.cue.text=feedback
	var dist=pos2(g.bot.position).distance_to(pos2(g.cam.position))
	var state=NAMES[phase]
	if phase==Phase.AIM and limit<=0:
		if locked_at<0 and held_angle:state="Kê góc"
		elif corner and shift.length()>.48:state="Nghiêng trái" if lean_out.dot(pos2(g.bot.basis.x))>0 else "Nghiêng phải"
	var line="%d ms   /   %.1f m   /   %s   /   Bạn %d  •  Bot %d"%[range_ms,dist,state,g.hits,g.late]
	if g.info.text!=line:g.info.text=line
	g.timer_strip.size.x=504*clampf(1.0-(now-locked_at)/(range_ms*1000.0),0,1) if locked_at>=0 else 0.0
	g.info.modulate=Color("ffbc78") if locked_at>=0 else Color.WHITE

func limb(node,a,b):
	var d=b-a
	node.position=a
	node.basis=Basis(Quaternion(Vector3.DOWN,d.normalized())).scaled_local(Vector3(1,d.length()/.295,1))
func animate(dt):
	var root=g.bot
	var feet=anchor()
	var want=lean_out*LEAN if phase==Phase.AIM and corner and limit<=0 else Vector2.ZERO
	var lean_to=shift.move_toward(want,dt*4.25)
	var point=slide(eye(feet),eye(feet+lean_to),.16)
	shift=pos2(point)-feet
	root.position.x=point.x
	root.position.z=point.z
	var toward=known-root.position
	var turn=atan2(toward.x,toward.z)
	var running=walking and phase in [Phase.RUN,Phase.CLOSE,Phase.SWING,Phase.STRAFE]
	if running:
		turn=lerp_angle(turn,atan2(last_step.x,last_step.y),.6 if phase!=Phase.SWING else .18)
	root.rotation.y=lerp_angle(root.rotation.y,turn,clampf(dt*15,0,1))
	var low=phase==Phase.HIDE or (phase==Phase.RUN and route.size()<3)
	crouched=move_toward(crouched,1.0 if low else 0.0,dt*6.0)
	load_pose=move_toward(load_pose,1.0 if phase==Phase.AIM else (.54 if phase==Phase.SWING else 0.0),dt*8.0)
	var fall=smoothstep(.0,.38,age) if phase==Phase.DOWN else 0.0
	var bounce=abs(sin(gait))*.046 if running else 0.0
	root.position.y=LOCK_HEIGHT-.47*crouched+bounce-1.39*fall-.184*shift.length_squared()/(LEAN*LEAN)
	root.rotation.x=-1.49*fall
	var lean_axis=Vector2(cos(root.rotation.y),-sin(root.rotation.y))
	var signed_lean=shift.dot(lean_axis)
	root.rotation.z=-asin(clampf(signed_lean/.98,-.64,.64))
	var shoulder_side=signf(signed_lean) if abs(signed_lean)>.03 else -1.
	var brace=clampf(shift.length()/LEAN,0.,1.)
	var fire_kick=actor_flash/.065
	var distance=max(.40,pos2(toward).length()-.29)
	var pitch=atan2(toward.y+.21,distance)
	rifle.position=Vector3(lerpf(-.132,shoulder_side*.206,brace),-.451+.237*load_pose,.29-fire_kick*.064)
	rifle.rotation=Vector3(.52*(1-load_pose)-pitch*load_pose-fire_kick*.125,lerpf(.33,atan2(-rifle.position.x,distance),load_pose),0)
	if aim_set and phase==Phase.AIM and load_pose>.88:
		var delta=root.to_local(solution)-rifle.position
		rifle.rotation.y=atan2(delta.x,delta.z)
		rifle.rotation.x=-atan2(delta.y,Vector2(delta.x,delta.z).length())-fire_kick*.11
	for j in 2:
		var sign_x=-1 if j==0 else 1
		var step=sin(gait)*sign_x if running else 0.0
		var chain=g.actor_joints[j]
		var swing=step*.69
		var knee=crouched*1.13
		chain[1].position=Vector3(sign_x*.135,-.84,0)
		if brace>.001:
			var hip=Vector3(feet.x,root.position.y-.84+.184*brace*brace,feet.y)+Vector3(lean_axis.x,0,lean_axis.y)*sign_x*.135
			chain[1].position=root.to_local(hip)
		chain[1].rotation.x=-.12-swing-knee
		chain[1].rotation.z=sign_x*(.115+crouched*.18)-root.rotation.z
		chain[2].rotation.x=.22+maxf(0,step)*.93+knee*2
		var shoulder=Vector3(.324*sign_x,-.365,0)
		var palm=rifle.transform*Vector3(0,-.06,.45 if ((j==1)!=(brace>.45 and shoulder_side>0)) else 0.0)
		var elbow=(shoulder+palm)*.5+Vector3(sign_x*.085,-.16+.05*load_pose,-.034)
		limb(limbs[j][0],shoulder,elbow)
		limb(limbs[j][1],elbow,palm)
	g.floor_mat.set_shader_parameter("foot",Vector3(feet.x,1.0,feet.y))
	g.floor_mat.set_shader_parameter("height_scale",clampf(root.position.y/LOCK_HEIGHT,.04,1.03))

