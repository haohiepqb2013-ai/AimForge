extends RefCounted
# Each wave is a balanced design. Columns at a given index share a seed.
const REPS=300

static func initial(base:float,minimum:float,maximum:float)->Array:
	var a=maxf(minimum,base*.5)
	var b=minf(maximum,base*2.)
	if a>=b:a=minimum
	if a>=b:return []
	var levels=[]
	for i in 5:levels.append(exp(lerpf(log(a),log(b),i/4.)))
	if base>=a and base<=b:
		var nearest=0
		for i in 5:
			if absf(log(levels[i]/base))<absf(log(levels[nearest]/base)):nearest=i
		levels[nearest]=base
	return levels

static func utility(t:Dictionary,drill:String)->float:
	if drill=="smooth":return t.tot
	if drill=="reactive":
		var reaction=.5 if is_nan(t.rt) else clampf(1.-t.rt/600.,0.,1.)
		return .8*t.tot+20.*reaction
	if not t.hit:return 0.
	return 30.*int(t.shots==1)+25.*clampf(1.-t.time/1800.,0.,1.)+25.*clampf(t.bits/12.,0.,1.)+20.*(1.-(t.over+t.under)/100.)

static func mean(a:Array)->float:
	var s=0.
	for v in a:s+=v
	return s/maxi(1,a.size())

static func sd(a:Array)->float:
	var m=mean(a)
	var ss=0.
	for v in a:ss+=(v-m)*(v-m)
	return sqrt(ss/maxi(a.size()-1,1))

# Least squares in centered log distance, with a constrained vertex.
static func vertex(x:Array,y:Array)->float:
	var center=mean(x)
	var xx=0.
	var xxx=0.
	var xxxx=0.
	var xy=0.
	var xxy=0.
	var m=mean(y)
	for i in x.size():
		var u=x[i]-center
		xx+=u*u
		xxx+=u*u*u
		xxxx+=u*u*u*u
		xy+=u*(y[i]-m)
		xxy+=u*u*(y[i]-m)
	var det=xx*(xxxx-xx*xx/x.size())-xxx*xxx
	if det<=1e-12:return x[y.find(y.max())]
	var a=(xx*xxy-xxx*xy)/det
	var b=(xy-a*xxx)/xx
	if a>=-.00001:return x[y.find(y.max())]
	return clampf(center-b/(2.*a),x.min(),x.max())

# waves: [{cm: {drill: [utility per scored trial]}}]
static func estimate(waves:Array,weights:Dictionary,base:float,seed_value:int)->Dictionary:
	var rng=RandomNumberGenerator.new()
	rng.seed=seed_value
	var all={}
	var by_cm={}
	for wave in waves:
		for cm in wave:
			var merged=by_cm.get_or_add(cm,{})
			for d in weights:
				all.get_or_add(d,[]).append_array(wave[cm][d])
				merged.get_or_add(d,[]).append_array(wave[cm][d])
	var levels=by_cm.keys()
	levels.sort()
	var x=[]
	var y=[]
	var uncertainty=[]
	var norm={}
	for d in weights:norm[d]=weights[d]/maxf(5.,sd(all[d]))
	for cm in levels:
		x.append(log(cm))
		var score=0.
		var error=0.
		for d in weights:
			var a=by_cm[cm][d]
			score+=norm[d]*(mean(a)-mean(all[d]))
			error+=pow(norm[d]*sd(a),2)/a.size()
		y.append(score)
		uncertainty.append(sqrt(error))
	var peak=vertex(x,y)
	var peaks=[]
	var columns=[]
	for wave in waves:
		for d in weights:
			var ids=PackedInt32Array()
			var rows=[]
			for cm in wave:
				ids.append(levels.find(cm))
				var factor=norm[d]/by_cm[cm][d].size()
				var row=PackedFloat64Array()
				for value in wave[cm][d]:row.append(value*factor)
				rows.append(row)
			columns.append([ids,rows])
	for rep in REPS:
		var scores=[]
		scores.resize(x.size())
		scores.fill(0.)
		for col in columns:
			var ids:PackedInt32Array=col[0]
			var rows:Array=col[1]
			var n:int=rows[0].size()
			var picks=PackedInt32Array()
			for j in n:picks.append(rng.randi_range(0,n-1))
			for k in ids.size():
				var row:PackedFloat64Array=rows[k]
				var total=0.
				for pick in picks:total+=row[pick]
				scores[ids[k]]+=total
		peaks.append(vertex(x,scores))
	peaks.sort()
	var lower=peaks[7]
	var upper=peaks[292]
	var span=upper-lower
	var contrast=y.max()-y.min()
	var flat=contrast<.18
	var edge=peak<=x[0]+.001 or peak>=x[-1]-.001
	var noisy=span>.55 or contrast<2.*mean(uncertainty)
	var reason="Đỉnh nằm ở biên" if edge else "Khoảng ước lượng rộng"
	if flat:reason="Điểm gần bằng nhau"
	elif noisy:reason="Dữ liệu nhiễu, cần đo thêm"
	elif not edge:reason="Đỉnh nằm trong vùng đã thử"
	var ok=not flat and not noisy and not edge and levels.size()>=4
	var confidence="Thấp"
	if ok:confidence="Cao" if span<.18 and waves.size()>1 else "Vừa"
	var best=exp(peak)
	var keep=not ok or (base>=exp(lower) and base<=exp(upper))
	if ok and keep:reason="Mức gốc thuộc khoảng ước lượng"
	return {"levels":levels,"scores":y,"peak":best,"lower":exp(lower),"upper":exp(upper),
		"proposal":base if keep else best,"flat":flat,"ok":ok,"edge":edge,"confidence":confidence,
		"reason":reason,"uncertain":levels[uncertainty.find(uncertainty.max())]}

static func refine(r:Dictionary,minimum:float,maximum:float)->Array:
	var p=r.peak
	var extra=r.uncertain
	if r.edge:extra=p*(.66 if is_equal_approx(p,float(r.levels[0])) else 1.5)
	var out=[]
	for v in [p*.87,p,p*1.15,extra,r.uncertain]:
		var cm=clampf(v,minimum,maximum)
		if not out.has(cm):out.append(cm)
	return out
