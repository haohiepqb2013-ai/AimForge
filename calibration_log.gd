extends RefCounted
# One ASCII CSV row per completed trial. Never write during a measured block.
const HEADER="version,session,order,game_id,dpi,width,height,stage,block,trial,warmup,drill,seed,sens,cm360,fov_horizontal_deg,fov_game,angle_deg,diameter_deg,onset_ms,hit_ms,shots,stop_error_deg,on_target_ms,fps,duration_ms,score,unstable_fps,context_changed"
const LIMIT=2097152
var path="user://lab_trials_v1.csv"
var session=""
var sequence=0
var pending=PackedStringArray()
var failed=false

func begin():
	session="%d-%d-%d"%[int(Time.get_unix_time_from_system()),OS.get_process_id(),Time.get_ticks_usec()]
	sequence=0

func append(values:Array):
	sequence+=1
	pending.append("1,%s,%d,"%[session,sequence]+",".join(values.map(func(v):return str(v))))

func flush()->bool:
	if pending.is_empty():return not failed
	var body="\n".join(pending)+"\n"
	var exists=FileAccess.file_exists(path)
	var f=FileAccess.open(path,FileAccess.READ_WRITE if exists else FileAccess.WRITE)
	if f and f.get_length()+body.length()>LIMIT:
		f.close()
		var full=ProjectSettings.globalize_path(path)
		if DirAccess.rename_absolute(full,full+".prev")!=OK:
			failed=true
			return false
		f=FileAccess.open(path,FileAccess.WRITE)
	failed=true
	if f:
		f.seek_end()
		if f.get_position()==0:f.store_line(HEADER)
		f.store_string(body)
		f.flush()
		failed=f.get_error()!=OK
		f.close()
	if not failed or pending.size()>500:pending.clear()
	return not failed

func export_csv()->String:
	if not flush() or not FileAccess.file_exists(path):return ""
	var dest="user://AimForge_Lab.csv"
	var out=FileAccess.open(dest,FileAccess.WRITE)
	if not out:return ""
	out.store_line(HEADER)
	for source in [path+".prev",path]:
		if not FileAccess.file_exists(source):continue
		var f=FileAccess.open(source,FileAccess.READ)
		if not f:return ""
		if f.get_line()!=HEADER:return ""
		out.store_buffer(f.get_buffer(f.get_length()-f.get_position()))
	out.flush()
	if out.get_error()!=OK:return ""
	out.close()
	return ProjectSettings.globalize_path(dest)
