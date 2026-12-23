extends RefCounted
# Offline paired comparisons. Only the final explicit Apply button writes both settings.
const STEPS=["Độ nhạy","Góc nhìn","Tinh chỉnh","Đối chứng"]
const LEVELS=["Nhanh","Cân bằng","Chuyên sâu"]
var g
var stage=0
var level=0
var baseline=[]
var pair=[]
var current=[]
var pool=[]
var jobs=[]
var rounds=[]
var trial=0
var part=0
var seconds=7.
var warmup=false
var practice=false
var rng=RandomNumberGenerator.new()
var confirmed=false
var message=""
var matches=0
var usable=0
var veil
var intro_time=0.
var previous_look=Vector3.ZERO
var laser_ready=false
var screen_progress
var step_text
var run_seed=0
var no_data=false
var redo=[]
var all_jobs=[]
var practice_scores=[]
func _init(game):
	g=game
func read_current():
	return [float(g.opt("Sensitivity")),int(g.opt("FOV"))]
func is_tracking():
	return part==2
func cm_for(v):
	return 914.4/(g.opt("DPI")*g.rate(g.opt("Game"),v))
func format_sen(s):
	return ("%.3f"%s)+("%" if g.opt("Game")==4 else "")
func heading(t,sub):
	g.shell(0,"")
	# This panel is outside all timed trials and never intercepts input.
	var curtain=g.panel(0,77,1280,608,g.BG)
	curtain.z_index=8
	var tween=curtain.create_tween()
	tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(curtain,"modulate:a",0.,.24)
	tween.tween_callback(curtain.queue_free)
	g.panel(0,77,1280,608,g.BG)
	g.label("CHƠI    /    SENS  +  FOV",53,99,14,g.accent)
	g.label(t,51,125,30)
	g.label(sub,53,172,16,g.DIM)
	g.tip(g.btn("Về Chơi",1062,114,166,g.home),"Rời bài đo. Cài đặt chỉ đổi khi bạn nhấn Áp dụng.")
func intro():
	heading("Tìm độ nhạy & góc nhìn","Giữ nguyên DPI và tư thế. Mỗi lượt gồm bắn bia tĩnh và bám bia di động bằng laser.")
	var now=read_current()
	g.panel(52,215,1176,87,g.PANEL)
	g.label(g.GAMES[g.opt("Game")]+"    /    %d DPI"%g.opt("DPI"),76,228,15,g.DIM)
	g.label("Sens  %s       •       %.1f cm/360°       •       FOV ngang  %d°"%[format_sen(now[0]),cm_for(now[0]),now[1]],76,251,22,g.accent)
	g.tip(g.btn("Chỉnh chuột",1034,236,168,g.tab.bind(0)),"Kiểm tra loại game, DPI và độ nhạy trước khi đo.")
	for i in 4:
		var x=53+i*297
		g.label("0%d    %s"%[i+1,STEPS[i]],x,330,19)
		g.label(["Quét quanh mức hiện tại","Giữ sens, đổi FOV ngang","Thử các mức gần nhất","So lại với thiết lập gốc"][i],x,359,15,g.DIM)
	for i in 3:
		var x=53+i*395
		g.tip(g.btn(LEVELS[i]+"     "+["~ 4 phút","~ 7 phút","~ 20 phút"][i],x,419,381,begin.bind(i),i==1,60),["3 mức mỗi bước, 2 cặp đối chứng.","5 mức sens, 5 góc nhìn, 3 mức tinh chỉnh và 2 cặp đối chứng.","Lặp hai lần, đảo thứ tự và kiểm tra bằng 3 cặp đối chứng."][i])
		g.label(["13 lượt    /    7 s mỗi bài","17 lượt    /    11 s mỗi bài","36 lượt    /    15 s mỗi bài"][i],x+4,490,16,g.DIM)
	g.label("Tắt di chuyển, ngắm và giật trong bài đo. Bài kiểm chứng sẽ ẩn tên cấu hình để bạn tập trung vào cảm giác.",54,542,16)
	g.tip(g.btn("Làm nóng   •   30 s",53,596,223,train.bind(now,true)),"Thử Flick rồi Tracking trước khi đo. Không ghi điểm vào lịch sử.")
	var r=g.cfg.get_value("calibration","previous",[])
	if r.size()>=5 and context_ok(r):
		g.tip(g.btn("Hoàn tác lần áp dụng",294,596,255,restore.bind(r)),"Trở lại sens và FOV đã dùng trước khi áp dụng bài đo.")
	g.tip(g.btn("Lịch sử & đề xuất",962,596,266,history_view),"Xem các cấu hình đã đo và so lại với mức hiện tại.")
	g.label(tip_text(recommend()),54,653,15,g.accent)
