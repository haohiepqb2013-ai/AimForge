extends SceneTree
const Motion=preload("res://net_motion.gd")
const WALL=AABB(Vector3(0,-1,0),Vector3(8,4,8))
const ROUTE=[Vector3(-5,0,4),Vector3(-.39,0,4),Vector3(-.39,0,4),
	Vector3(-.39,0,-.39),Vector3(4,0,-.39),Vector3(-.39,0,-.39),
	Vector3(-.39,0,4),Vector3(-5,0,4)]
func path(t):
	var u=fposmod(t,7.)
	return ROUTE[int(u)].lerp(ROUTE[int(u)+1],u-int(u))
func test(fps,bot,seed_id,terrain=false):
	var rng=RandomNumberGenerator.new()
	rng.seed=seed_id
	var packets=[]
	var remain=0.
	var seq=0
	var pose_time=0.
	var next=0.
	for i in 42*fps:
		var t=float(i)/fps
		if t>=next:
			pose_time=t
			next+=1./24.
		remain-=1./fps
		if remain>0.:continue
		remain=Motion.schedule(remain,true)
		seq+=1
		var arrival=t+.035+rng.randf_range(-.01,.025)+(.09 if seq%37==0 else 0.)
		if rng.randf()>.03:packets.append([arrival,seq,path(pose_time if bot else t)])
	packets.sort_custom(func(a,b):return a[0]<b[0])
	var m=Motion.new()
	var course={"g":{"terrain":null},"solids":[WALL]}
	if terrain:
		var world=preload("res://terrain.gd").new()
		world.boxes.append(WALL)
		course.g.terrain=world
	var idx=0
	var prev=Vector3.ZERO
	var step=Vector3.ZERO
	var groups=[[],[],[],[],[]]
	var violations=0
	for i in 2520:
		var now=i/60.
		while idx<packets.size() and packets[idx][0]<=now:
			var row=packets[idx]
			m.push(row[1],row[2],now)
			idx+=1
		if m.times.is_empty():continue
		var point=m.sample_remote(1./60.,true,course)
		var delta=point-prev
		if i>=420:
			var phase=fposmod(now,7.)
			var error=point.distance_to(path(now))*100.
			groups[0].append(error)
			groups[1].append((delta-step).length()*100.)
			if phase>=1 and phase<1.35:groups[2].append(error)
			if phase>=4 and phase<4.35:groups[3].append(error)
			if (phase>=3 and phase<3.35) or (phase>=5 and phase<5.35):groups[4].append(error)
			if terrain:
				if not course.g.terrain.clear_body(point,1.65,.38):violations+=1
			elif WALL.grow(.37999).has_point(point):violations+=1
		prev=point
		step=delta
	var result=[]
	for group in groups:
		group.sort()
		result.append(snappedf(group[int(.95*(group.size()-1))],.001))
	result.append(violations)
	return result
func _initialize():
	for fps in [30,47,60,75,120]:
		for bot in [false,true]:
			var rows=[]
			for k in 3:
				var sample=test(fps,bot,915220+k)
				assert(sample[5]==0)
				rows.append(sample)
			var values=[]
			for j in 6:
				var col=[rows[0][j],rows[1][j],rows[2][j]]
				col.sort()
				values.append(col[1])
			print(fps," ", "bot" if bot else "ally"," ",values)
	for bot in [false,true]:
		var result=test(47,bot,915220,true)
		assert(result[5]==0)
		print("TERRAIN ",bot," ",result)
	quit()
