extends RefCounted
# One observation per scored trial or legacy block. Uncertainty is descriptive.
const NAMES={"flick":"Vẩy tâm","track":"Bám mục tiêu","aim":"Đặt tâm","stop":"Dừng bắn","react":"Phản xạ","peek":"Ló góc","hold":"Giữ góc","decide":"Quyết định"}
const LAB={"micro":"flick","medium":"flick","wide":"flick","smooth":"track","reactive":"track","peripheral":"react"}
const SCHOOL=["aim","stop","peek","peek","hold","decide","peek"]
const TASK={"flick":"medium","track":"smooth","react":"peripheral","stop":"stop","aim":0,"peek":2,"hold":4,"decide":5}

static func add(pool,key,date,score):
	if pool.has(key) and is_finite(float(score)) and score>=0:
		pool[key].append([date,clampf(score,0.,100.),pool[key].size()])

static func observations(cfg,game,now):
	var pool={}
	for k in NAMES:pool[k]=[]
	for row in cfg.get_value("coach","log",[]):
		if row.get("game",-1)!=game or row.date>now:continue
		var key=LAB.get(row.key,"") if row.cat=="lab" else (row.key if row.cat=="move" else "")
		for point in row.get("points",[row.score]):add(pool,key,row.date,point)
	var history=cfg.get_value("peek_school","history",[]).duplicate()
	history.reverse()
	for row in history:
		if row.profile!=game or row.date>now or row.level<1 or row.level>7:continue
		add(pool,SCHOOL[row.level-1],row.date,100.*int(row.data.ok))
	return pool

static func week(date):
	return int(floor((Time.get_unix_time_from_datetime_string(date)/86400.+3.)/7.))

static func aggregate(pool,now):
	var out={}
	var current=week(now)
	for key in pool:
		for point in pool[key]:
			var back=current-week(point[0])
			if back<0 or back>7:continue
			var cell=out.get_or_add([key,back],[0.,0])
			cell[0]+=point[1]
			cell[1]+=1
	return out

# Rolling summaries survive the 140-round school and 30-point block limits.
# Seed once from retained observations, before the caller appends a new row.
static func chart(cfg,game,now):
	var archive=cfg.get_value("coach","weeks_"+str(game),{})
	if archive.is_empty():return aggregate(observations(cfg,game,now),now)
	var out={}
	var current=week(now)
	for index in archive:
		var back=current-index
		if back<0 or back>7:continue
		for key in archive[index]:out[[key,back]]=archive[index][key]
	return out

static func record(cfg,game,date,key,points):
	if not NAMES.has(key) or points.is_empty():return
	var field="weeks_"+str(game)
	var archive=cfg.get_value("coach",field,{})
	var current=week(date)
	if archive.is_empty():
		var old=aggregate(observations(cfg,game,date),date)
		for pair in old:
			var bucket=archive.get_or_add(current-pair[1],{})
			bucket[pair[0]]=old[pair]
	for index in archive.keys():
		if index<current-7:archive.erase(index)
	var latest=archive.get_or_add(current,{})
	var cell=latest.get_or_add(key,[0.,0])
	for score in points:
		if is_finite(float(score)) and score>=0:
			cell[0]+=clampf(score,0.,100.)
			cell[1]+=1
	if not cell[1]:latest.erase(key)
	cfg.set_value("coach",field,archive)

static func profile(cfg,game,now):
	var pool=observations(cfg,game,now)
	var out={}
	for k in NAMES:
		var a=pool[k]
		# Merge movement and academy histories, keeping ties deterministic.
		a.sort_custom(func(x,y):return x[2]<y[2] if x[0]==y[0] else x[0]<y[0])
		a=a.slice(maxi(0,a.size()-30))
		var n=a.size()
		var total=0.
		var pass_count=[0,0]
		for j in n:
			total+=a[j][1]
			if j>=n-10 and a[j][1]>=70:pass_count[int(j>=n-5)]+=1
		var diff=0
		if n>=10:
			if pass_count.min()>=4:diff=1
			elif pass_count.max()<3:diff=-1
		var score=total/n if n else -1.
		var date=a.back()[0] if n else ""
		var days=int((Time.get_unix_time_from_datetime_string(now)-Time.get_unix_time_from_datetime_string(date))/86400.) if n else 0
		# Bounded score scale. Not a confidence interval.
		out[k]={"score":score,"n":n,"uncertainty":50./sqrt(maxi(n,1)),"date":date,"days":days,"difficulty":diff}
	return out

static func priority(m):
	return (100.-m.score+minf(m.days*2.,18.)+m.uncertainty*.2) if m.n else 115.

static func pick(model,keys):
	var best=keys[0]
	for k in keys:
		if priority(model[k])>priority(model[best]):best=k
	return best

static func block(model,key,seconds,reason,initial=false):
	var id=TASK[key]
	var m=model[key]
	var difficulty=0 if initial else m.difficulty
	if key=="track" and difficulty>0:id="reactive"
	if key=="flick" and difficulty>0:id="wide"
	if key=="peek" and difficulty>0:id=3
	var info="chưa có mẫu" if not m.n else "%.0f/100, %d mẫu, cách %d ngày"%[m.score,m.n,m.days]
	return {"type":"school" if id is int else ("move" if key=="stop" else "lab"),"key":id,"skill":key,"secs":seconds,"difficulty":difficulty,"reason":reason+" · "+info}

static func build(cfg,game,date,minutes):
	var model=profile(cfg,game,date)
	var steps=[]
	if minutes==8:
		for k in ["flick","aim","track","stop","react","peek","decide","hold"]:
			steps.append(block(model,k,60,"Đánh giá đầu vào",true))
	else:
		var unit=minutes*6
		var core=pick(model,["peek","hold"])
		var weak=pick(model,["flick","track","aim","stop","decide"])
		var warm="track" if weak=="flick" else "flick"
		steps.append(block(model,warm,unit,"Khởi động"))
		steps.append(block(model,core,2*unit,"Ôn góc theo điểm và ngày tập"))
		steps.append(block(model,weak,int(2.5*unit),"Ưu tiên kỹ năng bổ trợ yếu hoặc lâu chưa tập"))
		steps.append(block(model,"react",int(2.5*unit),"Luyện phản xạ sau khi đổi bài"))
		steps.append({"type":"duel","key":"duel","secs":2*unit,"reason":"Áp dụng các kỹ năng vừa tập trong Duel"})
	return {"version":2,"game":game,"date":date,"minutes":minutes,"steps":steps,"index":0}