func context_ok(r):
	return r.size()>=5 and r[2]==g.opt("Game") and r[3]==g.opt("DPI") and (g.opt("Game")!=3 or is_equal_approx(r[4],g.opt("Custom yaw")))
func context():
	return [g.opt("Game"),g.opt("DPI"),g.opt("Custom yaw")]
func apply_pair(v):
	g.cfg.set_value("options","Sensitivity",v[0])
	g.cfg.set_value("options","FOV",v[1])
	g.save()
func restore(r):
	g.cfg.erase_section_key("calibration","previous")
	apply_pair(r.slice(0,2))
	intro()
func apply():
	if not confirmed or not context_ok(g.cfg.get_value("calibration","last",[])):return
	g.cfg.set_value("calibration","previous",read_current()+context())
	apply_pair(pair)
	intro()
func begin(l):
	level=l
	baseline=read_current()
	pair=baseline.duplicate()
	practice=false
	warmup=false
	stage=0
	confirmed=false
	no_data=false
	plan()
func make_pool():
	pool=[]
	if stage==3:
		pool=[baseline.duplicate(),pair.duplicate()]
		return
	var n=3 if level==0 or (stage==2 and level==1) else 5
	var center=int(n/2.)
	var q=g.rate(g.opt("Game"),pair[0])
	for i in n:
		var item=pair.duplicate()
		if stage==1:
			var step=8 if n==3 else 5
			item[1]=clampi(int(pair[1]+(i-center)*step),60,130)
		else:
			var step=(.18 if n==3 else .10) if stage==0 else (.05 if n==3 else .035)
			var adjusted=g.inverse(g.opt("Game"),q*(1.+step*(i-center)))
			item[0]=pair[0] if i==center else float(g.bounded(snappedf(adjusted,.001)))
		if not item in pool:pool.append(item)
	# Keep distinct, playable trials at sensitivity and FOV limits.
	if pool.size()<n:
		for i in range(1,20):
			if pool.size()>=n:break
			var item=pair.duplicate()
			if stage==1:
				item[1]=clampi(int(pair[1]+(1 if pair[1]<95 else -1)*i*(8 if n==3 else 5)),60,130)
			else:
				var signum=1 if pair[0]<(100 if g.opt("Game")==4 else 50) else -1
				var percent=.1 if stage==0 else .035
				var value=g.inverse(g.opt("Game"),q*maxf(.1,1.+signum*i*percent))
				if abs(value-pair[0])<.001*i:value=pair[0]+signum*i*.001
				item[0]=float(g.bounded(snappedf(value,.001)))
			if not item in pool:pool.append(item)
func plan():
	redo=[]
	practice_scores=[]
	seconds=[7.,11.,15.][level]
	make_pool()
	jobs=[]
	rounds=[]
	trial=0
	var reps=(3 if level==2 else 2) if stage==3 else (2 if level==2 else 1)
	var indices=range(pool.size())
	indices.shuffle()
	for r in reps:
		if r>0:indices.reverse()
		for index in indices:jobs.append([index,stage*101+r*23+1826])
	all_jobs=jobs.duplicate(true)
	launch()
