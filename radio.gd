extends Node
const Recorder=preload("res://frame_recorder.gd")
# Two independent mixes. The music deck survives page changes and slot changes.
const MAX_BYTES=268435456
const YouTube=preload("res://youtube.gd")
var noise_label
var noise_level=0
var noise_left=0.
var link_id=""
var yt=preload("res://yt_download.gd").new()
var yt_file=""
const LOUD=preload("res://tactics.gd").LOUD

func noise_hud():
	noise_level=0
	noise_left=0.
	noise_label=null

func note_noise(kind):
	var value=LOUD.get(kind,0)
	if value==0 or value<noise_level:return
	noise_left=.48 if value==2 else .32
	set_noise(value)

func set_noise(value):
	if noise_level==value:return
	noise_level=value
	if is_instance_valid(noise_label):
		noise_label.text=["ÂM   ▫ ▫   Im","ÂM   ▪ ▫   Khẽ","ÂM   ▪ ▪   Ồn"][value]
		noise_label.modulate=[Color("5ce5c6"),Color("ffd17a"),Color("ff8067")][value]

func hearing_scale(listener):
	if not speaker_on or paused or not speaker.playing or speaker.stream_paused or music_level<=0. or fade<=.01:return 1.
	return .6 if speaker.global_position.distance_squared_to(listener)<=144. else 1.

var cache=""
var worker=Thread.new()
var work_name=""
var work_choice=-1
var work_remove=false
var work_id=0
var revision=0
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
var room_speaker=AudioStreamPlayer3D.new()
var room_stereo=AudioStreamPlayer.new()
var room_live=false
var room_music_paused=false
var laser=AudioStreamPlayer.new()
var request=HTTPRequest.new()
var pending=""
var pool=[]
var spatial=[]
var effects={}
const Murmur=preload("res://bot_murmur.gd")
var taunt_voice: AudioStreamPlayer3D
var speech_tasks=[]
var speech_version=0

# Only the worker owns the new clip until wait_for_task_completion returns.
static func synthesize_line(out:Array,text:String,voice:int,mood:String):
	out.append(Murmur.make(text,voice,mood))

func finish_lines(enabled:bool,drain=false):
	if not enabled:speech_version+=1
	for i in range(speech_tasks.size()-1,-1,-1):
		var job=speech_tasks[i]
		if not drain and not WorkerThreadPool.is_task_completed(job.id):continue
		WorkerThreadPool.wait_for_task_completion(job.id)
		speech_tasks.remove_at(i)
		if not enabled or job.version!=speech_version or job.clip.is_empty():continue
		taunt_voice.stream=job.clip[0]
		taunt_voice.play()

func play_taunt(origin: Vector3,kind: String,voice: int,text: String,quiet: bool=false) -> float:
	var sample_started=Recorder.clock()
	var result=recorded_play_taunt(origin, kind, voice, text, quiet)
	Recorder.finish_part(6,sample_started)
	return result

func recorded_play_taunt(origin: Vector3,kind: String,voice: int,text: String,quiet: bool=false) -> float:
	if g.opt("Volume")<=0.:return 0.
	if not is_instance_valid(taunt_voice):
		taunt_voice=AudioStreamPlayer3D.new()
		taunt_voice.unit_size=6.
		taunt_voice.bus=combat_audio.bus
		add_child(taunt_voice)
	taunt_voice.global_position=origin
	var blocked=g.course and g.course.blocked(g.cam.global_position,origin)
	taunt_voice.max_distance=(4.5 if blocked else 9.) if quiet else (16. if blocked else 30.)
	var gain=.48 if quiet else .80
	taunt_voice.volume_db=linear_to_db(float(g.opt("Volume"))*gain*(.65 if blocked else 1.))
	var clip=[]
	speech_version+=1
	var task=WorkerThreadPool.add_task(synthesize_line.bind(clip,text,voice,"pleading" if kind=="plead" else kind))
	speech_tasks.append({"id":task,"version":speech_version,"clip":clip})
	# At most 12 syllables of 126 ms + gaps, below the caption floor of 2.6 s.
	return 1.9

