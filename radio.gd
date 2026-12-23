extends Node
# Two independent mixes. The music deck survives page changes and slot changes.
const MAX_BYTES=33554432
const PATH="res://sound/"
const DEMO="Afterlight   •   AIM FORGE"
var g
var tracks=[]
var index=0
var page=0
var repeat=false
var speaker_on=true
var music_level=.38
var stereo=AudioStreamPlayer.new()
var speaker=AudioStreamPlayer3D.new()
var laser=AudioStreamPlayer.new()
var request=HTTPRequest.new()
var pending=""
var pool=[]
var spatial=[]
var effects={}
var channel=0
var pos_channel=0
var elapsed=0.
var laser_gain=0.
var duck=0.
var level=0.
var status=""
var message
var title
var play_btn
var url
var slider
var counter
var fade=0.
var rng=RandomNumberGenerator.new()
var last_lock=0.
var step_cd=0.
var last_walk=Vector3.ZERO
var distance=0.
var meters=[]
var led
var drag=false
var paused=false
func setup(game):
	g=game
	rng.randomize()
	tracks=g.cfg.get_value("music","tracks",[])
	index=clampi(int(g.cfg.get_value("music","current",0)),0,tracks.size())
	repeat=g.cfg.get_value("music","repeat",false)
	speaker_on=g.cfg.get_value("music","speaker",true)
	music_level=clampf(g.cfg.get_value("music","level",.38),0.,1.)
	page=index/5
	for obj in [stereo,speaker,laser,request]:add_child(obj)
	stereo.finished.connect(ended)
	speaker.unit_size=14.
	stereo.volume_db=-80.
	speaker.volume_db=-80.
	speaker.max_db=0.
	speaker.attenuation_model=AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	speaker.panning_strength=.69
	speaker.attenuation_filter_cutoff_hz=12500.
	request.body_size_limit=MAX_BYTES
	request.timeout=38.
	request.max_redirects=3
	request.request_completed.connect(downloaded)
	for i in 15:
		var snd=AudioStreamPlayer.new()
		add_child(snd)
		pool.append(snd)
	for i in 9:
		var snd=AudioStreamPlayer3D.new()
		add_child(snd)
		snd.unit_size=9.
		snd.max_db=0.
		snd.panning_strength=.93
		spatial.append(snd)
	for n in ["shot0","shot1","shot2","shot3","shot4","hit","head","drop","seat","rack","plate","switch","step","hurt","lock","out","wrap","confirm","heal","laser"]:
		var sample=AudioStreamWAV.load_from_file(PATH+n+".wav")
		effects[n]=sample
	laser.stream=effects.laser
	laser.stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
	laser.stream.loop_end=laser.stream.mix_rate/2
func save():
	g.cfg.set_value("music","tracks",tracks)
	g.cfg.set_value("music","current",index)
	g.cfg.set_value("music","repeat",repeat)
	g.cfg.set_value("music","speaker",speaker_on)
	g.cfg.set_value("music","level",music_level)
	g.save()
func play(n,gain=.78,location=null):
	var v=g.opt("Volume")
	if v<=0. or not effects.has(n):return
	if n.begins_with("shot") or n in ["hit","head","hurt","rack","out","confirm"]:
		duck=.21
	var snd
	if location==null:
		snd=pool[channel]
		channel=(channel+1)%pool.size()
	else:
		snd=spatial[pos_channel]
		pos_channel=(pos_channel+1)%spatial.size()
		snd.position=location
	snd.stream=effects[n]
	snd.volume_db=linear_to_db(v*gain*.75)
	snd.pitch_scale=rng.randf_range(.958,1.043)
	snd.play()
func shot(id,pos=null):
	play("shot"+str(id),.92 if pos==null else 1.,pos)
func fixture():
	# Fixed, visible sound source above the boundary, outside playable lanes.
	last_walk=g.cam.position
	distance=0.
	speaker.position=Vector3(-20.4,4.45,-12.1) if g.free_zone() else Vector3(-12.,4.7,-4.2)
	if not speaker_on or g.mode==3:return
	var cabinet=Node3D.new()
	g.arena.add_child(cabinet)
	cabinet.position=speaker.position
	cabinet.rotation.y=1.24 if g.free_zone() else .98
	g.mesh(cabinet,Vector3(0,-2.3,0),Vector3(.058,4.6,.058),Color("394453"))
	g.mesh(cabinet,Vector3.ZERO,Vector3(.8,1.21,.46),Color("1b2430"))
	for i in 2:
		var y=.29 if i==0 else -.19
		var d=.32 if i==0 else .53
		g.mesh(cabinet,Vector3(0,y,.22),Vector3(d,d,.14),Color("535f6d"),true)
		g.mesh(cabinet,Vector3(0,y,.24),Vector3(d*.78,d*.78,.13),Color("11161d"),true)
		g.mesh(cabinet,Vector3(0,y,.28),Vector3(d*.38,d*.38,.11),Color("485461"),true)
	led=g.mesh(cabinet,Vector3(0,-.533,.241),Vector3(.54,.03,.023),g.accent,false,true)