func retry_missing():
	seconds=[7.,11.,15.][level]
	practice_scores=[]
	jobs=[]
	redo=[]
	trial=0
	for j in rounds.size():
		var missing=not rounds[j][1][3]
		if stage==3:missing=missing or not rounds[j^1][1][3]
		if missing:
			jobs.append(all_jobs[j])
			redo.append(j)
	if jobs.is_empty():plan()
	else:launch()
func train(v,pre):
	practice=true
	warmup=pre
	practice_scores=[]
	current=v.duplicate()
	jobs=[[0,125],[0,345],[0,782]] if not pre else [[0,780]]
	trial=0
	seconds=15. if pre else 10.
	launch()
func launch():
	laser_ready=false
	var job=jobs[trial]
	if not practice:current=pool[job[0]]
	run_seed=job[1]
	rng.seed=run_seed
	part=0
	g.start(3)
	g.bot.visible=false
func pause():
	heading("Đã tạm dừng","Các lượt đã xong được giữ trong phiên này. Lượt đang dở sẽ được đo lại từ đầu.")
	g.label("Lượt %d / %d     •     "%[trial+1,jobs.size()]+("Tập thử" if practice else STEPS[stage]),54,288,24,g.accent)
	g.btn("Tiếp tục",54,394,236,launch,true,54)
	g.btn("Rời bài đo",310,394,236,intro,false,54)
func target():
	var prev=g.bot.position
	for k in 15:
		var p=Vector3(rng.randf_range(-4.55,4.55),rng.randf_range(1.03,3.22),-9.5)
		if (g.hits==0 and absf(p.x)>1.55) or (g.hits>0 and p.distance_to(prev)>1.75):
			g.bot.position=p
			return
	g.bot.position=Vector3(2.5 if prev.x<0 else -2.5,1.73,-9.5)
func hud():
	intro_time=0.
	veil=g.panel(0,0,1280,720,Color("0c1521"))
	veil.z_index=1
	veil.modulate.a=.87
	screen_progress=g.panel(320,64,1,3,g.accent)
	screen_progress.z_index=3
	g.panel(320,74,640,41,Color(.025,.05,.09,.88)).z_index=2
	step_text=g.label("",343,82,17)
	step_text.z_index=3
	var text=("Làm nóng" if warmup else "Thích nghi") if practice else "0%d / 04     %s"%[stage+1,STEPS[stage]]
	step_text.text="%s      •      Lượt %d / %d"%[text,trial+1,jobs.size()]
	if stage!=3 or practice:step_text.text+="      •      %s   /   %d°"%[format_sen(current[0]),current[1]]
	step_text.add_theme_constant_override("outline_size",4)
	step_text.add_theme_color_override("font_outline_color",g.BG)
func transition(dt):
	intro_time+=dt
	var amount=.87*(1.-smoothstep(.0,.36,intro_time))
	if g.elapsed>=0:
		if part==1:
			amount=.88*smoothstep(.0,.2,1.-g.clock)
			amount*=smoothstep(.04,.49,g.clock)
		else:
			amount=0.
	veil.modulate.a=amount