var combat_audio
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
	for obj in [stereo,speaker,room_speaker,room_stereo,laser,request]:add_child(obj)
	stereo.finished.connect(ended)
	speaker.unit_size=14.
	room_speaker.unit_size=14.
	room_speaker.max_db=0.
	room_speaker.volume_db=-80.
	room_stereo.volume_db=-80.
	stereo.volume_db=-80.
	speaker.volume_db=-80.
	speaker.max_db=0.
	speaker.attenuation_model=AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	speaker.panning_strength=.69
	speaker.attenuation_filter_cutoff_hz=12500.
	request.body_size_limit=MAX_BYTES
	request.timeout=600.
	request.download_chunk_size=262144
	request.use_threads=true
	cache="user://af_"+str(OS.get_process_id())+".part"
	request.download_file=cache
	request.max_redirects=3
	request.request_completed.connect(downloaded)
	for i in 15:
		var snd=AudioStreamPlayer.new()
		add_child(snd)
		pool.append(snd)
	for i in 32:
		var snd=AudioStreamPlayer3D.new()
		add_child(snd)
		snd.unit_size=9.
		snd.max_db=0.
		snd.panning_strength=.93
		spatial.append(snd)
	for n in ["shot0","shot1","shot2","shot3","shot4","hit","head","drop","seat","rack","plate","switch","sprint","step","hurt","lock","out","wrap","confirm","heal","laser","stone","grass","swing","slash","land","skid"]:
		var sample=AudioStreamWAV.load_from_file(PATH+n+".wav")
		effects[n]=sample
	effects.casing=effects.drop

	effects.shot5=effects.shot4
	laser.stream=effects.laser
	laser.stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
	laser.stream.loop_end=laser.stream.mix_rate/2
	combat_audio=preload("res://combat_audio.gd").new()
	combat_audio.setup(self)
func save():
	g.cfg.set_value("music","tracks",tracks)
	g.cfg.set_value("music","current",index)
	g.cfg.set_value("music","repeat",repeat)
	g.cfg.set_value("music","speaker",speaker_on)
	g.cfg.set_value("music","level",music_level)
	g.save()
func play(n,gain=.78,location=null):
	var sample_started=Recorder.clock()
	var result=recorded_play(n, gain, location)
	Recorder.finish_part(6,sample_started)
	return result

func recorded_play(n,gain=.78,location=null):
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
		snd.max_distance=0.
		if g.fair() and g.course and n.begins_with("shot"):
			snd.max_distance=52.*(.55 if g.course.blocked(location,g.cam.position) else 1.)
	snd.stream=effects[n]
	snd.volume_db=linear_to_db(v*gain*.75)
	snd.pitch_scale=rng.randf_range(.958,1.043)*(.78 if n=="shot5" else 1.)
	snd.play()
# Short cues travel with their source, with separate channels for overlapping stages.
func foley(owner,n,gain):
	var sample_started=Recorder.clock()
	recorded_foley(owner, n, gain)
	Recorder.finish_part(6,sample_started)