func _process(dt):
	elapsed+=dt
	last_lock=maxf(0.,last_lock-dt)
	step_cd=maxf(0.,step_cd-dt)
	var active=g.playing and g.elapsed>=0.
	var firing=active and (g.mode==1 or (g.mode==3 and g.lab.is_tracking())) and g.held(9)
	var power=(.27 if g.gear.lock else .145)*g.opt("Volume") if firing else 0.
	laser_gain=move_toward(laser_gain,power,dt*1.8)
	if laser_gain>.001:
		laser.volume_db=linear_to_db(laser_gain)
		laser.pitch_scale=1.39 if g.gear.lock else 1.
		if not laser.playing:laser.play()
	elif laser.playing:laser.stop()
	if active and g.mode!=3:
		var d=g.base_pos.distance_to(last_walk)
		if d<1. and g.jump_y<=.01:distance+=d
		if distance>1.6 and step_cd<=0.:
			distance=0.
			step_cd=.22
			play("step",.29 if g.crouch<.3 else .16)
		last_walk=g.base_pos
	var spatial_mode=g.playing and speaker_on
	fade=move_toward(fade,1. if spatial_mode else 0.,dt*3.7)
	duck=maxf(0.,duck-dt)
	level=move_toward(level,.60 if duck>0 else 0.,dt*(24. if duck>0 else 1.78))
	var loud=music_level*.57*(1.-level)
	stereo.volume_db=linear_to_db(maxf(.00001,loud*(1.-fade)))
	speaker.volume_db=linear_to_db(maxf(.00001,loud*fade))
	if is_instance_valid(led):led.visible=stereo.playing and not paused and (sin(elapsed*11.72)>.0)
	if is_instance_valid(slider) and slider.is_inside_tree():
		var now=stereo.get_playback_position() if stereo.stream else 0.
		var length=stereo.stream.get_length() if stereo.stream else 0.
		slider.max_value=maxf(.1,length)
		if not drag:slider.set_value_no_signal(now)
		counter.text=stamp(now)+"   /   "+stamp(length)
		play_btn.text="Tạm dừng" if stereo.playing and not paused else "Phát"
		message.text=status
		for i in meters.size():
			var h=3.+(16.+13.*sin(i*3.8+elapsed*6.7)+9.*sin(i*.48+elapsed*11.7))*(minf(1.,music_level*2.) if stereo.playing and not paused else 0.)
			meters[i].position.y=307-h*.5
			meters[i].size.y=h
func stamp(t):
	return "%d:%02d"%[int(t/60.),int(t)%60]
func decode(data):
	if data.size()<44 or data.size()>MAX_BYTES:return null
	if data.slice(0,4)=="RIFF".to_ascii_buffer() and data.slice(8,12)=="WAVE".to_ascii_buffer():return AudioStreamWAV.load_from_buffer(data)
	if data.slice(0,4)=="OggS".to_ascii_buffer():return AudioStreamOggVorbis.load_from_buffer(data)
	if data.slice(0,3)=="ID3".to_ascii_buffer() or (data[0]==255 and data[1]&224==224):return AudioStreamMP3.load_from_buffer(data)
	return null
func track_name(i):
	return DEMO if i==0 else tracks[i-1].title
func source(i):
	if i==0:return PATH+"afterlight.ogg"
	var file=str(tracks[i-1].file)
	if file.get_file()!=file or not file.begins_with("af_"):return ""
	return "res://music/"+file
func play_index(i,prepared=null):
	var choice=posmod(i,tracks.size()+1)
	var sample=prepared
	if sample==null:
		var file=source(choice)
		if FileAccess.file_exists(file):sample=decode(FileAccess.get_file_as_bytes(file))
	if not sample or sample.get_length()<=0:
		status="Không mở được bài này. Hãy thêm lại tệp âm thanh."
		return
	index=choice
	page=int(index/5.)
	paused=false
	for player in [stereo,speaker]:
		player.stop()
		player.stream=sample
		player.stream_paused=false
		player.play()
	status="Đang phát   •   "+track_name(index).left(41)
	save()
	redraw()