func step(dt):
	transition(dt)
	if part==0 and not g.bot.visible:
		g.cam.rotation=Vector3.ZERO
		g.bot.visible=true
	var use=minf(g.clock,dt)
	g.clock=maxf(0.,g.clock-dt)
	g.cooldown-=dt
	if part==1:
		# Re-centre during the unscored second. Switch equipment only at maximum fade.
		var f=1.-g.clock
		var t=smoothstep(.04,.74,f)
		g.cam.rotation=Vector3(lerp_angle(previous_look.x,0.,t),lerp_angle(previous_look.y,0.,t),0.)
		if f>=.33 and not laser_ready:
			laser_ready=true
			g.gear.equip(2)
	g.pose_weapon(dt)
	if part==1:
		var t=1.-g.clock
		var dip=smoothstep(.0,.33,t)*(1.-smoothstep(.38,.88,t))
		g.weapon.position.y-=.076*dip
		g.weapon.rotation.x-=.63*dip
	if part==2:
		var t=seconds-g.clock
		var phase=run_seed*.781
		var speed=([.72,.94,1.18][trial] if practice and not warmup else 1.)
		g.bot.position=Vector3(3.12*sin(1.48*t*speed+phase)+.96*sin(2.51*t*speed+.23),1.85+.60*sin(2.35*t*speed+phase),-9.5)
		g.gear.trace(use)
	g.gear.refresh()
	if g.bot.visible and not g.cam.is_position_in_frustum(g.bot.position):
		var dir=g.cam.to_local(g.bot.position)
		g.bearing.text="←   Trái" if dir.x<0 else "Phải   →"
		g.bearing.position=Vector2(573,139)
	else:g.bearing.text=""
	screen_progress.size.x=640.*clampf(1.-g.clock/(1. if part==1 else seconds),0.,1.)
	g.hud.text=("Flick      %02d s      %d trúng    /    %d phát"%[ceil(g.clock),g.hits,g.shots] if part==0 else ("Giữ nút bắn để bám bia bằng laser" if part==1 else "Tracking      %02d s      %.1f s bám      %s"%[ceil(g.clock),g.tracked,"LOCK" if g.gear.lock else ""]))
	if g.clock>0:return
	if part==0:
		part=1
		g.clock=1.
		g.bot.visible=false
		previous_look=g.cam.rotation
		g.actions.clear()
	elif part==1:
		part=2
		g.cam.rotation=Vector3.ZERO
		g.bot.visible=true
		g.clock=seconds
		g.pose_weapon(0.)
	else:
		finish_trial()
func metrics(hits,shots,tracked):
	var acc=float(hits)/maxi(shots,1)
	var flick=100.*(1.-exp(-hits*acc/seconds))
	var follow=clampf(100.*tracked/seconds,0.,100.)
	var score=2.*flick*follow/maxf(flick+follow,.0001)
	return [score,acc*100.,follow,hits>=2 and tracked>=.50,hits/seconds]
func finish_trial():
	var result=metrics(g.hits,g.shots,g.tracked)
	if practice:
		practice_scores.append(result[2])
	elif not redo.is_empty():
		rounds[redo[trial]]=[jobs[trial][0],result]
	else:
		rounds.append([jobs[trial][0],result])
	trial+=1
	if trial<jobs.size():
		launch()
	elif practice:
		practice=false
		if warmup:
			warmup=false
			intro()
		else:report()
	else:
		review()
func average(i):
	var values=Vector3.ZERO
	var count=0
	var pace=0.
	var enough=true
	for row in rounds:
		if row[0]==i:
			var m=row[1]
			values+=Vector3(m[0],m[1],m[2])
			pace+=m[4]
			count+=1
			enough= enough and m[3]
	values/=maxi(count,1)
	return [values.x,values.y,values.z,enough and count>0,pace/maxi(count,1)]
func evaluate():
	var best=-1
	var score=-1.
	var baseline_id=pool.find(pair)
	no_data=false
	for i in pool.size():
		var a=average(i)
		if not a[3]:no_data=true
		if a[0]>score:
			score=a[0]
			best=i
	if stage<3:
		if baseline_id>=0 and score-average(baseline_id)[0]<.5:
			best=baseline_id
		return best
	matches=0
	usable=0
	for j in range(0,rounds.size(),2):
		var a=rounds[j]
		var b=rounds[j+1]
		if a[1][3] and b[1][3]:
			usable+=1
			if (a[1][0]-b[1][0])*(1 if a[0]==1 else -1)>0:matches+=1
	var orig=average(0)[0]
	var proposal=average(1)[0]
	confirmed=not no_data and pair!=baseline and matches>usable*.5 and proposal>=orig*1.03
	message="Chưa đủ dữ liệu" if no_data else ("Đề xuất đổi" if confirmed else "Nên giữ mức cũ")
	return 1 if confirmed else 0
