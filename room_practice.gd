extends RefCounted

const Combat=preload("res://combat.gd")
const RADIUS=.19
var game
var g
var style: int
var home: Vector3
var targets: Array[MeshInstance3D]=[]
var lanes: Array[Vector3]=[]
var scores={}
var next_move=[]
var hit_window={}
var choices: Array[Vector3]=[]
var tick_id=-1

func _init(match_game,spawn: Vector3):
	game=match_game
	g=game.g
	style=g.room.drill
	home=spawn
	var facing=Basis(Vector3.UP,g.cam.rotation.y)
	for depth in [6.,9.,12.,15.,18.,3.5,4.5]:
		for side in [0.,-2.,2.,-4.,4.,-6.,6.,-8.,8.]:
			var floor=home+facing*Vector3(side,0.,-depth)
			if g.custom and not g.custom.bounds.grow(-.6).has_point(Vector2(floor.x,floor.z)):continue
			if not g.course.player_safe(floor,.28):continue
			if g.terrain:floor.y=g.ground_y(floor)
			var center=floor+Vector3.UP*1.42
			if not g.course.blocked(home+Vector3.UP*1.50,center):choices.append(center)
	if g.room.around:
		for angle in [PI*.5,-PI*.5,PI]:
			for depth in [4.,8.,12.]:
				var point=home+facing*Vector3(0,0,-depth).rotated(Vector3.UP,angle)
				if g.custom:
					if not g.custom.bounds.grow(-.6).has_point(Vector2(point.x,point.z)):continue
				elif absf(point.x)>19. or point.z>5. or point.z< -36.:continue
				if not g.course.player_safe(point,.28):continue
				if g.terrain:point.y=g.ground_y(point)
				var center=point+Vector3.UP*1.42
				if not g.course.blocked(home+Vector3.UP*1.5,center):choices.append(center)
	for i in g.room.LIMIT:
		if choices.is_empty():break
		var node: MeshInstance3D=g.mesh(g.arena,Vector3.ZERO,Vector3.ONE,Color("fcb85c"),true,true)
		var sphere=SphereMesh.new()
		sphere.radius=RADIUS
		sphere.height=RADIUS*2.
		sphere.material=node.mesh.material
		node.mesh=sphere
		node.visible=false
		targets.append(node)
		var lane_index=floori(i*choices.size()/maxf(1.,game.units.size())) if g.room.around else i
		lanes.append(choices[mini(lane_index,choices.size()-1)])
		next_move.append(0.)

func simulate(dt: float):
	for i in targets.size():
		var target=targets[i]
		if i>=game.units.size():
			target.hide()
			continue
		if style==0:
			if game.elapsed>=next_move[i]:
				move_flick(i)
		else:
			var beat=game.elapsed+i*.69
			var lane=lanes[i]
			var window=fposmod(beat,2.4)
			var movement=Vector3(sin(beat*1.9)*.72,cos(beat*2.3)*.13,0.)
			if style==2:
				var reveal=smoothstep(1.36,1.63,window)*(1.-smoothstep(2.10,2.4,window))
				movement=Vector3((1.-reveal)*(.60 if i%2==0 else -.60),0.,0.)
			var goal=lane+movement
			target.position=goal if not g.course.blocked(home+Vector3.UP*1.5,goal) else lane
			target.visible=style==1 or (window>1.36 and floori(beat/2.4)!=hit_window.get(i,-1))
	if style!=1:return
	for pawn in game.units.values():
		if pawn.body.hp<=0 or not pawn.down(9) or pawn.busy() or not pawn.body.can_attack() or pawn.c.blade.active() or pawn.clip[pawn.gun]<=0:continue
		var origin=pawn.eye()
		var axis=-Basis.from_euler(pawn.view()).z
		var limit=INF
		for other in game.units.values():
			if other!=pawn and other.body.hp>0:limit=minf(limit,other.c.fight.ray(other.c,false,origin,axis)[1])
		if ray(pawn.c,origin,axis,limit)[0]>=0:scores[pawn.id]=scores.get(pawn.id,0.)+dt

func move_flick(index: int):
	var target=targets[index]
	choices.shuffle()
	var best=choices[0]
	for candidate in choices:
		if candidate.distance_squared_to(target.position)<1. or occupied(candidate,index):continue
		best=candidate
		break
	target.position=best
	target.visible=true
	next_move[index]=game.elapsed+2.4

func occupied(point: Vector3,index: int) -> bool:
	var view=home+Vector3.UP*1.5
	var bearing=(point-view).normalized()
	for i in targets.size():
		if i==index or not targets[i].visible:continue
		var other=targets[i].position
		if other.distance_squared_to(point)<.65 or bearing.dot((other-view).normalized())>.996:return true
	return false

func ray(shooter,origin: Vector3,direction: Vector3,limit: float) -> Array:
	var index=-1
	for i in targets.size():
		var target=targets[i]
		if not target.visible:continue
		var point=target.position
		var distance=Combat.capsule(origin,direction,point,point,RADIUS)
		if distance>=limit or shooter.blocked(origin,origin+direction*distance):continue
		index=i
		limit=distance
	return [index,limit]

func hit(id: int,index: int):
	if style==1:return
	scores[id]=scores.get(id,0)+1
	if style==0:move_flick(index)
	else:
		hit_window[index]=floori((game.elapsed+index*.69)/2.4)
		targets[index].visible=false
	if id==g.room.uid:
		g.hit_mark=.14
		g.reticle.queue_redraw()

func score_text(id: int) -> String:
	return ("%.1f s bám"%scores.get(id,0.)) if style==1 else ("%d trúng bia"%scores.get(id,0))

func frame() -> Array:
	var points=PackedVector3Array()
	var visible_bits=0
	for i in targets.size():
		points.append(targets[i].position)
		if targets[i].visible:visible_bits|=1<<i
	return ["drill",g.room.epoch,game.host_tick,points,visible_bits,scores]

func apply(packet: Array):
	if packet[2]<=tick_id:return
	tick_id=packet[2]
	var points: PackedVector3Array=packet[3]
	if points.size()!=targets.size():return
	for i in targets.size():
		targets[i].position=points[i]
		targets[i].visible=bool(packet[4]&(1<<i))
	if game.me and style!=1 and packet[5].get(game.me.id,0)>scores.get(game.me.id,0):
		g.hit_mark=.14
		g.reticle.queue_redraw()
	scores=packet[5]
