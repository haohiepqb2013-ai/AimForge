extends RefCounted
const SKILLS=["micro_far","peripheral","close_track"]
const RESAMPLES=1200
const MIN_GAIN=2.

# Positions are degrees relative to the centred sight. Leave a margin for the ball.
static func common_limit(narrow:float,radius:float)->float:
	return narrow*.5-radius-1.

static func extra_angle(narrow:float,wide:float,radius:float,index:int,n:int)->float:
	return lerpf(narrow*.5+radius+.15,wide*.5-radius-.15,(index+.5)/n)

static func fits(angle:float,radius:float,h:float)->bool:
	return absf(angle)+radius<=h*.5

static func paired(data:Dictionary,base:String,seed_value:int)->Dictionary:
	var rng=RandomNumberGenerator.new()
	rng.seed=seed_value
	var rows={}
	var chosen=base
	var best=0.
	var tail=floori(.025*RESAMPLES/maxi(1,data.size()-1))
	for tag in data:
		var row={"gain":0.,"low":0.,"high":0.,"rounds":[0.,0.],"available":0,"seen":0,"probes":0,"total":0.}
		var deltas=[]
		for d in SKILLS:
			var samples=data[tag][d]
			var n=int(samples.size()/2.)
			var score=0.
			for round_id in 2:
				var diff=PackedFloat64Array()
				for j in n:
					var i=round_id*n+j
					var value=samples[i].score
					var change=value-data[base][d][i].score
					score+=value/(2.*n)
					row.rounds[round_id]+=change/(3.*n)
					diff.append(change/(6.*n))
				deltas.append(diff)
			row[d]=score
			row.total+=score/3.
		for t in data[tag].get("coverage",[]):
			row.probes+=1
			if t.available:
				row.available+=1
				row.seen+=t.hit
		rows[tag]=row
		if tag==base:continue
		row.gain=(row.rounds[0]+row.rounds[1])*.5
		var boot=PackedFloat64Array()
		for b in RESAMPLES:
			var gain=0.
			for diffs in deltas:
				var size=diffs.size()
				for j in size:gain+=diffs[rng.randi_range(0,size-1)]
			boot.append(gain)
		boot.sort()
		row.low=boot[tail]
		row.high=boot[RESAMPLES-1-tail]
		if row.low>0. and row.gain>=MIN_GAIN and row.rounds.min()>0. and row.gain>best:
			chosen=tag
			best=row.gain
	return {"rows":rows,"chosen":chosen,"base":base}