func recorded_foley(owner,n,gain):
	if not g.online() and g.combat() and g.squad:
		if owner==g.cam:g.squad.noise(n,g.cam.position)
		elif n=="casing":g.squad.noise(n,owner.global_position,owner)
	if owner==g.cam:note_noise(n)
	var volume=g.opt("Volume")
	if volume<=0. or not is_instance_valid(owner):return
	var step=n in ["step","sprint","sneak"]
	if step:gain={"sneak":.07,"step":.24,"sprint":.92}[n]
	elif not effects.has(n):return
	var key="Footfall" if step else "Magazine_"+n
	var snd=owner.get_node_or_null(key)
	if not snd:
		snd=AudioStreamPlayer3D.new()
		snd.name=key
		owner.add_child(snd)
		snd.position=Vector3(0,-1.22 if step else -.26,-.28 if owner==g.cam else .21)
		snd.unit_size=1.6 if owner==g.cam else 8.
		snd.max_db=0.
		snd.bus=combat_audio.bus
		snd.panning_strength=1.12 if owner!=g.cam else .3
		snd.attenuation_filter_cutoff_hz=10500.
	if owner!=g.cam:
		snd.max_distance=preload("res://tactics.gd").audible(g,n,owner.global_position)
		if g.course and g.course.blocked(owner.position,g.cam.position):snd.max_distance*=.55
	else:snd.max_distance=0.
	if not step:duck=.17
	var point=g.base_pos if owner==g.cam else owner.global_position
	var clip=preload("res://stealth.gd").ground(g,point) if step else n
	snd.stream=effects[clip]
	if clip=="grass":gain*=.72
	snd.volume_db=linear_to_db(volume*gain*.75)
	snd.pitch_scale=rng.randf_range(.925,1.062)*(1.12 if n=="sprint" else 1.)

	if n in ["out","seat","rack"] and owner.get_meta("gun_id",-1)==5:snd.pitch_scale=.73
	snd.play()

func shot(id,pos=null):
	var sample_started=Recorder.clock()
	recorded_shot(id, pos)
	Recorder.finish_part(6,sample_started)

func recorded_shot(id,pos=null):
	if pos!=null:g.shake_nearby_shot(pos)
	play("shot"+str(id),.92 if pos==null else 1.,pos)
func fixture():
	# Fixed, visible sound source above the boundary, outside playable lanes.
	last_walk=g.base_pos
	distance=0.
	speaker.position=Vector3(-20.4,4.45,-12.1) if g.free_zone() else Vector3(-12.,4.7,-4.2)
	if g.custom:
		var pos=g.custom.doc.speaker
		speaker.position=Vector3(pos[0],pos[1],pos[2])
	room_speaker.position=speaker.position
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
func release_voices(root):
	for voice in root.find_children("*","AudioStreamPlayer3D",true,false):
		voice.stop()
		voice.stream=null

func shutdown():
	finish_lines(false,true)
	set_process(false)
	yt.cancel()
	if is_instance_valid(taunt_voice):taunt_voice.stop()
	combat_audio.clear()
	request.cancel_request()
	revision+=1
	for voice in pool+spatial+[laser,stereo,speaker]:
		voice.stop()
		voice.stream=null
	release_voices(g)
	effects.clear()

func _exit_tree():
	finish_lines(false,true)
	yt.cancel()
	request.cancel_request()
	if worker.is_started():worker.wait_to_finish()
	clear_cache()

func clear_cache():
	if cache!="" and FileAccess.file_exists(cache):DirAccess.remove_absolute(ProjectSettings.globalize_path(cache))

func _process(dt):
	var sample_started=Recorder.clock()
	recorded__process(dt)
	Recorder.finish_part(6,sample_started)