func review():
	var best=evaluate()
	if stage==3:
		add_record()
		g.cfg.set_value("calibration","last",(pair if confirmed else baseline)+context()+[message])
		g.save()
		report()
		return
	heading("0%d    /    %s"%[stage+1,STEPS[stage]],"Điểm kết hợp tốc độ bắn trúng, độ chính xác và thời gian bám. Khi hai mức gần bằng nhau, ưu tiên mức đang dùng.")
	if no_data:
		g.label("Cần ít nhất 2 lần trúng và 0,5 giây bám trong mỗi lượt. Hãy thử lại bước này.",54,221,19,Color("ffbe79"))
	else:
		g.label("Chọn thử     %s    /    %.1f cm/360°    /    %d°"%[format_sen(pool[best][0]),cm_for(pool[best][0]),pool[best][1]],54,221,21,g.accent)
	summary_rows(best)
	if no_data:
		g.btn("Đo lại lượt còn thiếu",53,608,250,retry_missing,true)
	else:g.btn("Thử lại bước này",53,608,226,plan)
	if not no_data:
		g.btn("Tiếp tục     /     "+STEPS[stage+1],878,602,350,advance.bind(best),true,54)
func advance(best):
	pair=pool[best].duplicate()
	stage+=1
	plan()
func summary_rows(best):
	var columns=[72,283,435,603,794,1005]
	for i in 6:
		g.label(["CẤU HÌNH","FOV NGANG","TRÚNG / S","FLICK TRÚNG","BÁM LASER","ĐIỂM / 100"][i],columns[i],279,14,g.DIM)
	for i in pool.size():
		var a=average(i)
		var y=312+i*53
		var selected=i==best and not no_data
		g.panel(53,y,1175,46,g.PANEL)
		if selected:g.panel(53,y,4,46,g.accent)
		var prefix=("Gốc    " if i==0 else "Thử    ") if stage==3 else ""
		var row=[prefix+format_sen(pool[i][0]),"%d°"%pool[i][1],"%.2f"%a[4],"%.1f %%"%a[1],"%.1f %%"%a[2],"%.2f"%a[0] if a[3] else "Thiếu dữ liệu"]
		for k in 6:g.label(row[k],columns[k],y+10,18,g.accent if selected else g.INK)
	g.hint_default="Điểm cân bằng tốc độ × độ chính xác của Flick với tỷ lệ bám laser. Bài yếu hơn kéo điểm chung xuống."
	g.hint_line.text=g.hint_default
func report():
	heading("Đối chứng    /    "+message,"Thứ tự A và B được đảo giữa các cặp. Mức thử phải thắng quá nửa số cặp và hơn ít nhất 3% điểm trung bình.")
	g.label("Mức thử     %s     /     %.1f cm/360°     /     %d°     •     "%[format_sen(pair[0]),cm_for(pair[0]),pair[1]]+delta(pair),53,220,20,g.accent)
	summary_rows(1 if confirmed else 0)
	g.label("Mức thử thắng %d / %d cặp hợp lệ.  %s"%[matches,usable,"Thiếu lượt đạt 2 trúng và 0,5 s bám." if no_data else "Cài đặt của bạn vẫn được giữ nguyên."],54,443,17)
	if practice_scores.size()==3:
		g.label("Tỷ lệ bám khi tăng tốc độ    /    Chậm  %.1f%%    •    Vừa  %.1f%%    •    Nhanh  %.1f%%"%practice_scores,54,490,17,g.accent)
	else:
		g.label("Thích nghi    /    3 lượt ở cấu hình thử. Tốc độ bia tăng dần, mỗi lượt gồm 10 s Flick và 10 s Tracking.",54,490,17,g.DIM)
	g.btn("Đo lại từ đầu",53,599,203,intro)
	if no_data:g.btn("Đo lại cặp thiếu",272,599,205,retry_missing,true)
	else:g.btn("Đối chứng lại",272,599,205,plan)
	g.btn("Tập thích nghi",492,599,231,train.bind(pair,false))
	g.btn("Áp dụng sens & FOV" if confirmed else "Giữ cấu hình gốc",916,591,312,apply if confirmed else g.home,true,59)
