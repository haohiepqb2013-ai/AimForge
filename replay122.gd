extends SceneTree
const Motion=preload("res://net_motion.gd")

func path(t,bot):
	var x=3.*sin(1.8*t) if bot else 4.*sin(1.1*t)
	return Vector3(x,0.,1.1*sin(t*2.4) if bot else .6*cos(t*2.))

func percentile(a):
	a.sort()
	return a[int(.95*(a.size()-1))]

func run_case(fps,bot,version,seed_id):
	var rng=RandomNumberGenerator.new()
	rng.seed=seed_id
	var queue=[]
	var remaining=0.
	var tick=0
	var next_bot=0.
	var last_bot=0.
	for i in 30*fps:
		var now=float(i)/fps
		if now>=next_bot:
			last_bot=now
			next_bot+=1./24.
		remaining-=1./fps
		if remaining>0.:continue
		tick+=1
		remaining=Motion.schedule(remaining,version!=0)
		var arrival=now+.035+rng.randf_range(-.010,.025)+(.09 if tick%37==0 else 0.)
		if rng.randf()>.03:queue.append([arrival,tick,path(last_bot if bot else now,bot)])
	queue.sort_custom(func(a,b):return a[0]<b[0])
	var motion=Motion.new()
	motion.trial=version!=0
	motion.smooth_clock=version==2
	var idx=0
	var prev=Vector3.ZERO
	var step=Vector3.ZERO
	var errors=[]
	var jitter=[]
	for i in 1800:
		var t=i/60.
		while idx<queue.size() and queue[idx][0]<=t:
			var packet=queue[idx]
			motion.push(packet[1],packet[2],t)
			idx+=1
		if motion.times.is_empty():continue
		var point=motion.sample_remote(1./60.)
		var delta=point-prev
		if t>2.:
			errors.append(100.*point.distance_to(path(t,bot)))
			jitter.append(100.*(delta-step).length())
		prev=point
		step=delta
	return [tick,percentile(errors),percentile(jitter)]

func _initialize():
	check_edges()
	for fps in [30,47,50,60,75,120]:
		for bot in [false,true]:
			for v in 3:
				var runs=[]
				for k in 3:runs.append(run_case(fps,bot,v,915220+k))
				var result=[]
				for j in 3:
					var col=[runs[0][j],runs[1][j],runs[2][j]]
					col.sort()
					result.append(snappedf(col[1],.001))
				print("SIM ",fps," ", "bot" if bot else "ally"," ",v," ",result)
	print("SIM122_OK")
	quit()

func check_edges():
	var m=Motion.new()
	for k in 18:
		m.push(k,Vector3(.16*k,0,0),k/30.,[deg_to_rad(179 if k%2 else -179)])
		m.sample_remote(1./30.)
	assert(absf(m.visual(0,0.,true))>3.)
	m.push(15,Vector3.ONE*50.)
	assert(m.latest_tick==17)
	var last=m.positions.back()
	for i in 60:m.sample_remote(1./60.)
	assert(m.drawn.distance_to(last)<.001)
	for k in range(18,26):
		m.push(k,last+Vector3.UP*(k-17)*.1)
		var point=m.sample_remote(1./30.,false)
		assert(point.y<=m.positions.back().y and absf(point.x-last.x)<.001)
	m.push(26,Vector3.ONE*20.)
	assert(m.sample_remote(.016)==Vector3.ONE*20.)
	m.clear()
	assert(m.positions.is_empty() and m.filtered.is_empty() and m.history.is_empty())
	print("STOP_GAP_CLIMB_WARP_OK")
