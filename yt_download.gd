extends RefCounted
# Tải tiếng từ một video YouTube bằng yt-dlp chạy nền. Không chặn khung hình.
const TIMEOUT=600000
var pid=-1
var pipes={}
var folder=""
var video=""
var started=0
var error=""

func busy():
	return video!=""

# Ưu tiên chương trình đặt trong thư mục tools của dự án, sau đó tới PATH.
func local_tool(name):
	var path=ProjectSettings.globalize_path("res://tools/"+name+".exe")
	return path if FileAccess.file_exists(path) else ""

func start(id):
	error=""
	folder=ProjectSettings.globalize_path("user://yt_"+str(OS.get_process_id()))
	clean()
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:
		error="Không tạo được thư mục tải tạm."
		return false
	var args=["--ignore-config","--no-playlist","--quiet","--no-warnings","--no-progress",
		"--encoding","utf-8","--windows-filenames","--max-filesize","256M","--match-filter","!is_live",
		"-f","bestaudio/best","-x","--audio-format","mp3","--audio-quality","4",
		"-o",folder.path_join("%(title).70B [%(id)s].%(ext)s")]
	if local_tool("ffmpeg")!="":args.append_array(["--ffmpeg-location",local_tool("ffmpeg").get_base_dir()])
	if local_tool("deno")!="":args.append_array(["--js-runtimes","deno:"+local_tool("deno")])
	args.append_array(["--","https://www.youtube.com/watch?v="+id])
	var program=local_tool("yt-dlp")
	pipes=OS.execute_with_pipe(program if program!="" else "yt-dlp",PackedStringArray(args))
	if pipes.is_empty():
		error="Không tìm thấy yt-dlp. Đặt yt-dlp.exe vào thư mục tools."
		return false
	pid=pipes.pid
	video=id
	started=Time.get_ticks_msec()
	return true

func seconds():
	return (Time.get_ticks_msec()-started)/1000

# Trả về "" khi đang chạy hoặc lỗi; trả về đường dẫn MP3 khi xong.
func poll():
	if not busy():return ""
	if OS.is_process_running(pid):
		if Time.get_ticks_msec()-started>TIMEOUT:
			cancel()
			error="Tải quá 10 phút nên đã dừng."
		return ""
	var code=OS.get_process_exit_code(pid)
	var log_text=pipes.stderr.get_buffer(8192).get_string_from_utf8()
	pipes={}
	pid=-1
	video=""
	if code==0:
		for file in DirAccess.get_files_at(folder):
			if file.to_lower().ends_with(".mp3"):return folder.path_join(file)
		error="Không có âm thanh. Video trực tiếp hoặc quá lớn thì không tải được."
	else:
		error=explain(log_text)
	clean()
	return ""

func explain(text):
	var low=text.to_lower()
	if low.contains("ffmpeg") or low.contains("ffprobe"):return "Thiếu ffmpeg/ffprobe. Đặt cả hai vào thư mục tools."
	if low.contains("sign in") or low.contains("private video"):return "Video này yêu cầu đăng nhập hoặc riêng tư, không tải được."
	if low.contains("javascript") or low.contains("requested format"):return "YouTube từ chối. Cập nhật yt-dlp và cài Deno."
	for line in text.split("\n"):
		if line.begins_with("ERROR"):
			print(text)
			return line.left(90)
	print(text)
	return "yt-dlp báo lỗi. Xem bảng Output."

func cancel():
	if pid>0 and OS.is_process_running(pid):OS.kill(pid)
	pid=-1
	pipes={}
	video=""
	clean()

func clean():
	if folder=="" or not DirAccess.dir_exists_absolute(folder):return
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
