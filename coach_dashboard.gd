extends RefCounted
const Model=preload("res://coach_model.gd")
const KEYS=["peek","react","hold","aim","flick","track","stop","decide"]
const LABELS=["Ló góc","Phản xạ","Giữ góc","Đặt tâm","Vẩy tâm","Bám đích","Dừng bắn","Quyết định"]

static func center(g,text,x,y,w,size,tint):
	var l=g.label(text,x,y,size,tint)
	l.size.x=w
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER

static func banner(c,accent,dim):
	for i in 6:
		var x=i*20
		c.draw_line(Vector2(x,82),Vector2(x+42,0),Color(dim,.12),8,true)
	var p=Vector2(189,42)
	c.draw_rect(Rect2(137,15,41,68),Color(dim,.2))
	c.draw_line(Vector2(178,15),Vector2(178,82),dim,2)
	c.draw_circle(p,4,accent)
	c.draw_arc(p,26,0,TAU,64,accent,2,true)
	for v in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
		c.draw_line(p+v*15,p+v*33,accent,2,true)

func show(t):
	var g=t.g
	var ui=g.interface_style
	var surface=ui.bg.lerp(ui.card,.62)
	g.panel(40,96,1200,84,surface)
	g.panel(40,96,4,84,g.accent)
	g.label("HUẤN LUYỆN VIÊN     /     HỌC VIỆN",63,107,13,g.accent)
	g.label("Peek và Phản xạ",62,128,28)
	var art=g.panel(360,97,260,82,Color.TRANSPARENT)
	art.clip_contents=true
	art.draw.connect(banner.bind(art,g.accent,ui.muted))
	g.label("7 cấp  •  Đặt tâm đến đấu bot",643,126,17,g.DIM)
	g.btn("Vào học viện   →",958,114,258,t.academy.menu,true,48)
	g.panel(40,196,580,226,surface)
	g.panel(636,196,604,410,surface)
	g.panel(40,436,580,170,surface)
	schedule(t)
	progress(t)
	g.label("TẬP RIÊNG",60,445,14,g.accent)
	var i=0
	for key in t.MOVES:
		g.tip(g.btn(t.MOVES[key],60+i*183,469,173,t.start_drill.bind(key),false,40),t.HOW[key])
		i+=1
	g.label("KÈO BOT",60,522,14,g.accent)
	var list=t.PRESETS.duplicate()
	var custom=g.cfg.get_value("coach","custom",{})
	if not custom.is_empty():list.append(custom)
	for j in list.size():
		var names=["3 bot SG8","2 bot S7","1 đấu 1","Kèo của tôi"]
		var b=g.btn(names[j],60+j*137,555,128,t.run_duel.bind(list[j]),false,40)
		g.tip(b,list[j].name)
	g.tip(g.btn("Lưu kèo Duel",448,515,151,t.save_preset,false,30),"Lưu số bot, độ khó và súng hiện tại.")
	g.btn("Hồ sơ và đo tuần",40,626,216,t.detail)
	if g.review and not g.review.last_report().is_empty():g.btn("Báo cáo trận gần nhất",270,626,245,g.review.open_last)
	g.btn("Về Chơi",1060,626,180,g.home)

func schedule(t):
	var g=t.g
	var p=t.plan()
	var mins=p.get("minutes",10)
	g.label("LỊCH TẬP",60,210,14,g.accent)
	g.label("Chọn thời lượng để lập lại lịch",338,210,14,g.DIM)
	for j in 4:
		var duration=[8,10,20,30][j]
		var b=g.btn("Đầu vào 8′" if not j else "%d phút"%duration,60+j*137,238,128,t.rebuild.bind(duration),mins==duration,39)
		g.tip(b,"Lập lịch mới từ đầu. Thời lượng chưa gồm nghỉ và chuyển bài.")
	if p.index<p.steps.size():
		var s=p.steps[p.index]
		g.label("%d/%d    %s    ·    %d giây"%[p.index+1,p.steps.size(),t.step_name(s),s.secs],60,289,19)
		var why=g.label(s.get("reason","Tiếp tục lịch đã lưu."),60,321,15,g.DIM)
		why.size.x=536
		why.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		g.btn("Bắt đầu" if p.index==0 else "Tiếp tục",60,366,151,t.run_step,true,41)
		if Time.get_ticks_msec()<t.rest_until:g.label("Nghỉ 15 giây nếu cần",227,377,14,g.DIM)
	else:g.label("Đã xong. Xem hồ sơ hoặc chọn lịch mới.",60,302,18)
	g.btn("Xem lịch",448,366,151,t.outline,false,41)

func progress(t):
	var g=t.g
	var now=t.today()
	var game=g.opt("Game")
	var data=Model.chart(g.cfg,game,now)
	g.label("TIẾN BỘ    /    8 TUẦN",657,210,14,g.accent)
	g.label(g.GAMES[game],1046,210,15,g.DIM)
	for i in KEYS.size():
		g.btn(LABELS[i],657+(i%4)*142,238+(i/4)*46,134,t.pick_skill.bind(KEYS[i]),KEYS[i]==t.focus_skill,39)
	var monday=Model.week(now)*7-3
	var n=0
	for i in 3:
		var y=367+i*64
		g.label(str(100-i*50),657,y-10,13,g.DIM)
		g.panel(693,y,523,1,Color(g.interface_style.muted,.24))
	for j in 8:
		var back=7-j
		var x=694+j*65
		var date=Time.get_date_string_from_unix_time((monday-7*back)*86400)
		var tint=g.accent if not back else g.DIM
		center(g,date.right(2)+"/"+date.substr(5,2),x,508,64,14,tint)
		var cell=data.get([t.focus_skill,back])
		if not cell:continue
		n+=cell[1]
		var value=cell[0]/cell[1]
		var h=value*1.28
		if h>0:g.panel(x+16,495-h,32,h,g.accent if not back else g.interface_style.muted)
		center(g,str(roundi(value)),x,471-h,64,15,g.INK)
		center(g,"n=%d"%cell[1],x,532,64,13,g.DIM)
	if not n:center(g,"Chưa có mẫu cho kỹ năng này",693,389,523,16,g.DIM)
	g.label("Ngày đầu tuần    ·    n = số mẫu đã lưu    ·    Cột cuối là tuần này",657,569,14,g.DIM)
