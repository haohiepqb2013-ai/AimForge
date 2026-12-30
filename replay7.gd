extends SceneTree
const Motion=preload("res://net_motion.gd")

func path_at(t,bot):
	return Vector3(3.*sin(t*1.8),0,1.1*sin(t*2.4)) if bot else Vector3(4.*sin(t*1.1),0,.6*cos(t*2.))

func p95(a):
	a.sort()
	return snappedf(a[int(.95*(a.size()-1))],.01)

func trial(fps,bot,modern,seed_value):
	var rng=RandomNumberGenerator.new()
	rng.seed=seed_value
	var packets=[]
	var remaining=0.
	var seq=0
	for i in fps*45:
		var t=float(i)/fps
		remaining-=1./fps
		if remaining>0.:continue
		seq+=1
		remaining=Motion.schedule(remaining,modern)
		var arrival=t+.035+rng.randf_range(-.01,.025)+(.09 if seq%37==0 else 0.)
		if rng.randf()>.03:packets.append([arrival,seq,path_at(t,bot)])
	packets.sort_custom(func(a,b):return a[0]<b[0])
	var m=Motion.new()
	m.trial=modern
	m.smooth_clock=false
	var idx=0
	var prev=Vector3.ZERO
	var step=Vector3.ZERO
	var errors=[]
	var jitter=[]
	var lag=[]
	for frame in 45*60:
		var now=frame/60.
		while idx<packets.size() and packets[idx][0]<=now:
			var p=packets[idx]
			m.push(p[1],p[2],now)
			idx+=1
		if m.times.is_empty():continue
		var pos=m.sample_remote(1./60.)
		var delta=pos-prev
		if now>2:
			errors.append(100.*pos.distance_to(path_at(now,bot)))
			jitter.append(100.*(delta-step).length())
			lag.append((m.times.back()-m.cursor)*1000.)
		prev=pos
		step=delta
	return [seq,p95(errors),p95(jitter),p95(lag)]

func _initialize():
	for fps in [30,47,50,60,75,120]:
		for bot in [false,true]:
			for modern in [false,true]:
				var rows=[]
				for k in 3:rows.append(trial(fps,bot,modern,915220+k))
				var result=[]
				for j in 4:
					var values=[rows[0][j],rows[1][j],rows[2][j]]
					values.sort()
					result.append(values[1])
				print(fps," ", "bot" if bot else "ally"," ", "B" if modern else "A"," ",result)
	var m=Motion.new()
	m.push(4,Vector3.ZERO)
	m.push(3,Vector3.ONE)
	assert(m.latest_tick==4 and m.positions.size()==1)
	m.push(6,Vector3.ONE*5.)
	assert(m.positions.size()==1)
	print("REPLAY7_OK")
	quit()
