extends RefCounted

const LIMIT=24000
const PARTS=["process","ai","sight","bot_pose","bullets","effects","audio","hud","height_ray","blocked","path","grass","trees","treatment"]
const EVENTS=["shot","hit","spray","sever","treatment","bot_state","wound","debris"]
const COLS=34
static var active=false
static var comparison=""
static var counts=PackedInt64Array()
static var data=PackedInt64Array()
static var row=0
static var last=0
static var viewport:RID
static var tree:SceneTree
static var scan_count=0
static var solid_checks=0
static var destination=""
static var gpu_name=""
static var origin_unix=0.
static var origin_ticks=0

static func begin(game,output=""):
	if active or (game.online() and not game.room.solo):return false
	tree=game.get_tree()
	viewport=tree.root.get_viewport_rid()
	destination=output
	row=0
	scan_count=0
	solid_checks=0
	data.resize(COLS*LIMIT)
	counts.resize(PARTS.size()+EVENTS.size())
	counts.fill(0)
	gpu_name=RenderingServer.get_video_adapter_name()
	origin_unix=Time.get_unix_time_from_system()
	origin_ticks=Time.get_ticks_usec()
	last=0
	RenderingServer.viewport_set_measure_render_time(viewport,true)
	active=true
	RenderingServer.frame_post_draw.connect(sample)
	return true

static func clock():
	return Time.get_ticks_usec() if active else 0

static func finish_part(index:int,start:int):
	if start and active:counts[index]+=Time.get_ticks_usec()-start

static func event(index:int):
	if active:counts[PARTS.size()+index]+=1

static func sample():
	if not active:return
	var now=Time.get_ticks_usec()
	if last and row<LIMIT:
		var offset=row*COLS
		data[offset]=now
		data[offset+1]=now-last
		# Godot publishes the maximum single physics step over a roughly one-second
		# window. Keep the CSV header for existing readers and describe it in metadata.
		data[offset+2]=roundi(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000000.)
		data[offset+3]=roundi(Performance.get_monitor(Performance.TIME_PROCESS)*1000000.)
		data[offset+4]=roundi(RenderingServer.viewport_get_measured_render_time_cpu(viewport)*1000.)
		data[offset+5]=roundi(RenderingServer.viewport_get_measured_render_time_gpu(viewport)*1000.)
		data[offset+6]=roundi(RenderingServer.get_frame_setup_time_cpu()*1000.)
		data[offset+7]=int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		data[offset+8]=int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
		data[offset+9]=scan_count
		data[offset+10]=solid_checks
		data[offset+11]=int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		for i in counts.size():data[offset+12+i]=counts[i]
		row+=1
	last=now
	counts.fill(0)
	scan_count=0
	solid_checks=0

static func stop():
	if not active:return ""
	active=false
	RenderingServer.frame_post_draw.disconnect(sample)
	RenderingServer.viewport_set_measure_render_time(viewport,false)
	var file_path=destination
	if file_path=="":
		var stamp=Time.get_datetime_string_from_system().replace(":","-")
		file_path="user://aimforge-trace-%s-%d.csv"%[stamp,Time.get_ticks_msec()]
	var file=FileAccess.open(file_path,FileAccess.WRITE)
	if not file:
		push_warning("Không lưu được dữ liệu F9")
		return ""
	var meta=FileAccess.open(file_path+".meta.json",FileAccess.WRITE)
	if meta:
		meta.store_string(JSON.stringify({"gpu":gpu_name,"case":comparison,"origin_unix":origin_unix,"origin_ticks_us":origin_ticks,"frames":row,"truncated":row==LIMIT,"physics_us_semantics":"Godot maximum single physics step in the last published ~1s window","engine_process_us_semantics":"Godot maximum process duration in the last published ~1s window"}))
		meta.close()
	var header=PackedStringArray(["ticks_us","frame_us","physics_us","engine_process_us","viewport_cpu_us","viewport_gpu_us","render_setup_us","draw_calls","nodes","rays","solid_tests","primitives"])
	for key in PARTS:header.append(key+"_us")
	for key in EVENTS:header.append(key)
	file.store_csv_line(header)
	var line=PackedStringArray()
	line.resize(COLS)
	for r in row:
		for c in COLS:line[c]=str(data[r*COLS+c])
		file.store_csv_line(line)
	file.close()
	data.clear()
	return ProjectSettings.globalize_path(file_path)

