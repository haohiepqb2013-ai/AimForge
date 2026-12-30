extends RefCounted

# Local calendar dates, independent of the time of day and DST offsets.
static func day(date:String)->int:
	return int(Time.get_unix_time_from_datetime_string(date+"T00:00:00")/86400)

static func date_for(n:int)->String:
	return Time.get_date_string_from_unix_time(n*86400)

static func same_pair(a:Array,b:Array)->bool:
	return a.size()==2 and b.size()==2 and absf(a[0]-b[0])<.0005 and is_equal_approx(float(a[1]),float(b[1]))

static func matches(a:Dictionary,b:Dictionary)->bool:
	if a.get("protocol",0)!=4 or b.get("protocol",0)!=4:return false
	if a.ctx[0]!=b.ctx[0] or a.ctx[1]!=b.ctx[1]:return false
	if a.ctx[0]==3 and not is_equal_approx(a.ctx[2],b.ctx[2]):return false
	return a.size_px==b.size_px and is_equal_approx(a.aspect,b.aspect) and a.level==b.level and a.weight==b.weight and same_pair(a.old,b.old) and same_pair(a.test,b.test)

# One vote per date. Require both most recent dates to pass, including repeats.
static func evaluate(rows:Array,latest:Dictionary,due:int=0)->Dictionary:
	var days={}
	var seen={}
	var latest_day=day(latest.date)
	for r in rows:
		if not matches(latest,r) or r.short or r.unstable:continue
		var n=day(r.date)
		if n>latest_day or seen.has(r.session):continue
		seen[r.session]=true
		var d=days.get_or_add(n,{"date":r.date,"pass_day":true,"gain":0.,"count":0})
		d.count+=1
		d.gain+=(r.v2.gain-d.gain)/d.count
		d.pass_day=d.pass_day and r.v2.gain>=2. and r.v2.ci95[0]>0.
	var dates=days.keys()
	dates.sort()
	dates.reverse()
	var out={"ok":false,"count":dates.size(),"recent":[],"status":"Tạm thời"}
	for i in mini(2,dates.size()):out.recent.append(days[dates[i]])
	if latest.unstable or latest.short:
		out.status="Cần đo lại"
	elif same_pair(latest.old,latest.test):
		out.status="Giữ mức gốc"
	elif latest_day<due:
		out.status="Đang thích nghi"
	elif dates.size()>=2:
		out.ok=days[dates[0]].pass_day and days[dates[1]].pass_day
		out.status="Đề xuất đổi" if out.ok else "Chưa ổn định"
	return out