func toggle():
	if not stereo.stream:
		play_index(index)
		return
	paused=not paused
	stereo.stream_paused=paused
	speaker.stream_paused=paused
	status="Đã tạm dừng" if paused else "Đang phát   •   "+track_name(index).left(40)
func ended():
	if repeat:
		play_index(index,stereo.stream)
	else:play_index(index+1)
func skip(amount=1):
	play_index(index+amount)
func remove(i):
	if i<=0 or i>tracks.size():return
	if i==index:
		stereo.stop()
		speaker.stop()
		stereo.stream=null
		speaker.stream=null
		index=0
	elif i<index:index-=1
	tracks.remove_at(i-1)
	status="Đã gỡ khỏi danh sách. Tệp gốc được giữ nguyên."
	save()
	redraw()
func add_data(data,name):
	var stream=decode(data)
	if not stream or stream.get_length()<=0:
		status="Cần MP3, Ogg Vorbis hoặc WAV hợp lệ, tối đa 32 MB."
		return false
	var base=ProjectSettings.globalize_path("res://music")
	if DirAccess.make_dir_recursive_absolute(base)!=OK:
		status="Không thể tạo thư mục music."
		return false
	var ext=".mp3" if stream is AudioStreamMP3 else (".ogg" if stream is AudioStreamOggVorbis else ".wav")
	var fname="af_"+str(Time.get_ticks_usec())+"_"+str(rng.randi())+ext
	var f=FileAccess.open(base.path_join(fname),FileAccess.WRITE)
	if not f:
		status="Không ghi được thư viện nhạc."
		return false
	f.store_buffer(data)
	var ok=f.get_error()==OK and f.get_position()==data.size()
	f.close()
	if not ok:
		status="Không lưu đủ dữ liệu. Kiểm tra dung lượng trống."
		return false
	var clean=str(name).get_file().get_basename().replace("\n"," ").strip_edges().left(78)
	if clean=="":clean="Bài "+str(tracks.size()+1)
	tracks.append({"title":clean,"file":fname})
	play_index(tracks.size(),stream)
	return true
func local_file(path):
	var f=FileAccess.open(path,FileAccess.READ)
	if not f or f.get_length()>MAX_BYTES:
		status="Không đọc được tệp hoặc tệp vượt 32 MB."
		return
	add_data(f.get_buffer(f.get_length()),path)
func pick():
	var dialog=FileDialog.new()
	g.ui.add_child(dialog)
	dialog.access=FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode=FileDialog.FILE_MODE_OPEN_FILE
	dialog.add_filter("*.mp3, *.ogg, *.wav","Âm thanh")
	dialog.file_selected.connect(local_file)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(850,520))
func fetch():
	var link=url.text.strip_edges()
	if not pending.is_empty():
		request.cancel_request()
		pending=""
		status="Đã hủy tải."
		redraw()
		return
	if not link.begins_with("https://") or link.length()>3072 or link.contains("\n") or link.contains("\r") or link.split("/")[2].contains("@") or link.split("/")[2].is_empty():
		status="Dán URL HTTPS trực tiếp tới tệp âm thanh."
		return
	pending=link.split("?")[0].split("#")[0].get_file().uri_decode()
	if pending.is_empty():pending="Bản nhạc trực tuyến"
	var err=request.request(link)
	if err!=OK:
		pending=""
		status="Không gửi được yêu cầu tải."
	else:status="Đang tải tệp âm thanh…"
	redraw()
func downloaded(result,code,_headers,data):
	if pending.is_empty():return
	var filename=pending
	pending=""
	if result==HTTPRequest.RESULT_SUCCESS and code==200:
		if add_data(data,filename):return
	elif result==HTTPRequest.RESULT_BODY_SIZE_LIMIT_EXCEEDED:status="Tệp lớn hơn 32 MB."
	else:status="Tải thất bại. Kiểm tra mạng và URL trực tiếp."
	redraw()
func redraw():
	if is_instance_valid(slider) and slider.is_inside_tree():g.settings()
func toggle_loop():
	repeat=not repeat
	save()
	redraw()
func toggle_speaker():
	speaker_on=not speaker_on
	save()
	redraw()
func turn(p):
	page=p
	redraw()