func recorded__process(dt):
	noise_left=maxf(0.,noise_left-dt)
	if noise_left<=0:set_noise(0)
	if worker.is_started() and not worker.is_alive():complete_work()
	step_youtube()
	if not pending.is_empty():
		var mb=request.get_downloaded_bytes()/1048576.
		status="Đang tải   •   %.1f MB / 256 MB"%mb if mb>0. else "Đang kết nối máy chủ âm thanh…"
	elapsed+=dt
	last_lock=maxf(0.,last_lock-dt)
	step_cd=maxf(0.,step_cd-dt)
	var active=g.playing and g.elapsed>=0.
	if not speech_tasks.is_empty():finish_lines(active and not g.opt("Polite") and g.opt("Volume")>0.)
	if is_instance_valid(taunt_voice) and (not active or g.opt("Polite") or g.opt("Volume")<=0.):taunt_voice.stop()
	combat_audio.step(dt,active)
	var firing=active and (g.mode==1 or (g.mode==3 and g.lab.is_tracking())) and g.held(9)
	var power=(.27 if g.gear.lock else .145)*g.opt("Volume") if firing else 0.
	laser_gain=move_toward(laser_gain,power,dt*1.8)
	if laser_gain>.001:
		laser.volume_db=linear_to_db(laser_gain)
		laser.pitch_scale=1.39 if g.gear.lock else 1.
		if not laser.playing:laser.play()
	elif laser.playing:laser.stop()
	if active and g.mode!=3 and not g.entrance and (not g.online() or not g.room.game.watching):
		var d=g.base_pos.distance_to(last_walk)
		var walking=d>.00001 and d<1. and g.jump_y<=0 and g.travel.remaining<=0
		if walking:
			distance+=d
		else:distance=0.
		var fast=g.sprinting if g.online() else g.held(14) and not g.held(5)
		if walking:note_noise("sprint" if fast else "step")
		var spacing=1.27 if fast else .92
		if walking and distance>=spacing and step_cd<=0.:
			distance-=spacing
			step_cd=.16
			foley(g.cam,"sprint" if fast else ("sneak" if g.held(5) or g.crouch>.25 else "step"),1.)
		last_walk=g.base_pos
	var spatial_mode=g.playing and speaker_on
	fade=move_toward(fade,1. if spatial_mode else 0.,dt*3.7)
	duck=maxf(0.,duck-dt)
	level=move_toward(level,.60 if duck>0 else 0.,dt*(24. if duck>0 else 1.78))
	var loud=music_level*.57*(1.-level)
	var room_music=g.room and g.room.active() and room_stereo.stream!=null
	stereo.volume_db=linear_to_db(maxf(.00001,0. if room_music else loud*(1.-fade)))
	speaker.volume_db=linear_to_db(maxf(.00001,0. if room_music else loud*fade))
	var shared=loud if room_music and not room_music_paused else 0.
	# Even far from the map speaker, a subscribed guest can hear a quiet direct mix.
	var room_fade=fade*.68
	room_stereo.volume_db=linear_to_db(maxf(.00001,shared*(1.-room_fade)))
	room_speaker.volume_db=linear_to_db(maxf(.00001,shared*room_fade))
	if is_instance_valid(led):led.visible=stereo.playing and not paused and (sin(elapsed*11.72)>.0)
	if is_instance_valid(slider) and slider.is_inside_tree():
		var now=stereo.get_playback_position() if stereo.stream else 0.
		var length=stereo.stream.get_length() if stereo.stream else 0.
		slider.max_value=maxf(.1,length)
		if not drag:slider.set_value_no_signal(now)
		counter.text=stamp(now)+"   /   "+stamp(length)
		play_btn.text="Tạm dừng" if (stereo.playing and not paused) else "Phát"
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

func sync_room_music(stream: AudioStream,position: float,hold: bool):
	var time=clampf(position,0.,maxf(0.,stream.get_length()-.02))
	room_music_paused=hold
	for player in [room_stereo,room_speaker]:
		if player.stream!=stream:
			player.stop()
			player.stream=stream
		player.stream_paused=hold
		if hold:
			player.volume_db=-100.
		elif not player.playing:
			player.play(time)
		elif absf(player.get_playback_position()-time)>1.1:
			player.seek(time)

func start_live_room_music(rate:int,hold:bool):
	room_live=true
	room_music_paused=hold
	for player in [room_stereo,room_speaker]:
		var generator=AudioStreamGenerator.new()
		generator.mix_rate=rate
		generator.buffer_length=.24
		player.stream=generator

func pause_live_room_music(hold:bool):
	if not room_live:return
	room_music_paused=hold
	if hold:
		room_stereo.stop()
		room_speaker.stop()

func feed_live_room_music(bytes:PackedByteArray):
	if not room_live or room_music_paused:return
	var frames=PackedVector2Array()
	frames.resize(bytes.size()>>1)
	for i in frames.size():
		var value=bytes.decode_s16(i*2)/32768.
		frames[i]=Vector2(value,value)
	for player in [room_stereo,room_speaker]:
		if not player.playing:
			player.play()
			var initial=PackedVector2Array()
			initial.resize(frames.size()*5)
			var started=player.get_stream_playback()
			if started:started.push_buffer(initial)
		var playback=player.get_stream_playback()
		if playback and playback.can_push_buffer(frames.size()):playback.push_buffer(frames)

