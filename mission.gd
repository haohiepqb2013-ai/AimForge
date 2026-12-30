extends RefCounted
# Offline encounters share Duel physics. Their options never go into [options].
const GUNS={"ARC":2,"L40":3,"S7":4,"SG8":5}
const SECTION="missions"
const PAGE_SIZE=3
const AMBER=Color("ffba73")
const STEEL=Color("162736")
const LEVELS=["Tân binh","Cân bằng","Chiến thuật","Tinh nhuệ","Ác mộng"]

var g
var stages=[]
var trials=[]
const FIELD_TRIALS=[{"id":"forest_night","name":"Rừng Đêm","description":"Tiến vào trại. Thu cả hai hồ sơ trong lều và hạ toàn bộ địch.","map":"forest_night","enemies":{"count":5,"weapons":["ARC","SG8","L40","ARC","SG8"],"opposing_gates":[0,1,2,3,4]},"objective":{"type":"intel"},"par_time":240},{"id":"pine_pass","name":"Đèo Thông Đen","description":"Tiến vào trại. Thu cả hai hồ sơ trong lều và hạ toàn bộ địch.","map":"pine_pass","enemies":{"count":5,"weapons":["S7","L40","ARC","SG8","ARC"],"opposing_gates":[0,1,2,3,4]},"objective":{"type":"intel"},"par_time":280},
	{"id":"depot_east","name":"Bãi Tiếp Vận Đông","description":"Qua sân kho và kiểm soát tầng bốc dỡ. Hai cầu thang và thang đứng nối các đường tiến công.","map":"depot_east","enemies":{"count":5,"weapons":["SG8","ARC","L40","ARC","SG8"],"opposing_gates":[0,1,2,3,4]},"objective":{"type":"eliminate_all"},"par_time":160}]
var selected=0
var level=2
var active=false
var options={}
var loud=0
var last_result={}
var layouts=[]
var maps={}

func layout():
	return maps.get(trials[selected].map) if active else null

func map_name(stage):
	return maps[stage.map].doc.name if stage.map is String else g.MAPS[int(stage.map)]

func _init(game):
	g=game
	var saved=g.cfg.get_value(SECTION,"level",int(g.opt("Bot level"))+1)
	if saved is int:level=clampi(saved,1,5)
	var raw=JSON.parse_string(FileAccess.get_file_as_string("res://missions.json"))
	if not raw is Array:return
	var ids={}
	for stage in raw:
		if valid(stage) and not ids.has(stage.id):
			stages.append(stage)
			ids[stage.id]=true
	trials=stages+FIELD_TRIALS

func integer(n,lo,hi):
	return (n is int or n is float) and n>=lo and n<=hi and n==floor(n)

func valid(stage):
	if not stage is Dictionary:return false
	for key in ["id","name","description"]:
		if not stage.get(key) is String or stage[key].strip_edges().is_empty():return false
	if not stage.id.is_valid_identifier():return false
	if stage.get("map") is String:
		if not maps.has(stage.map):
			var data=g.maps.mission_map(stage.map)
			if not data:return false
			maps[stage.map]=data
	elif not integer(stage.get("map"),0,g.MAPS.size()-1):return false
	if not integer(stage.get("par_time"),1,86400):return false
	var objective=stage.get("objective")
	if not objective is Dictionary or objective.get("type")!="eliminate_all":return false
	var team=stage.get("enemies")
	if not team is Dictionary or not integer(team.get("count"),1,15):return false
	for key in ["weapons","opposing_gates"]:
		if not team.get(key) is Array or team[key].size()!=team.count:return false
	var capacity=mini(5,maps[stage.map].opposing_gates().size()) if stage.map is String else 5
	var used_gates={}
	for i in int(team.count):
		var gate=team.opposing_gates[i]
		if not integer(gate,0,4):return false
		if team.count<=capacity and used_gates.has(int(gate)):return false
		used_gates[int(gate)]=true
		if not team.weapons[i] is String or not GUNS.has(team.weapons[i]):return false
		if int(gate)>=capacity:return false
	return true

func weapon(slot):
	return GUNS[trials[selected].enemies.weapons[slot]]

func gate(slot):
	return int(trials[selected].enemies.opposing_gates[slot])

func leave():
	active=false
	options.clear()

func prepare(layout_override=null):
	var stage=trials[selected]
	var scene=layout_override.theme if layout_override else (maps[stage.map].theme if stage.map is String else int(stage.map))
	options={"Scene":scene,"Zone":1,"Bots":int(stage.enemies.count),
		"Bot level":level-1,"Damage":true,"Waves":false,"Adaptive":false}
	loud=0
	active=true
	last_result={}

func launch():
	if active or g.online() or stages.is_empty():return
	prepare()
	g.cfg.set_value(SECTION,"level",level)
	g.save()
	g.start(4)