func set_level(x,music,l):
	l.text="%d%%"%roundi(100*x)
	if music:music_level=x
	else:g.cfg.set_value("options","Volume",x)
	save()
func volume(name,y,music):
	var start=music_level if music else g.opt("Volume")
	g.label(name,101,y,16,g.INK)
	var l=g.label("%d%%"%roundi(start*100),528,y,16,g.DIM)
	var knob=HSlider.new()
	knob.position=Vector2(237,y+4)
	knob.size=Vector2(271,19)
	knob.max_value=1
	knob.step=.01
	knob.value=start
	knob.value_changed.connect(set_level.bind(music,l))
	g.ui.add_child(knob)
func seek(value):
	if not stereo.stream:return
	for p in [stereo,speaker]:
		p.seek(value)
		p.stream_paused=paused
func draw():
	meters=[]
	drag=false
	var count=tracks.size()+1
	page=clampi(page,0,int((count-1)/5.))
	g.panel(80,234,520,355,g.PANEL)
	g.panel(80,234,4,355,g.accent)
	g.label("BỘ PHÁT     /     "+("LOA TRONG SÂN" if speaker_on else "STEREO"),103,249,14,g.accent)
	title=g.label(track_name(index).left(29),101,281,21,g.INK)
	title.clip_text=true
	title.size=Vector2(342,34)
	for i in 20:meters.append(g.panel(462+5.3*i,300,3,10,g.accent))
	slider=HSlider.new()
	slider.step=.1
	slider.position=Vector2(101,333)
	slider.size=Vector2(360,22)
	slider.drag_started.connect(func(): drag=true)
	slider.drag_ended.connect(func(changed):
		drag=false
		if changed:seek(slider.value))
	slider.value_changed.connect(func(v):
		if not drag:seek(v))
	g.ui.add_child(slider)
	counter=g.label("",473,330,14,g.DIM)
	g.btn("‹",102,372,51,skip.bind(-1))
	play_btn=g.btn("Phát",162,372,136,toggle,true)
	g.btn("›",307,372,51,skip)
	g.btn("Lặp 1" if repeat else "Lặp danh sách",371,372,205,toggle_loop)
	volume("Hiệu ứng",440,false)
	volume("Nhạc",480,true)
	g.tip(g.btn("Loa 3D" if speaker_on else "Stereo",102,527,126,toggle_speaker,speaker_on,41),"Trong sân, âm nhạc có hướng và thay đổi theo khoảng cách tới loa. Ở menu, nhạc phát stereo.")
	g.label("F7   Phát / Dừng     •     F8   Bài sau",244,538,15,g.DIM)
	g.panel(623,234,576,355,Color("111c28"))
	g.label("KHO NHẠC    /    %02d"%count,644,249,14,g.accent)
	g.btn("+ Tệp trên máy",1023,242,154,pick,false,35)
	for j in 5:
		var i=page*5+j
		if i>=count:break
		var y=285+j*42
		var b=g.btn("   %02d    %s"%[i+1,track_name(i)],644,y,450,play_index.bind(i),i==index,37)
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text=true
		if i>0:g.tip(g.btn("Gỡ",1103,y,73,remove.bind(i),false,37),"Gỡ khỏi danh sách, giữ tệp âm thanh.")
		else:g.label("Có sẵn",1115,y+9,13,g.DIM)
	url=LineEdit.new()
	url.position=Vector2(644,507)
	url.size=Vector2(405,37)
	url.placeholder_text="https://…  •  Tệp MP3, WAV hoặc OGG"
	url.text_submitted.connect(func(_v):fetch())
	g.ui.add_child(url)
	g.btn("Thêm URL" if pending.is_empty() else "Hủy tải",1058,507,118,fetch,false,37)
	g.label("Tối đa 32 MB / bài    •    Chỉ dùng liên kết tệp trực tiếp",645,555,13,g.DIM)
	if page>0:g.btn("‹",1029,549,36,turn.bind(page-1),false,30)
	g.label("%d / %d"%[page+1,ceili(count/5.)],1081,555,13,g.INK)
	if (page+1)*5<count:g.btn("›",1138,549,36,turn.bind(page+1),false,30)
	message=g.label(status,81,624,16,g.DIM)
	g.btn("Xong   →",1000,610,198,g.home,true)
	g.hint_line.text="Nhạc nhỏ lại khi có tiếng súng. F7 và F8 hoạt động trong sân nếu chưa gán cho thao tác khác."