func stop_room_music():
	room_live=false
	room_music_paused=false
	for player in [room_stereo,room_speaker]:
		player.stop()
		player.stream=null
func track_name(i):
	return DEMO if i==0 else tracks[i-1].title
func source(i):
	if i==0:return PATH+"afterlight.ogg"
	var file=str(tracks[i-1].file)
	if file.get_file()!=file or not file.begins_with("af_"):return ""
	return "res://music/"+file
func play_index(i,prepared=null):
	var choice=posmod(i,tracks.size()+1)
	revision+=1
	if choice>0 and tracks[choice-1].has("youtube"):
		choice=YouTube.lookup(tracks[choice-1].youtube,tracks)
		if choice<0:
			status="Hãy nhập tệp có tên ID video trước."
			return
	var sample=prepared
	if sample==null:
		var file=source(choice)
		if FileAccess.file_exists(file):
			var f=FileAccess.open(file,FileAccess.READ)
			if f and f.get_length()>MAX_BYTES:
				status="Tệp lớn hơn 256 MB."
				return
			if f and f.get_length()>8388608:
				load_async(file,"",choice,false)
				return
			sample=decode(FileAccess.get_file_as_bytes(file))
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
func shortcut(event):
	for i in g.KEYS.size():
		if g.key(i)==event.keycode:return false
	if event.shift_pressed:
		music_level=clampf(music_level+(-.05 if event.keycode==KEY_F7 else .05),0.,1.)
		save()
	elif event.keycode==KEY_F7:toggle()
	else:skip()
	return true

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
	else:skip()
func skip(amount=1):
	var next=posmod(index+amount,tracks.size()+1)
	for i in tracks.size()+1:
		if next==0 or not tracks[next-1].has("youtube"):
			play_index(next)
			return
		next=posmod(next+signi(amount),tracks.size()+1)
func remove(i):
	if i<=0 or i>tracks.size():return
	revision+=1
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
func add_data(data,name,prepared=null):
	var stream=prepared if prepared!=null else decode(data)
	if not stream or stream.get_length()<=0:
		status="Cần MP3, Ogg Vorbis hoặc WAV hợp lệ, tối đa 256 MB."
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
	var track={"title":clean,"file":fname}
	if YouTube.valid(link_id):track["video_id"]=link_id
	tracks.append(track)
	play_index(tracks.size(),stream)
	return true
func local_file(path,video=""):
	if worker.is_started() or not pending.is_empty() or yt.busy():return
	var f=FileAccess.open(path,FileAccess.READ)
	if not f or f.get_length()>MAX_BYTES:
		status="Không đọc được tệp hoặc tệp vượt 256 MB."
		return
	link_id=video
	load_async(path,path,-1,false)

func load_async(path,name,choice,remove_cache):
	if worker.is_started() or not pending.is_empty():
		status="Vui lòng đợi tệp hiện tại."
		return
	if choice>=0 or remove_cache:link_id=""
	work_name=name
	work_choice=choice
	work_remove=remove_cache
	work_id=revision
	status="Đang kiểm tra và giải mã tệp…"
	if worker.start(read_track.bind(path))!=OK:
		status="Không mở được bộ giải mã."
		if remove_cache:clear_cache()

func read_track(path):
	var f=FileAccess.open(path,FileAccess.READ)
	if not f or f.get_length()>MAX_BYTES:return []
	var data=f.get_buffer(f.get_length())
	var sample=decode(data)
	return [sample,data] if sample else []

func complete_work():
	var result=worker.wait_to_finish()
	if work_remove:clear_cache()
	if yt_file!="" and work_name==yt_file:
		yt_file=""
		yt.clean()
	if work_id!=revision:return
	if result.is_empty():
		status="Không đọc được âm thanh. Cần MP3, WAV hoặc Ogg Vorbis."
	elif work_choice>=0:play_index(work_choice,result[0])
	else:add_data(result[1],work_name,result[0])
	link_id=""