const LIMIT=80
var page=0
var same_only=true
func logbook():
	return g.cfg.get_value("calibration","sessions",[])
func add_record():
	var records=logbook()
	var entry={"when":Time.get_datetime_string_from_system(false,true),"ctx":context(),"old":baseline.duplicate(),"test":pair.duplicate(),"a":average(0),"b":average(1),"wins":matches,"valid":usable,"ok":confirmed,"short":no_data,"level":level}
	records.push_front(entry)
	records.resize(mini(LIMIT,records.size()))
	g.cfg.set_value("calibration","sessions",records)
func related(r):
	return context_ok(r.old+r.ctx)
func same(a,b):
	return absf(a[0]-b[0])<.0005 and int(a[1])==int(b[1])
func recommend():
	var active=read_current()
	for row in logbook():
		if not related(row) or row.short:continue
		if same(active,row.old):return row
		if row.ok and same(active,row.test):return row
	return {}
func fmt(pair_value,game):
	return ("%.3f"%pair_value[0])+("%" if int(game)==4 else "")+"   /   %d°"%pair_value[1]
func delta(value):
	var old=read_current()
	return "%+.3f sens    •    %+d° FOV"%[value[0]-old[0],int(value[1]-old[1])]
func tip_text(r):
	if r.is_empty():return "Chưa có đối chứng với mức hiện tại. Hãy đo mới hoặc thử lại một mức đã lưu."
	if not r.ok or same(r.test,read_current()):return "Giữ cấu hình hiện tại    /    "+fmt(read_current(),g.opt("Game"))
	return "Đề xuất    "+fmt(r.test,r.ctx[0])+"      ("+delta(r.test)+")"
func set_logged(r):
	if not related(r) or not r.ok or not same(read_current(),r.old):return
	g.cfg.set_value("calibration","previous",read_current()+context())
	apply_pair(r.test)
	intro()
func compare(r):
	if not related(r):return
	baseline=read_current()
	pair=(r.old if same(r.test,baseline) else r.test).duplicate()
	if same(pair,baseline):return
	level=1
	practice=false
	warmup=false
	confirmed=false
	stage=3
	plan()
func filter_sessions():
	same_only=not same_only
	history_view(0)