func best_key(stage):
	return "best_%s_lv%d_ms"%[stage.id,level]

func best(stage):
	var ms=g.cfg.get_value(SECTION,best_key(stage),0)
	return ms if ms is int and ms>0 else 0

func stamp(ms):
	return "%02d:%02d.%03d"%[ms/60000,(ms/1000)%60,ms%1000]

func record(stage):
	var ms=best(stage)
	return "Lv %d    •    "%level+(stamp(ms) if ms>0 else "Chưa hoàn thành")

func hud_text():
	return "ẢI %02d     /     Lv %d      •      %s      •      Ồn  %d"%[selected+1,level,stamp(maxi(0,int(g.elapsed*1000))),loud]

# Evaluate after a complete shot (including its noise and all SG8 pellets).
func check_end():
	if not active or not g.squad or g.death_view.waiting(g):return false
	var dead=g.squad.units[0].fight.player.hp<=0
	if not dead and g.squad.progress<g.squad.quota:return false
	var stage=stages[selected]
	var ms=maxi(1,roundi(g.elapsed*1000.))
	var prior=best(stage)
	var improved=not dead and (prior==0 or ms<prior)
	if improved:
		g.cfg.set_value(SECTION,best_key(stage),ms)
		g.save()
	last_result={"fell":g.squad.units[0].fight.player.fell,"won":not dead,"ms":ms,"loud":loud,"lost":int(dead),
		"cleared":g.squad.progress,"improved":improved,"par":not dead and ms<=stage.par_time*1000}
	result_screen()
	return true

func choose(index):
	selected=index
	screen()

func set_level(value):
	level=clampi(value,1,5)
	g.cfg.set_value(SECTION,"level",level)
	g.save()
	screen()

func next_stage():
	if not last_result.get("won",false) or selected+1>=stages.size():return
	selected+=1
	launch()

func screen():
	g.shell(6,"")
	g.label("VƯỢT ẢI    /    TẦNG 1",46,100,29)
	g.label("Một mạng mỗi lượt. Hạ toàn bộ đối thủ để qua ải.",48,145,16,g.DIM)
	g.btn("Về Chơi",1070,624,164,g.home)
	if stages.is_empty():
		g.label("Không có nhiệm vụ hợp lệ trong missions.json.",48,210,20,AMBER)
		return
	g.label("ĐỘ KHÓ AI     /     "+LEVELS[level-1],720,97,15,g.accent)
	for i in 5:
		g.btn("Lv %d"%(i+1),720+i*104,127,96,set_level.bind(i+1),level==i+1,41)
	var first=selected-selected%PAGE_SIZE
	for i in range(first,mini(first+PAGE_SIZE,stages.size())):
		var s=stages[i]
		var y=192+(i-first)*135
		var button=g.btn("",46,y,458,choose.bind(i),false,121)
		var hover=StyleBoxFlat.new()
		hover.bg_color=Color("253d50")
		hover.set_corner_radius_all(5)
		button.add_theme_stylebox_override("hover",hover)
		button.add_theme_stylebox_override("pressed",hover)
		button.tooltip_text="Chọn ải %02d"%(i+1)
		g.panel(46,y,5,121,g.accent if i==selected else Color("334654"))
		g.label("%02d"%(i+1),67,y+15,20,g.accent if i==selected else g.DIM)
		g.label(s.name,119,y+13,22)
		g.label("%s    /    %d địch"%[map_name(s),s.enemies.count],119,y+50,16,g.DIM)
		g.label(record(s),119,y+81,15,g.accent if best(s)>0 else g.DIM)
	if first>0:g.btn("Trang trước",46,624,140,choose.bind(first-PAGE_SIZE))
	if first+PAGE_SIZE<stages.size():g.btn("Trang sau",200,624,140,choose.bind(first+PAGE_SIZE))
	briefing(stages[selected])
	g.btn("Bắt đầu    →",530,624,250,launch,true)
	g.label("Esc để rời ải",804,635,15,g.DIM)

func briefing(stage):
	g.panel(530,192,704,391,STEEL)
	g.label("MỤC TIÊU    /    ẢI %02d"%(selected+1),554,210,14,g.accent)
	g.label(stage.name,553,238,26)
	g.label(map_name(stage).to_upper(),554,287,15,g.DIM)
	var plan=Control.new()
	plan.position=Vector2(555,318)
	plan.size=Vector2(212,230)
	plan.mouse_filter=Control.MOUSE_FILTER_IGNORE
	g.ui.add_child(plan)
	if layouts.is_empty():layouts=JSON.parse_string(FileAccess.get_file_as_string("res://art/routes.json"))
	plan.draw.connect(draw_layout.bind(plan,stage))
	g.label("●  Cổng địch",554,551,13,AMBER)
	g.label("▲  Bạn",690,551,13,g.accent)
	g.label("Hạ toàn bộ %d đối thủ"%stage.enemies.count,797,286,20)
	var desc=g.label("",797,326,16,g.DIM)
	desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	desc.size=Vector2(410,100)
	desc.text=stage.description
	g.label("VŨ KHÍ ĐỐI PHƯƠNG",797,432,14,g.accent)
	var guns=[]
	for code in GUNS:
		var count=stage.enemies.weapons.count(code)
		if count>0:guns.append("%d × %s"%[count,code])
	g.label("   /   ".join(guns),797,457,17)
	g.label("Thời gian chuẩn     "+stamp(int(stage.par_time)*1000),797,508,16)
	g.label("Quá giờ chuẩn vẫn có thể qua ải.",797,538,15,g.DIM)

