extends RefCounted
const Layout=preload("res://map_data.gd")
const EXAMPLE="res://examples/harbor.json"
const STAGE2="res://examples/stage2_test.json"
const HILL="res://examples/hill_test.json"
var g
var root="res://maps"
var entries=[]
var selected=""
var current
var edit
var notice
var page=0
var row=-1
var draft=""
var report=""

func _init(game):
	g=game
	if g.testing:root="user://map_tests"
	entries=g.cfg.get_value("maps","list",[]).duplicate(true)
	selected=g.cfg.get_value("maps","selected","")
	for i in entries.size():
		if entries[i].file==selected:
			current=parse(read_entry(i))
			if current:row=i
			break
	if not current:selected=""

func read_entry(i):
	var key=entries[i].file
	if key!=key.get_file() or not key.begins_with("af_") or not key.ends_with(".json"):return ""
	return read(root.path_join(key))

func read(path):
	var f=FileAccess.open(path,FileAccess.READ)
	if f and f.get_length()<=Layout.MAX_BYTES:return f.get_as_text()
	return ""

func parse(source):
	var data=Layout.new()
	report=data.validate(source)
	return data if report=="" else null

# Built-in missions use a fixed asset list, never a path supplied by JSON.
const MISSION_MAPS={"forest_night":"res://examples/forest_night.json","pine_pass":"res://examples/pine_pass.json","garage":"res://examples/garage.json"}
const OFFLINE_FOREST := "forest_night_offline"
const OFFLINE_CAMP_PROPS := [
	{"kind":"container20","x":-14.0,"z":-34.0,"yaw":90.0},
	{"kind":"sandbag_line","x":10.0,"z":-27.5},
	{"kind":"watchtower","x":14.0,"z":-45.0},
]

static func mission_source(key: String) -> String:
	var source_key="forest_night" if key==OFFLINE_FOREST else key
	var file=FileAccess.open(MISSION_MAPS[source_key],FileAccess.READ)
	if not file or file.get_length()>Layout.MAX_BYTES:return ""
	var source=file.get_as_text()
	if key!=OFFLINE_FOREST:return source
	var doc=JSON.parse_string(source)
	if not doc is Dictionary or not doc.get("props") is Array:return ""
	doc.props.append_array(OFFLINE_CAMP_PROPS.duplicate(true))
	return JSON.stringify(doc)

func mission_map(key):
	var result=prepare_mission_map(key)
	report=result.error
	return result.layout

# This preparation creates private data only. Scene nodes and rendering stay on the main thread.
static func prepare_mission_map(key):
	if not MISSION_MAPS.has(key) and key!=OFFLINE_FOREST:
		return {"layout":null,"error":"Không tìm thấy nhiệm vụ."}
	var source=mission_source(key)
	if source.is_empty():return {"layout":null,"error":"Không đọc được dữ liệu nhiệm vụ."}
	var data=Layout.new()
	var forest=key in ["pine_pass","forest_night",OFFLINE_FOREST]
	if forest:data.set_meta("forest_rocks",true)
	if key==OFFLINE_FOREST:data.set_meta("west_container",true)
	var baked="res://examples/"+key+".afnav" if forest else ""
	var error=data.validate(source,baked)
	return {"layout":data if error=="" else null,"error":error}

static func prepare_mission_map_into(key,result):
	var prepared=prepare_mission_map(key)
	result["layout"]=prepared.layout
	result["error"]=prepared.error

func persist():
	g.cfg.set_value("maps","list",entries)
	g.cfg.set_value("maps","selected",selected)
	g.save()

func reset():
	selected=""
	current=null
	persist()

func select_map(data,key):
	current=data
	selected=key
	g.cfg.set_value("options","Drill",4)
	g.cfg.set_value("options","Zone",1)
	persist()

func save_copy(source):
	var data=parse(source)
	if not data:return false
	var key="af_%d_%d.json"%[Time.get_ticks_usec(),randi()]
	var path=root.path_join(key)
	var folder=ProjectSettings.globalize_path(root)
	if DirAccess.make_dir_recursive_absolute(folder)!=OK or FileAccess.file_exists(path):
		report="Không tạo được thư mục maps hoặc tên tệp đã tồn tại."
		return false
	var file=FileAccess.open(path,FileAccess.WRITE)
	if not file:
		report="Không thể ghi bản đồ."
		return false
	file.store_string(source)
	file.close()
	if read(path)!=source:
		report="Lỗi khi kiểm tra tệp đã lưu."
		return false
	entries.push_front({"name":data.doc.name,"file":key})
	row=0
	page=0
	select_map(data,key)
	report="Đã lưu bản mới và chọn cho Duel." if g.save_ok else "Đã ghi JSON nhưng không lưu được hồ sơ."
	return true

func open():
	page=maxi(0,row)/6
	draft=read_entry(row) if row>=0 else read(EXAMPLE)
	draw()
	check()

func show_entry(i):
	row=i
	draft=read_entry(row) if row>=0 else read(STAGE2 if i==-3 else (HILL if i==-2 else EXAMPLE))
	draw()
	check()

func check():
	var data=parse(edit.text)
	if data:
		report="%s    •    %.1f × %.1f m    /    %d vật cản    /    %d cửa    /    %d điểm nấp"%[data.doc.name,data.bounds.size.x,data.bounds.size.y,data.solids.size()+(data.terrain.features if data.terrain else 0),data.gates.size(),data.cover.size()]
	update_report(data!=null)
	return data