func history_view(p=0):
	var rows=[]
	for r in logbook():
		if not same_only or related(r):rows.append(r)
	var pages=maxi(1,ceili(rows.size()/5.))
	page=clampi(p,0,pages-1)
	var now=read_current()
	heading("Lịch sử sens & FOV","Hiện tại    %s    •    %d DPI    •    %s    •    %.1f cm/360°"%[g.GAMES[g.opt("Game")],g.opt("DPI"),fmt(now,g.opt("Game")),cm_for(now[0])])
	var rec=recommend()
	g.panel(52,212,1176,68,g.PANEL)
	g.panel(52,212,4,68,g.accent)
	g.label(tip_text(rec),71,231,17,g.accent)
	if not rec.is_empty() and rec.ok and same(now,rec.old):
		g.btn("Áp dụng",1050,224,155,set_logged.bind(rec),true)
	else:g.btn("Đo mới",1050,224,155,intro,true)
	var columns=[66,278,488,685,847,1096]
	for j in 6:g.label(["THỜI ĐIỂM","GAME • DPI","GỐC","MỨC THỬ","KẾT QUẢ",""][j],columns[j],298,13,g.DIM)
	var start=page*5
	for i in range(start,mini(rows.size(),start+5)):
		var r=rows[i]
		var y=325+(i-start)*49
		g.panel(52,y,1176,44,g.PANEL)
		var result="Thiếu dữ liệu" if r.short else ("Đề xuất đổi" if r.ok else "Giữ mức gốc")
		var cells=[r.when.substr(0,16),g.GAMES[int(r.ctx[0])]+" • "+str(int(r.ctx[1])),fmt(r.old,r.ctx[0]),fmt(r.test,r.ctx[0]),result]
		for j in 5:g.label(cells[j],columns[j],y+10,15,g.accent if r.ok and j==4 else g.INK)
		g.btn("Chi tiết",1090,y+4,120,record_view.bind(r),false,36)
	if rows.is_empty():
		g.label("Chưa có phiên phù hợp. Hoàn tất đối chứng để lưu kết quả tại đây.",68,370,18,g.DIM)
		var old=g.cfg.get_value("calibration","last",[])
		if old.size()>=6 and logbook().is_empty() and context_ok(old):
			g.label("Kết quả v0.6 còn lưu    "+fmt(old,old[2])+"    •    "+old[5],68,410,17)
	g.btn("Về bài đo",52,604,159,intro)
	g.btn("Xem tất cả" if same_only else "Lọc game & DPI hiện tại",229,604,241,filter_sessions)
	if page>0:g.btn("←",911,604,61,history_view.bind(page-1))
	g.label("Trang  %d / %d"%[page+1,pages],1000,614,16)
	if page+1<pages:g.btn("→",1150,604,73,history_view.bind(page+1))
	g.hint_default="Tự lưu 80 lần đối chứng gần nhất trên máy. Đề xuất dùng lần hợp lệ gần nhất khớp game, DPI, sens và FOV hiện tại."
	g.hint_line.text=g.hint_default
func record_view(r):
	var game=int(r.ctx[0])
	heading("Chi tiết đối chứng",r.when+"    /    "+LEVELS[r.level]+"    /    "+g.GAMES[game]+"    /    %d DPI"%r.ctx[1])
	g.label("Hiện tại     "+fmt(read_current(),g.opt("Game"))+"    •    "+g.GAMES[g.opt("Game")]+"    •    %d DPI"%g.opt("DPI"),54,222,19,g.accent)
	var cols=[75,231,535,713,902,1081]
	for i in 6:g.label(["","SENS / FOV","TRÚNG / S","FLICK","TRACKING","ĐIỂM"][i],cols[i],288,14,g.DIM)
	for i in 2:
		var y=318+i*61
		g.panel(53,y,1175,54,g.PANEL)
		var a=r.a if not i else r.b
		var v=r.old if not i else r.test
		var cells=["Gốc" if not i else "Thử",fmt(v,game),"%.2f"%a[4],"%.1f %%"%a[1],"%.1f %%"%a[2],"%.2f"%a[0] if a[3] else "—"]
		for j in 6:g.label(cells[j],cols[j],y+13,18,g.accent if r.ok and i==1 else g.INK)
	var note="Thiếu dữ liệu" if r.short else ("Thắng %d/%d cặp   •   Điểm trung bình %+.1f%%"%[r.wins,r.valid,100.*(r.b[0]/maxf(.0001,r.a[0])-1.)])
	g.label(note,54,467,18)
	g.label("Mức thử so với hiện tại    "+delta(r.test) if related(r) else "Khác game, DPI hoặc yaw. Không áp dụng cấu hình này.",54,513,18,g.DIM)
	g.btn("←   Lịch sử",53,596,181,history_view.bind(page))
	if related(r):
		if not same(r.test,read_current()) or not same(r.old,read_current()):
			g.btn("So lại với hiện tại",678,596,255,compare.bind(r))
		if r.ok and same(read_current(),r.old) and r==recommend():
			g.btn("Áp dụng mức thử",955,596,269,set_logged.bind(r),true)