func pick(video=""):
	var dialog=FileDialog.new()
	g.ui.add_child(dialog)
	dialog.access=FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode=FileDialog.FILE_MODE_OPEN_FILE
	dialog.add_filter("*.mp3, *.ogg, *.wav","Âm thanh")
	dialog.file_selected.connect(local_file.bind(video))
	dialog.file_selected.connect(func(_path):dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(850,520))
func step_youtube():
	if not yt.busy():return
	status="Đang tải từ YouTube…   %d giây"%yt.seconds()
	# Chờ bộ giải mã rảnh rồi mới nhận tệp.
	if worker.is_started():return
	var id=yt.video
	var path=yt.poll()
	if yt.busy():return
	if path!="":
		yt_file=path
		link_id=id
		load_async(path,path,-1,false)
	else:status=yt.error
	redraw()
func fetch():
	if yt.busy():
		yt.cancel()
		status="Đã hủy tải."
		redraw()
		return
	var link=url.text.strip_edges()
	if not pending.is_empty():
		request.cancel_request()
		clear_cache()
		pending=""
		status="Đã hủy tải."
		redraw()
		return
	if worker.is_started():
		status="Đang giải mã tệp trước…"
		return
	if not link.begins_with("https://") or link.length()>3072 or link.contains("\n") or link.contains("\r") or link.split("/")[2].contains("@") or link.split("/")[2].is_empty():
		status="Dán URL HTTPS trực tiếp tới tệp âm thanh."
		return
	var video=YouTube.parse(link)
	if video=="invalid":
		status="URL YouTube không hợp lệ. Cần liên kết đến một video."
		return
	if video!="":
		var match_index=YouTube.lookup(video,tracks)
		if match_index>0:play_index(match_index)
		else:
			status="Đang tải từ YouTube…" if yt.start(video) else yt.error
			redraw()
		return
	pending=link.split("?")[0].split("#")[0].get_file().uri_decode()
	if pending.is_empty():pending="Bản nhạc trực tuyến"
	var err=request.request(link)
	if err!=OK:
		pending=""
		status="Không gửi được yêu cầu tải."
	else:status="Đang tải tệp âm thanh…"
	redraw()
func downloaded(result,code,_headers,_data):
	if pending.is_empty():return
	var filename=pending
	pending=""
	if result==HTTPRequest.RESULT_SUCCESS and code==200:
		load_async(cache,filename,-1,true)
	elif result==HTTPRequest.RESULT_BODY_SIZE_LIMIT_EXCEEDED:status="Tệp lớn hơn 256 MB."
	else:status="Không tải được tệp (HTTP %d, lỗi %d). Kiểm tra URL và mạng."%[code,result]
	if not worker.is_started():clear_cache()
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
	url.placeholder_text="https://…  •  YouTube, MP3, WAV, OGG"
	url.text_changed.connect(func(value):
		if pending.is_empty() and value.begins_with("https://") and YouTube.valid(YouTube.parse(value.strip_edges())):
			fetch())
	url.text_submitted.connect(func(_v):fetch())
	g.ui.add_child(url)
	g.btn("Thêm URL" if pending.is_empty() and not yt.busy() else "Hủy tải",1058,507,118,fetch,false,37)
	g.label("Tệp ≤ 256 MB   •   YouTube cần yt-dlp, ffmpeg, Deno",645,555,13,g.DIM)
	if page>0:g.btn("‹",1029,549,36,turn.bind(page-1),false,30)
	g.label("%d / %d"%[page+1,ceili(count/5.)],1081,555,13,g.INK)
	if (page+1)*5<count:g.btn("›",1138,549,36,turn.bind(page+1),false,30)
	message=g.label(status,81,624,16,g.DIM)
	g.hint_line.text="Nhạc nhỏ lại khi có tiếng súng. Shift + F7 / F8 giảm hoặc tăng nhạc trong sân."