# Briefing preview uses only static cover and the designated entrances.
func draw_layout(canvas,stage):
	var area=Rect2(Vector2.ZERO,canvas.size)
	canvas.draw_rect(area,Color("0b141f"))
	for i in range(1,5):
		canvas.draw_line(Vector2(i*42,0),Vector2(i*42,230),STEEL)
		canvas.draw_line(Vector2(0,i*46),Vector2(212,i*46),STEEL)
	if stage.map is String:
		draw_site(canvas,stage,maps[stage.map])
		return
	var origin=Vector2(106,202)
	for box in layouts[int(stage.map)]:
		var size=Vector2(box[2],box[4])*4.8
		var pos=origin+Vector2(box[0],box[1])*4.8-size*.5
		canvas.draw_rect(Rect2(pos,size),Color("74889b") if box[3]>=1.8 else Color("405468"))
	for gate_id in stage.enemies.opposing_gates:
		canvas.draw_circle(origin+Vector2((gate_id-2)*7.5,-38)*4.8,4.,AMBER)
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(106,205),Vector2(100,217),Vector2(112,217)]),g.accent)

func draw_site(canvas,stage,site):
	var scale=minf(200./site.bounds.size.x,208./site.bounds.size.y)
	var offset=canvas.size*.5-site.bounds.get_center()*scale
	for box in site.solids:
		if box.position.y>5.:continue
		var size=Vector2(box.size.x,box.size.z)*scale
		var pos=offset+Vector2(box.position.x,box.position.z)*scale
		canvas.draw_rect(Rect2(pos,size),Color("345266") if box.position.y>1. and box.size.y<.6 else Color("8399ad"))
	for r in site.terrain.ramps:
		var mid=offset+r.area.get_center()*scale
		canvas.draw_rect(Rect2(offset+r.area.position*scale,r.area.size*scale),Color("347772"))
		var side=r.axis.orthogonal()*4.
		canvas.draw_polyline(PackedVector2Array([mid+side,mid+r.axis*6.,mid-side]),g.accent,2.)
	var gates=site.opposing_gates()
	for id in stage.enemies.opposing_gates:
		canvas.draw_circle(offset+site.gates[gates[int(id)]].point*scale,4.,AMBER)
	var p=offset+Vector2(site.spawn.x,site.spawn.z)*scale
	canvas.draw_colored_polygon(PackedVector2Array([p+Vector2(0,-6),p+Vector2(-6,6),p+Vector2(6,6)]),g.accent)

func result_screen():
	var s=stages[selected]
	var r=last_result
	g.shell(6,"")
	var ink=g.accent if r.won else AMBER
	g.label("VƯỢT ẢI    /    %02d    /    %s    /    Lv %d"%[selected+1,map_name(s),level],138,124,16,ink)
	g.label("Qua ải" if r.won else "Thất bại",136,161,46,ink)
	g.label(s.name,139,237,25)
	g.panel(138,301,1004,122,STEEL)
	var values=[["THỜI GIAN",stamp(r.ms)],["ĐÃ HẠ","%d / %d"%[r.cleared,s.enemies.count]],["SỐ LẦN ỒN",str(r.loud)],["MẠNG MẤT",str(r.lost)]]
	for i in values.size():
		g.label(values[i][0],164+248*i,324,14,g.DIM)
		g.label(values[i][1],164+248*i,355,27)
	var status="Đạt chuẩn" if r.par else "Vượt thời gian chuẩn"
	if not r.won:status="Rơi từ độ cao" if r.get("fell",false) else "Bạn đã bị hạ"
	if r.improved:status+="    •    Kỷ lục mới"
	g.label(status,138,449,20,ink)
	g.label("Chuẩn  "+stamp(int(s.par_time)*1000)+"      /      Kỷ lục  "+record(s),138,492,17,g.DIM)
	g.btn("Chơi lại",138,574,213,launch,not r.won,54)
	if r.won and selected+1<stages.size():
		g.btn("Ải tiếp    →",366,574,213,next_stage,true,54)
	g.btn("Về chọn ải",911,574,231,screen,r.won and selected+1==stages.size(),54)