func update_report(ok):
	notice.text=report.left(103)
	notice.modulate=g.accent if ok else Color("ff947d")

func commit():
	draft=edit.text
	var ok=save_copy(draft)
	if ok:draw()
	update_report(ok)

func play():
	var data=check()
	if not data:return
	if data.opposing_gates().is_empty():
		report="Duel cần cửa ở biên đối diện, cách 6–12 m trở lên theo hướng nhìn. Kiểm tra player và gates."
		update_report(false)
		return
	var key=entries[row].file if row>=0 and edit.text==read_entry(row) else ""
	if key=="":
		if not save_copy(edit.text):
			update_report(false)
			return
	else:select_map(data,key)
	g.home()

func forget():
	if row<0:return
	if selected==entries[row].file:reset()
	entries.remove_at(row)
	persist()
	page=0
	show_entry(-1)
	report="Đã gỡ khỏi danh sách. Tệp trong maps vẫn được giữ."
	update_report(true)

func turn(delta):
	draft=edit.text
	page+=delta
	draw()

func browse(exporting):
	if exporting and not check():return
	var popup=FileDialog.new()
	g.ui.add_child(popup)
	popup.access=FileDialog.ACCESS_FILESYSTEM
	popup.file_mode=FileDialog.FILE_MODE_SAVE_FILE if exporting else FileDialog.FILE_MODE_OPEN_FILE
	popup.add_filter("*.json","AimForge JSON")
	if exporting:popup.current_file="arena.json"
	popup.file_selected.connect(file_action.bind(exporting))
	popup.canceled.connect(popup.queue_free)
	popup.file_selected.connect(func(_p):popup.queue_free())
	popup.popup_centered(Vector2i(900,520))

func file_action(path,exporting):
	if path.get_extension().to_lower()!="json":
		report="Hãy chọn tệp .json."
		update_report(false)
		return
	if exporting:
		var f=FileAccess.open(path,FileAccess.WRITE)
		if f:
			f.store_string(edit.text)
			f.close()
		var ok=f!=null and read(path)==edit.text
		report="Đã xuất JSON." if ok else "Không thể xuất JSON."
		update_report(ok)
		return
	var src=read(path)
	if src.is_empty():
		report="Không đọc được tệp, tệp trống hoặc vượt 2 MiB."
		update_report(false)
		return
	row=-1
	draft=src
	draw()
	check()

func draw():
	g.shell(6,"")
	g.label("Map tùy chỉnh",65,100,30)
	g.tip(g.btn("Cầu thang",402,104,128,show_entry.bind(-3),false,41),"Mở Khu tập kết 02 để thử cầu thang, khe bắn, song sắt và vật cản xoay.")
	g.tip(g.btn("Đồi thử",542,104,126,show_entry.bind(-2),false,41),"Mở mẫu địa hình đồi, cao nguyên và rãnh. Chọn cho Duel để chạy thử.")
	g.tip(g.btn("Mẫu mới",679,104,126,show_entry.bind(-1),false,41),"Mở lại mẫu Cảng Lam. Thay tên và chỉnh JSON để tạo sân riêng.")
	g.btn("Nhập JSON",816,104,128,browse.bind(false),false,41)
	g.btn("Xuất JSON",955,104,128,browse.bind(true),false,41)
	g.btn("Quay lại",1094,104,120,g.home,false,41)
	g.panel(65,166,314,418,Color("111d29"))
	g.label("ĐÃ LƯU    /    %02d"%entries.size(),85,184,15,g.accent)
	if entries.is_empty():
		g.label("Thêm map đầu tiên",85,234,18)
		g.label("Dán JSON vào khung bên phải\nhoặc nhấn Nhập JSON.\nKiểm tra rồi lưu để chơi lại.",85,275,16,g.DIM)
	for j in 6:
		var i=page*6+j
		if i>=entries.size():break
		var b=g.btn(("●  " if selected==entries[i].file else "")+entries[i].name,81,223+49*j,282,show_entry.bind(i),row==i,42)
		b.clip_text=true
	if page>0:g.btn("‹",82,530,48,turn.bind(-1),false,36)
	g.label("%d / %d"%[page+1,maxi(1,ceili(entries.size()/6.))],199,538,15,g.DIM)
	if (page+1)*6<entries.size():g.btn("›",314,530,48,turn.bind(1),false,36)
	edit=CodeEdit.new()
	edit.position=Vector2(398,166)
	edit.size=Vector2(816,418)
	edit.gutters_draw_line_numbers=true
	edit.add_theme_font_size_override("font_size",15)
	edit.text=draft
	g.ui.add_child(edit)
	notice=g.label("",67,592,16,g.accent)
	if row>=0:g.tip(g.btn("Gỡ khỏi danh sách",65,628,202,forget,false,40),"Chỉ gỡ khỏi danh sách, giữ tệp JSON.")
	g.btn("Kiểm tra",636,628,147,check,false,40)
	g.tip(g.btn("Lưu bản mới",795,628,161,commit,false,40),"Luôn tạo bản mới, giữ nguyên tệp gốc.")
	g.tip(g.btn("Chọn cho Duel    →",968,628,246,play,true,40),"Lưu thay đổi thành bản mới nếu cần, rồi xem sân trên màn Chơi.")
	g.hint_default="Dùng MAP_PROMPT.md để tạo JSON. Mỗi cửa nhận một bot, tối đa 5 bot. Chọn sân có sẵn để trở về bản đồ mặc định."
	g.hint_line.text=g.hint_default
