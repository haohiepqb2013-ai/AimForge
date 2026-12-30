extends SceneTree
const R=preload("res://calibration_region.gd")
const W=preload("res://lab.gd").WEIGHTS[0]
const N=40
const BASE=40.
var rng=RandomNumberGenerator.new()
var used=0
var optimum=30.
var flat=false

# Synthetic response model. Practice ramps up, fatigue increases late.
func sample_at(cm,d,progress):
	used+=1
	var e=0. if flat else log(BASE/optimum)-log(BASE/cm)
	var ability=clampf(.85-.50*e*e+.08*(1.-exp(-6.*progress))-.11*progress*progress+rng.randfn(0.,.095),0.,1.)
	var miss=rng.randfn(-.1-1.3*e,.62)
	var first=rng.randf()<ability
	var hit=first or rng.randf()<.85
	var ms=350.+(1.-ability)*800.
	var t={"tot":ability*100.,"rt":140.+300.*(1.-ability),"time":ms,"hit":int(hit),
		"shots":1 if first else 2,"bits":4400./ms,"over":100.*int(miss>.45),"under":100.*int(miss<-.45)}
	return t

func old(deep=false):
	used=0
	var lo=.6
	var hi=1.6
	var any=false
	var rounds=6 if deep else 3
	var warm=3 if deep else 1
	var count=15 if deep else 5
	for i in rounds:
		var mid=sqrt(lo*hi)
		var over=0.
		var under=0.
		for d in ["micro","medium","wide"]:
			for j in count:
				var t=sample_at(BASE/mid,d,float(used)/(count*3*rounds))
				if j>=warm:
					over+=W[d]*t.over*.01
					under+=W[d]*t.under*.01
		any=any or over+under>0.
		var bias=(over-under)/maxf(over+under,.001)
		if bias>0.:hi=lerpf(hi,mid,.7)
		elif bias<-.4:lo=lerpf(lo,mid,.7)
		else:
			lo=lerpf(lo,mid,.35)
			hi=lerpf(hi,mid,.35)
		if hi/lo<=1.1:break
	return BASE/sqrt(lo*hi) if any else BASE

func modern(balanced=false):
	used=0
	var levels=R.initial(BASE,10.,100.)
	var waves=[]
	var result={}
	for iteration in (2 if balanced else 1):
		var wave={}
		for cm in levels:wave[cm]={}
		for d in W:
			for i in range(levels.size()-1,0,-1):
				var k=rng.randi_range(0,i)
				var swap=levels[i]
				levels[i]=levels[k]
				levels[k]=swap
			for repeat in 2:
				for cm in levels:
					var n=(3 if d in ["reactive","smooth"] else 4)*(2 if balanced else 1)
					for j in n+2:
						var t=sample_at(cm,d,used/(910. if balanced else 280.))
						if j>=2:wave[cm].get_or_add(d,[]).append(R.utility(t,d))
				levels.reverse()
		waves.append(wave)
		result=R.estimate(waves,W,BASE,rng.randi())
		if result.flat:break
		levels=R.refine(result,10.,100.)
	return result

func _initialize():
	if not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	for scenario in [false,true]:
		flat=scenario
		var error=[0.,0.,0.]
		var changes=[0,0]
		var trials=[0,0]
		for i in N:
			optimum=[24.,32.,48.,64.][i%4]
			rng.seed=915220+i
			var prior=old()
			trials[0]+=used
			rng.seed=915220+i
			var result=modern()
			trials[1]+=used
			error[0]+=absf(prior-optimum)/N
			error[1]+=absf(result.peak-optimum)/N
			error[2]+=absf(result.proposal-optimum)/N
			changes[0]+=int(absf(prior/BASE-1.)>.0005)
			changes[1]+=int(absf(result.proposal/BASE-1.)>.0005)
			assert(is_finite(result.peak) and result.lower<=result.upper)
		print("VIRTUAL ",N," flat=",flat," errors=",error if not flat else []," changes=",changes," trials=",trials)
	for scenario in [false,true]:
		flat=scenario
		var errors=[0.,0.,0.]
		var counts=[0,0]
		var moved=[0,0]
		for i in N:
			optimum=[24.,32.,48.,64.][i%4]
			rng.seed=915220+i
			var deep=old(true)
			counts[0]+=used
			rng.seed=915220+i
			var adaptive=modern(true)
			counts[1]+=used
			errors[0]+=absf(deep-optimum)/N
			errors[1]+=absf(adaptive.peak-optimum)/N
			errors[2]+=absf(adaptive.proposal-optimum)/N
			moved[0]+=int(absf(deep/BASE-1.)>.0005)
			moved[1]+=int(absf(adaptive.proposal/BASE-1.)>.0005)
		print("DEEP_ADAPTIVE flat=",flat," errors=",errors if not flat else []," changes=",moved," trials=",counts)
	var wave={}
	for cm in [20.,30.,40.,60.,80.]:wave[cm]={"d":[50.,50.,50.,50.]}
	var equal=R.estimate([wave],{"d":1.},BASE,5)
	assert(equal.flat and equal.proposal==BASE)
	for cm in wave:wave[cm].d.fill(cm)
	var edge=R.estimate([wave],{"d":1.},BASE,6)
	assert(edge.edge and R.refine(edge,10.,120.).max()>80.)
	assert(R.initial(40.,10.,29.).max()<=29.001)
	print("VIRTUAL_FLAT_EDGE_PAD_OK")
	quit()
