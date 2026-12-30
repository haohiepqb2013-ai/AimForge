extends Node3D
const Recorder=preload("res://frame_recorder.gd")
const BG=Color("0b1017")
const PANEL=Color("172331")
const INK=Color("eaf3fb")
const DIM=Color("98afc3")
const InterfaceStyle=preload("res://interface_style.gd")
const MODES=["Flick","Tracking","Peek","Sensitivity","Duel"]
const Profiles=preload("res://calibration_profiles.gd")
const GAMES=Profiles.NAMES
const MAPS=["Băng nguyên","Hẻm đá đỏ","Bến cảng","Phố đêm","Nhà kính"]
const GUNS=["Pistol • P9","SMG • V12","Carbine • ARC","DMR • L40","Sniper • S7","Shotgun • SG8"]
const TABS=["Chuột và ngắm","Trận và bot","Hình ảnh","Phím và tư thế","Vũ khí","Âm thanh và liên lạc","Trận và bot","Giao diện và HUD"]
const SETTINGS_ORDER=[0,3,4,1,2,7,5]
const BINDS=["Tiến","Lùi","Trái","Phải","Nhảy","Ngồi","Nghiêng trái","Nghiêng phải","Nghiêng tự do","Bắn","Ngắm","Chọn súng","Nạp đạn","Chữa trị","Chạy nhanh","Rút / cất dao","Chém nhanh","Cam đồng đội","Soi súng","Đèn gắn súng","Nhặt súng","Kênh đội","Lắp phụ kiện","Nằm / bò","Nhô đầu khi ngồi"]
const KEYS=[KEY_W,KEY_S,KEY_A,KEY_D,KEY_SPACE,KEY_C,-MOUSE_BUTTON_XBUTTON2,-MOUSE_BUTTON_XBUTTON1,KEY_CTRL,-1,-2,KEY_QUOTELEFT,KEY_R,KEY_H,KEY_SHIFT,KEY_3,KEY_F,KEY_T,KEY_I,KEY_L,KEY_E,KEY_F9,KEY_Z,KEY_X,0]
const MOD_KEY=22
var bullets=preload("res://projectiles.gd").new()
const Flight=preload("res://flight.gd")
const HELMET_KEY=17
const INSPECT_KEY=18
const LAMP_KEY=19
const PICKUP_KEY=20
const PRONE_KEY=23
const PEEK_KEY=24
const TEAM_RADIO_KEY=21

const INTERVAL=[.23,.075,.105,.35,.82,.86]
var radio
var room
func online():
	return room!=null and room.game!=null

var maps
var custom
var terrain
const Travel=preload("res://stealth.gd")
const Blade=preload("res://blade.gd")
var blade=Blade.new()
var travel=Travel.new()
var velocity=Vector3.ZERO
const Vault=preload("res://vault.gd")
const Prone=preload("res://prone.gd")
var prone=Prone.new()
var climb
var climb_weight=0.
var climb_arms
var climb_run_up=Vault.RunUp.new()
var pending_climb_jump=0.
var climb_pitch=0.

func stop_climb():
	if is_instance_valid(cam) and climb:
		cam.rotation.x-=climb_pitch
		cam.rotation.z=0.
	climb_pitch=0.
	climb_weight=0.
	climb=null

var fall=preload("res://fall.gd").new()


func reset_motion():
	move_speed=0.
	climb_run_up.remaining=0.
	pending_climb_jump=0.
	if is_instance_valid(climb_arms):climb_arms.hide()
	prone.reset()
	nearby_shot=0.
	fall=preload("res://fall.gd").new()
	stop_climb()
	travel=Travel.new()
	velocity=Vector3.ZERO
	blade.time=0.
	blade.drawn=false
	if is_instance_valid(blade.model):blade.model.visible=false

var sprinting=false
var run_phase=0.
var reticle_offset=Vector2.ZERO
var fire_dir=Vector3.FORWARD
func fair():
	return mode==4 and (online() or opt("Damage"))

func enemy_tier():
	var v=int(opt("Enemy quality"))
	return int(opt("Quality")) if v==4 else clampi(v,0,3)

func effective_ms():
	return DuelCourse.adjusted_ms(opt("Bot ms"),opt("Bot level"))

func spawn_player():
	reset_motion()
	base_pos=custom.spawn if custom else Vector3(0,0,2)
	cam.position=base_pos+Vector3.UP*1.65
	cam.rotation=Vector3(0,custom.heading if custom else 0.,0)
	sprinting=false
	run_phase=0.
	reticle_offset=Vector2.ZERO

func lower_scope():
	locked[10]=false
	zoomed=false
	ads=0.
	cam.fov=hip_fov()
	if is_instance_valid(reticle):reticle.queue_redraw()

func aim_motion(moved):
	sprinting=fair() and held(14) and crouch<.20 and prone.weight<=.02 and moved>.00001 and not held(5) and not held(8) and travel.remaining<=0
	if fair() and held(14) and (zoomed or ads>0 or held(10)):lower_scope()
	run_phase=fmod(run_phase+moved*2.48,TAU)
	var offset=Vector2.ZERO
	if sprinting:
		offset=preload("res://combat.gd").run_sway(run_phase)
	reticle_offset=offset*(640./tan(deg_to_rad(cam.fov)*.5))
	if is_instance_valid(reticle):reticle.position=Vector2(640,360)+reticle_offset

func shot_direction():
	if not fair() or not sprinting:return -cam.global_basis.z
	var spread=preload("res://combat.gd").run_error(run_phase)
	return (cam.global_basis*Vector3(spread.x,-spread.y,-1)).normalized()

var afm_physics
var death_view=preload("res://death_view.gd").new()
var casings
var entrance
var respawn_time=0.

func enter_round(revive=false):
	if revive and review and review.active:review.reset_life()
	if casings:casings.clear()
	radio.noise_left=0.
	radio.set_noise(0)
	entrance=Travel.Entry.new(self,base_pos,cam.rotation.y)
	respawn_time=1.35 if revive else 0.

func entry_pose(t):
	cam.position=entrance.sample(t)+Vector3.UP*1.65
	weapon.visible=false
	reticle.visible=false
	if t>=1.:
		entrance=null
		weapon.visible=opt("Gun")
		reticle.visible=true
		radio.last_walk=base_pos

var motion
var prepared_lab=[]
var move_speed=0.
func combat():
	return mode==4 and course!=null and course.fight!=null
func unavailable():
	if climb:return true
	return combat() and (course.fight.player.busy() or (squad and squad.single() and course.phase==DuelCourse.Phase.DOWN))
var ultra
var gear
var lab
var review
var training
var mission
var locked={}
var capture=-1
var active_tab=0
var actions={}
var hint_line
var art_cache={}
var sentinel_mat
var bot_uniform_cache={}
var floor_mat
var moving_part
var burst
var hands
var ads=0.0
var fx_age=1.0
var pace=0.0
var sway=0.0
var actor_joints=[]
var stride=0.0
var run_blend=0.
var run_axis=0.
var previous_bot=Vector3.ZERO
var fire_light=0.0
var fx_seed=0
var hit_mark=0.0
var active_weapon=2
var last_scope=0
var weapon_mat
var last_quality=-1
var rig
var previous_position=Vector3.ZERO
var art_shader
var level_shader
var floor_shader
var view_shader
const MUZZLES=[0.295,0.53,0.76,0.86,1.06,.84]
const AIM_HEIGHT=[.1,.134,.147,.15,.157,.161]
const WEAPON_VIEW_SCALE=.175
const ZOOMS=[1.,1.25,2.,4.,1.45,6.]
const STOCK=[0,4,1,3,5,0]
const LENSES=["Thước ngắm 1×","Chấm đỏ 1.25×","Ống gọn 2×","Ống tầm xa 4×","Holo 1.45×","Ống chính xác 6×"]
func optic(id):
	return int(cfg.get_value("optics",str(id),STOCK[id]))
const SKY_TOP=["367ba6","458aa2","397b9e","13112d","3d9196"]
const HORIZON=["e1f5ff","ffcf94","e3d8bc","6c508b","daeed4"]
const CONCRETE=["6b8395","b47a54","555f6a","272541","597567"]

var focus_hint=""
var hint_default=""
var zoomed=false
var bearing
var world_center=Vector3(0,0,-5)
var ring_phase=0.0
var time_live=0.0
var current_map=0
var range_wall=AABB(Vector3(-21.75,0,-0.5),Vector3(43.5,0.77,0.32))
var last_help=""

const SAVE="res://profile.cfg"
const DuelCourse=preload("res://duel.gd")
const CombatGeometry=preload("res://combat.gd")
var course
var squad
var save_ok=true
var settings_editing=false
var settings_baseline=""
var save_note
var shade_cache={}
var grain_map
var depot_floor_program
var previous_depot_sky_fog=null
var sky_program
var motes_program
var cfg=ConfigFile.new()
const VisualOptions=preload("res://visual_options.gd")
const VisualAssets=preload("res://visual_assets.gd")
var target_visual
var view_warm_keys={}
var effects_pool
var classic_head_cache={}
var impact_view
var nearby_shot=0.
var loose_weapons={}

func add_loose_weapon(owner: int,id: int,origin: Vector3,direction: Vector3,rounds: int):
	var safe=origin+direction*.32
	if course and course.blocked(origin,safe):safe=origin
	safe.y=ground_y(safe)+.07 if terrain else .07
	return show_loose_weapon(owner,id,safe,direction,rounds,origin)

func show_loose_weapon(owner: int,id: int,point: Vector3,direction: Vector3,rounds: int,origin: Vector3):
	if id<0 or id>=GUNS.size():return {}
	var key=Vector2i(owner,id)
	if loose_weapons.has(key):return loose_weapons[key]
	var model=Node3D.new()
	model.name="DroppedWeapon"
	arena.add_child(model)
	model.position=origin
	model.rotation.y=atan2(-direction.x,-direction.z)
	for part in ["body","cycle","mag"]:gear.weapon_piece(model,id,part,false)
	var motion=model.create_tween().set_parallel()
	motion.tween_property(model,"position",point,.39).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	motion.tween_property(model,"rotation:z",PI*.5,.39)
	var row={"point":point,"model":model,"rounds":rounds,"direction":direction}
	loose_weapons[key]=row
	return row

func remove_loose_weapon(owner: int,id: int):
	var key=Vector2i(owner,id)
	if not loose_weapons.has(key):return
	loose_weapons[key].model.queue_free()
	loose_weapons.erase(key)

func pickup_slot(owner: int,feet: Vector3,eye: Vector3,body,checker):
	if not body.can_attack() or body.arm_disabled(2) or (body.severed&12):return -1
	var chosen=-1
	var distance=1.55
	for key: Vector2i in loose_weapons:
		if key.x!=owner:continue
		var point=loose_weapons[key].point
		var gap=feet.distance_to(point)
		if gap>=distance or checker.blocked(eye,point+Vector3.UP*.07):continue
		chosen=key.y
		distance=gap
	return chosen

func pick_up_player():
	var body=course.fight.player
	var slot=pickup_slot(0,base_pos,cam.position,body,course)
	if slot<0:return false
	gear.ammo[slot]=loose_weapons[Vector2i(0,slot)].rounds
	remove_loose_weapon(0,slot)
	body.missing&=~(1<<slot)
	if body.saved==slot:body.saved=-1
	gear.equip(slot)
	radio.play("switch")
	return true



func shake_nearby_shot(origin: Vector3):
	if not playing or not opt("Impact effects") or not (online() or combat() and opt("Damage")):return
	var distance=cam.global_position.distance_to(origin)
	if distance<.7 or distance>5.5:return
	var cover=.36 if course and course.blocked(origin,cam.global_position) else 1.
	var strength=(1.-distance/5.5)*cover*.7
	nearby_shot=maxf(nearby_shot,strength)
	radio.combat_audio.near_shot(strength)

func near_bullet(origin: Vector3,axis: Vector3,limit: float):
	if not playing or not opt("Impact effects") or not (online() or combat() and opt("Damage")):return
	var along=(cam.global_position-origin).dot(axis)
	if along<.95 or along>=limit:return
	var point=origin+axis*along
	var gap=cam.global_position.distance_to(point)
	if gap>1.0 or not course or course.blocked(origin,point) or course.blocked(point,cam.global_position):return
	var strength=.54*(1.-gap)
	nearby_shot=maxf(nearby_shot,strength)
	radio.combat_audio.near_shot(strength)

func update_impact_view(dt: float,body):
	nearby_shot=move_toward(nearby_shot,0.,dt*2.9)
	if not opt("Impact effects") or not body or (not online() and not opt("Damage")):
		if is_instance_valid(impact_view):impact_view.visible=false
		return
	var hit=clampf(body.flinch/.31,0.,1.)
	var shot_reaction=nearby_shot*hit
	if not is_instance_valid(impact_view) and hit>.01:
		impact_view=preload("res://impact_view.gd").new()
		impact_view.setup(self)
	if is_instance_valid(impact_view):impact_view.update(hit,shot_reaction)
	var t=Time.get_ticks_msec()*.001
	cam.rotation.z+=(sin(t*53.)*.017+sin(t*37.)*.014)*(hit+shot_reaction)

func ensure_effects():
	if not is_instance_valid(effects_pool):
		var started=Recorder.clock()
		effects_pool=preload("res://gore_fx.gd").new()
		arena.add_child(effects_pool)
		effects_pool.setup(self)
		Recorder.finish_part(5,started)
	return effects_pool
func visual(key):
	return VisualOptions.read(self,key)

func show_visuals():
	VisualOptions.show(self)

func show_contact(c,zone,force,point,axis,normal,flags):
	if is_instance_valid(afm_physics) and not (flags&4) and force>0:
		afm_physics.apply_hit(c,zone,point,axis,clampf(float(force)/90.,.06,1.))
	var contact={}
	if zone==1:
		var pool=ensure_effects()
		var started=Recorder.clock()
		contact=pool.chest_hit(c,point,axis,normal)
		Recorder.finish_part(5,started)
		var body_local=Vector3.INF
		if shared_combat_path() and is_instance_valid(c.classic_body):
			body_local=c.classic_body.to_local(point)
		c.fight.enemy.chest_contact=contact.get("position",body_local)
	if room and room.server_only:return
	if not visual("Blood") and not visual("Decals") and not (flags&1 and visual("Helmets")) and not (flags&2 and visual("Parts")):
		if c.visual_rig:c.visual_rig.react(axis)
		return
	ensure_effects().effect(c,zone,force,point,axis,normal,flags,contact)

var field_hud
var body_status
func update_body_status(body):
	var sample_started=Recorder.clock()
	recorded_update_body_status(body)
	Recorder.finish_part(7,sample_started)

func recorded_update_body_status(body):
	if not is_instance_valid(body_status) or body_status.get_parent()!=ui:
		body_status=preload("res://body_status.gd").new()
		body_status.position=Vector2(1161,534)
		body_status.scale=Vector2(1.4,1.4)
		body_status.size=Vector2(70,120)
		body_status.mouse_filter=Control.MOUSE_FILTER_IGNORE
		ui.add_child(body_status)
	body_status.refresh(body,accent)

var pause_game=preload("res://pause_controller.gd").new()
var ui=CanvasLayer.new()
var cam=Camera3D.new()
var arena=Node3D.new()
var bot
var weapon=Node3D.new()
var dressing_view
var fitted_dressing_view

func shared_combat_path():
	return not online() or room.coop

func prepare_fitted_treatment():
	if not is_instance_valid(fitted_dressing_view):
		fitted_dressing_view=preload("res://dressing_view.gd").new()
		fitted_dressing_view.setup(self)
	fitted_dressing_view.prepare_fitted(int(visual("Skin")))

func warm_treatment(session):
	var presentation=fitted_dressing_view
	if not is_instance_valid(presentation):return
	var was_visible=weapon.visible
	weapon.hide()
	for zone in range(1,6):
		for phase in [.37,.82]:
			presentation.pose(zone,phase,false,int(visual("Skin")))
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			if room.game!=session:
				presentation.finish(0.)
				return
			presentation.finish(0.)
	weapon.visible=was_visible

func stop_dressing_view(dt: float=0.):
	var presentation=fitted_dressing_view if shared_combat_path() else dressing_view
	if is_instance_valid(presentation) and presentation.finish(dt) and is_instance_valid(reticle):
		reticle.modulate.a=1.

func show_dressing_view(who):
	if Recorder.active and not (is_instance_valid(fitted_dressing_view) and fitted_dressing_view.framing):Recorder.event(4)
	var sample_started=Recorder.clock()
	recorded_show_dressing_view(who)
	Recorder.finish_part(13,sample_started)

func recorded_show_dressing_view(who):
	var presentation
	if shared_combat_path():
		if not is_instance_valid(fitted_dressing_view):prepare_fitted_treatment()
		presentation=fitted_dressing_view
	else:
		if not is_instance_valid(dressing_view):
			dressing_view=preload("res://dressing_view.gd").new()
			dressing_view.setup(self)
		presentation=dressing_view
	var phase=who.treatment_progress()
	var stow=smoothstep(0.,.028,phase)
	if stow>=1. or who.unarmed():weapon.hide()
	else:
		weapon.position.y-=.43*stow
		weapon.rotation.x-=.52*stow
	if is_instance_valid(blade.model):blade.model.hide()
	reticle.modulate.a=0.
	presentation.pose(who.treatment_zone,phase,Prone.from_depth(crouch)>.75,who.skin if online() and not room.solo else int(visual("Skin")),who.severed,who.chest_contact)
var hud
var reticle
var cue
var accent=Color("47efd0")
var interface_style
var interface_theme: Theme
var performance_hud=preload("res://performance_hud.gd").new(self)
var interface_sound
var last_menu_page=-1
var last_menu_style=-1

func setup_interface_style():
	var selected=int(opt("Interface style"))
	if interface_style and interface_style.index==selected:return
	if interface_style:interface_style.queue_free()
	interface_style=InterfaceStyle.new()
	add_child(interface_style)
	interface_style.set_process(false)
	interface_style.configure(selected)
	interface_theme=interface_style.create_theme()
	accent=interface_style.accent

func menu_transition(page: int):
	var selected=interface_style.index
	if last_menu_page==page and last_menu_style==selected:return
	var previous_page=last_menu_page
	last_menu_page=page
	last_menu_style=selected
	if previous_page>=0 and not testing:interface_sound.transition()
	if not testing and selected!=0:
		var effect=InterfaceStyle.new()
		effect.configure(selected)
		ui.add_child(effect)
		effect.start_transition()

func hud_card(x: float,y: float,w: float,h: float):
	var card=Panel.new()
	card.position=Vector2(x,y)
	card.size=Vector2(w,h)
	card.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var tint=Color(interface_style.bg,.84)
	var edge=Color(interface_style.detail,.62)
	var style=interface_style.surface(tint,edge,interface_style.radius)
	style.border_width_bottom=2
	card.add_theme_stylebox_override("panel",style)
	card.z_index=2
	ui.add_child(card)
	return card
var history=[]
var blocks=[]
var playing=false
var mode=0
var clock=0.0
var elapsed=0.0
var age=0.0
var visible_age=0.0
var hits=0
var shots=0
var tracked=0.0
var difficulty=1.0
var reaction=0.0
var sens=0.0
var cooldown=0.0
var kick=0.0
var side=1
var delay=0.0
var testing=false
var dialog
var notice
var defaults={"Adaptive":false,"Polite":false,"Bot profanity":false,"Enemy quality":4,"Bots":1,"Waves":false,"Damage":true,"Laser scope":1,"Bot level":1,"Auto reload":true,"Atmosphere":true,"Quality":1,"Motion":true,"Flash":true,"Scene":0,"Zone":0,"Drill":0,"Weapon":2,"Scope":1,"Bot ms":200,"Game":0,"DPI":800,"Sensitivity":0.35,"Custom yaw":0.01,"FOV":103,"Seconds":30,"Speed":1.0,"Size":1.0,"Target":1,"Gun":true,"Recoil":false,"Color":0,"Map":0,"Crosshair":7,"FPS":240,"Test":0,"Fullscreen":false,"Volume":0.3,"Head only":false,"Invert Y":false,"WASD":true}
func opt(k):
	if playing and not settings_editing and round_settings.has(k):return round_settings[k]
	if k=="Interface style":
		var legacy=InterfaceStyle.legacy_color(int(cfg.get_value("options","Color",0)))
		return clampi(int(cfg.get_value("options",k,legacy)),0,InterfaceStyle.NAMES.size()-1)
	if k=="Impact effects":return cfg.get_value("options",k,true)
	if k=="Bot attachments":return clampi(int(cfg.get_value("options",k,0)),0,1)
	if mission and mission.active and mission.options.has(k):return mission.options[k]
	if training and training.over.has(k):return training.over[k]
	if k=="Scope":return optic(int(opt("Weapon")))
	if k=="Adaptive":
		return cfg.get_value("options",k,false)
	return cfg.get_value("options",k,defaults[k])
func save():
	if settings_editing:
		if is_instance_valid(save_note):save_note.text="Chưa lưu thay đổi"
		return
	if not testing:
		save_ok=cfg.save(SAVE)==OK
		if is_instance_valid(save_note):
			save_note.text="Đã lưu   /   Hồ sơ cá nhân" if save_ok else "Không ghi được profile.cfg"
			save_note.modulate=Color.WHITE if save_ok else Color("ff8471")
		if not save_ok:
			push_warning("Cannot save profile.cfg")
func save_settings_and_done():
	commit_numbers()
	if quick_open():
		finish_settings(true)
		return
	settings_editing=false
	save()
	if not save_ok:
		settings_editing=true
		return
	if room.voice.resolved_microphone()!=room.voice.mic_device:room.voice.apply_microphone()
	home()

func put(k,v):
	if k=="Scope":
		cfg.set_value("optics",str(opt("Weapon")),int(v))
		save()
		return
	cfg.set_value("options",k,v)
	save()
var full_active=false
var restore_mode=Window.MODE_MAXIMIZED
var restore_size=Vector2i(1280,720)
func sync_window():
	var win=get_window()
	if full_active==bool(opt("Fullscreen")):
		return
	full_active=bool(opt("Fullscreen"))
	if full_active:
		if win.mode==Window.MODE_WINDOWED or win.mode==Window.MODE_MAXIMIZED:
			restore_mode=win.mode
		if restore_mode==Window.MODE_WINDOWED:
			restore_size=win.size
		win.mode=Window.MODE_FULLSCREEN
	else:
		win.mode=restore_mode
		if restore_mode==Window.MODE_WINDOWED:
			win.size=restore_size
func _ready():
	pause_game.init(self)
	gear=preload("res://gear.gd").new(self)
	lab=preload("res://lab.gd").new(self)
	review=preload("res://review.gd").new(self)
	training=preload("res://training.gd").new(self)
	testing=OS.get_cmdline_user_args().has("--test")
	if not testing:
		get_tree().auto_accept_quit=false
		if cfg.load(SAVE)!=OK:cfg.clear()
		if not cfg.has_section_key("options","AI tiers"):
			if opt("Bot level")==3:cfg.set_value("options","Bot level",4)
			cfg.set_value("options","AI tiers",5)
		if not cfg.has_section("optics") and cfg.has_section_key("options","Scope"):
			cfg.set_value("optics",str(int(opt("Weapon"))),int(cfg.get_value("options","Scope")))
			cfg.erase_section_key("options","Scope")
		# Preserve older custom layouts that already use R or the backtick.
		for i in [11,12,13,14,15,16,HELMET_KEY,INSPECT_KEY,LAMP_KEY,PICKUP_KEY,TEAM_RADIO_KEY,MOD_KEY,PRONE_KEY]:
			if cfg.has_section_key("keys",str(i)):continue
			var occupied=[]
			for j in KEYS.size():
				if j!=i:occupied.append(key(j))
			if KEYS[i] in occupied:
				for spare in [KEY_G,KEY_B,KEY_V,KEY_H,KEY_K,KEY_J,KEY_L,KEY_N,KEY_O,KEY_P,KEY_U,KEY_Y,KEY_I,KEY_M,KEY_X,KEY_Z,KEY_4,KEY_5,KEY_6,KEY_7,KEY_8,KEY_9]:
					if not spare in occupied:
						cfg.set_value("keys",str(i),spare)
						break
		get_window().mode=Window.MODE_MAXIMIZED
	history=cfg.get_value("data","history",[])
	blocks=cfg.get_value("data","blocks",[])
	add_child(arena)
	add_child(cam)
	cam.add_child(weapon)
	add_child(ui)
	interface_sound=preload("res://interface_sound.gd").new()
	interface_sound.setup(self)
	Input.use_accumulated_input=false
	var sun=DirectionalLight3D.new()
	ultra=preload("res://ultra.gd").new(self,sun)
	add_child(sun)
	sun.rotation_degrees=Vector3(-52,-28,0)
	sun.shadow_enabled=false
	sun.light_energy=1.15
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("b8def7")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("ccdff3")
	env.ambient_light_energy=0.65
	cam.environment=env
	motion=preload("res://motion.gd").new(self)
	radio=preload("res://radio.gd").new()
	add_child(radio)
	radio.setup(self)
	maps=preload("res://map_library.gd").new(self)
	mission=preload("res://mission.gd").new(self)
	room=preload("res://room.gd").new(self)
	materials()
	# CPU decode, packing and GPU material warmup before the user can enter a round.
	if visual("Models") or visual("Weapons"):
		var loading=label("Loading models and materials...",40,320,24,INK)
		if not testing and DisplayServer.get_name()!="headless":await get_tree().process_frame
		VisualAssets.prewarm()
		gear.prepare_visuals()
		if not testing:await VisualAssets.warm_render(self)
		if is_instance_valid(loading):loading.queue_free()
	home()
	if testing:
		call_deferred("smoke")
func wipe(n):
	if n==arena:
		effects_pool=null
		loose_weapons.clear()
	if n==arena and radio:
		radio.combat_audio.clear()
		radio.release_voices(n)
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()
func panel(x,y,w,h,col=PANEL):
	var p=ColorRect.new()
	p.color=col
	if interface_style and not playing:
		if col==BG:p.color=interface_style.bg
		elif col in [PANEL,Color("14202d")]:p.color=interface_style.card
		elif col in [Color("0d1722"),Color("0e1924"),Color("101923")]:
			p.color=interface_style.bg.lerp(interface_style.card,.32)
		elif col==Color("213341"):p.color=interface_style.detail.darkened(.45)
	p.position=Vector2(x,y)
	p.size=Vector2(w,h)
	p.mouse_filter=Control.MOUSE_FILTER_IGNORE
	ui.add_child(p)
	return p
func label(t,x,y,size=18,col=INK):
	var l=Label.new()
	l.text=t
	l.position=Vector2(x,y)
	l.theme=interface_theme
	l.add_theme_font_size_override("font_size",size)
	var tint=col
	if interface_style:
		if col==INK:tint=interface_style.ink
		elif col==DIM:tint=interface_style.muted
	l.add_theme_color_override("font_color",tint)
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	ui.add_child(l)
	return l
func btn(t,x,y,w,fn,active=false,h=44):
	var b=Button.new()
	b.text=t
	b.position=Vector2(x,y)
	b.size=Vector2(w,h)
	b.focus_mode=Control.FOCUS_NONE
	setup_interface_style()
	b.theme=interface_theme
	b.add_theme_font_size_override("font_size",16)
	for state in ["normal","hover","pressed","focus"]:
		var base=accent if active else interface_style.card
		var fill=base if state=="normal" else base.lerp(interface_style.detail,.30)
		var edge=interface_style.detail if active else interface_style.detail.darkened(.56)
		var st=interface_style.surface(fill,edge,interface_style.radius)
		st.border_width_bottom=3 if active else (2 if interface_style.index in [1,2,7] else 1)
		b.add_theme_stylebox_override(state,st)
	var text_color=interface_style.bg if active else interface_style.ink
	for key_name in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		b.add_theme_color_override(key_name,text_color)
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.pressed.connect(fn)
	ui.add_child(b)
	var more={"Tập lại":"Chạy lại bài vừa tập với cài đặt hiện tại.","Xuất CSV":"Lưu lịch sử và số liệu phản xạ ra tệp bảng tính.","Đo lại":"Chọn lại thời lượng và thử năm mức độ nhạy.","Dùng mức này":"Lưu độ nhạy đạt điểm cao nhất và trở về Chơi.","Sử dụng":"Dùng hệ số tương đương của game này và quay lại Chơi.","Đang dùng":"Hồ sơ chuột hiện tại, đổi trò chơi để so sánh."}
	if more.has(t):
		tip(b,more[t])
	elif " × " in t:
		tip(b,"Lần lượt thử năm mức độ nhạy. Bắn nhanh và chính xác, giữ nguyên DPI giữa các lượt.")
	return b
func quick_guide(index=0):
	preload("res://guide.gd").show_page(self,index)

func shell(page,title):
	if room:room.chat.cancel()
	if quick_open():
		if ui==quick_panel and page in [4,5]:
			commit_numbers()
			remember_scroll()
			wipe(ui)
			capture=-1
			setup_interface_style()
			var bg=panel(0,0,1280,720,interface_style.bg)
			bg.mouse_filter=Control.MOUSE_FILTER_STOP
			label("AIM FORGE    /    CÀI ĐẶT",80,28,16,accent)
			btn("Hủy   ·   Esc",1010,16,188,close_quick,false,42)
			hint_default="Cuộn để xem thêm. Esc hủy thay đổi."
			hint_line=label(hint_default,80,678,14,DIM)
			hint_line.size.x=1118
			hint_line.clip_text=true
			if page==4:label(title,260,89,26)
			return
		close_quick()
	pause_game.reset()
	pause_game.restarting=false
	death_view.stop(self)
	reset_motion()
	if gear:gear.stop_scope()
	if room:
		room.dismiss()
		room.home_visible=false
		if page!=7 and room.active() and not room.grouped():room.close()
	commit_numbers()
	if page==5 and not settings_editing:
		settings_baseline=cfg.encode_to_text()
		settings_editing=true
	elif page!=5 and settings_editing:
		cfg.clear()
		cfg.parse(settings_baseline)
		settings_baseline=""
		settings_editing=false
	if mission:mission.leave()
	if training:training.end_run()
	if review:review.active=false
	playing=false
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	wipe(ui)
	arena.visible=false
	weapon.visible=false
	setup_interface_style()
	menu_transition(page)
	Engine.max_fps=int(opt("FPS"))
	if not testing:
		sync_window()
	capture=-1
	locked.clear()
	actions.clear()
	hint_default="Chọn một mục để xem hướng dẫn."
	if page!=0:
		panel(0,0,1280,720,BG)
	panel(0,0,1280,77,Color("0d1722"))
	panel(0,76,1280,1,Color("213341"))
	for i in 3:
		var stripe=panel(39+i*10,34-i*4,6,15+i*4,accent)
		stripe.rotation=-0.28
	label("AIM FORGE",84,21,24)
	var selected=4 if page in [1,5] else (0 if page in [6,7] else page)
	for i in 3:
		var x=387+i*161
		var id=[0,2,4][i]
		var n=btn(["Chơi","Thống kê","Cài đặt"][i],x,14,150,[home,stats,quick_settings][i],false,48)
		if room.wire!=null and (room.selecting or not room.result.is_empty() or room.uid==0) and i<3:n.disabled=true
		n.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
		if selected==id:
			n.add_theme_color_override("font_color",accent)
			panel(x+24,73,102,3,accent)
		tip(n,["Chọn khu tập, bối cảnh và bài tập.","Xem kết quả các lượt gần nhất và xuất tệp CSV.","Chỉnh độ nhạy, phím, hình ảnh và vũ khí."][i])
	room.header()
	if interface_style.index!=0:
		var trim=InterfaceStyle.new()
		trim.configure(interface_style.index)
		trim.header=true
		trim.position=Vector2(0,76)
		trim.size=Vector2(1280,3)
		trim.mouse_filter=Control.MOUSE_FILTER_IGNORE
		trim.z_index=2
		ui.add_child(trim)
		trim.set_process(false)
	tip(btn("Thoát",1139,18,104,get_tree().quit,false,40),"Đóng AIM FORGE. Cài đặt được lưu bằng nút Xong và lưu.")
	if page not in [0,5,6,7]:
		panel(0,77,218,643,Color("101923"))
		label("AIM   /   FORGE",26,115,15,accent)
		label("Thống kê" if page==2 else "Chuột",26,158,24)
		tip(btn("Quay lại",24,233,166,home if page==2 else tab.bind(0)),"Trở lại màn Chơi hoặc phần thiết lập chuột.")
		label(title,260,89,26)
	panel(0,685,1280,35,Color("0d1722"))
	panel(39,697,6,10,accent)
	hint_line=label(hint_default,55,692,15,DIM)
func tip(node,msg):
	node.mouse_entered.connect(show_hint.bind(msg))
	node.mouse_exited.connect(clear_hint.bind(msg))
	node.tooltip_text=msg
	return node
func show_hint(msg):
	last_help=msg
	if is_instance_valid(hint_line):
		hint_line.text=msg
		hint_line.modulate=accent
func clear_hint(msg):
	if last_help==msg and is_instance_valid(hint_line):
		hint_line.text=hint_default
		hint_line.modulate=Color.WHITE
func choose(k,v):
	if room.grouped():
		if not room.leader():return
		if k=="Scene":
			room.select_map(v,room.drill if room.drill>=0 else 3)
		elif k=="Zone":
			room.around=bool(v)
			room.select_map(int(opt("Scene")),room.drill if room.drill in [0,1,2] else 0)

	if k=="Scene" or (k=="Zone" and v==0):maps.reset()
	put(k,v)
	home()
func free_zone():
	if online():return true
	return (opt("Zone")==1 or (mode==4 and maps and maps.current!=null)) and mode!=3
func home():
	if room and room.game:room.close()
	if room and room.personal:
		room.share_exercise("back")
		room.personal=false
	stop_dressing_view()
	reset_motion()
	shell(0,"")
	mode=int(opt("Drill"))
	build()
	weapon.visible=false
	bot.visible=false
	cam.position=Vector3(7.2,4.0,4.2)
	cam.fov=78
	cam.look_at(Vector3(1,1.8,-9))
	if mode==4:
		cam.position=Vector3(9.2,6.7,2.5)
		cam.look_at(Vector3(1.0,1.0,-19.5))
		if custom:
			var mid=custom.bounds.get_center()
			var target=custom.ground_point(mid)
			cam.position=target+Vector3(.28,.63,.56)*maxf(custom.bounds.size.x,custom.bounds.size.y)
			cam.look_at(target)
	for j in (0 if mode==4 else 3):
		var marker=Node3D.new()
		arena.add_child(marker)
		marker.position=[Vector3(-2,1.7,-10),Vector3(2.6,2.15,-6),Vector3(4.1,2.35,-8.8)][j]
		marker.look_at(cam.position,Vector3.UP)
		marker.scale=Vector3.ONE*(1.1 if j==1 else 0.72)
		for k in 5:
			var ring=CylinderMesh.new()
			ring.top_radius=0.87-k*0.166
			ring.bottom_radius=ring.top_radius
			ring.height=0.085
			var mat=StandardMaterial3D.new()
			mat.albedo_color=[Color("0c222e"),accent,Color("172834"),Color("f6fcff"),Color("ff4554")][k]
			mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
			ring.material=mat
			var disc=MeshInstance3D.new()
			marker.add_child(disc)
			disc.mesh=ring
			disc.rotation.x=PI/2
			disc.position.z=-k*0.08
	var grad=Gradient.new()
	grad.colors=PackedColorArray([Color(interface_style.bg,.98),Color(interface_style.bg,.81),Color(interface_style.bg,0.)])
	grad.offsets=PackedFloat32Array([0.0,0.47,0.97])
	var tex=GradientTexture1D.new()
	tex.gradient=grad
	var overlay=TextureRect.new()
	overlay.texture=tex
	overlay.position=Vector2(0,77)
	overlay.size=Vector2(880,455)
	overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
	ui.add_child(overlay)
	if interface_style.index==1:
		var snow=InterfaceStyle.new()
		snow.start_noel_menu()
		ui.add_child(snow)
	panel(0,532,1280,153,BG)
	tip(btn("♫    Kho nhạc",46,481,167,open_music,false,37),"Thêm tệp hoặc URL và phát nhạc qua loa trong sân.")
	if mode==4:
		tip(btn("Nhận sát thương  "+("BẬT" if opt("Damage") else "TẮT"),228,481,199,choose.bind("Damage",not opt("Damage")),opt("Damage"),37),HELP.Damage)
	if mission:tip(btn("Vượt ải",278,539,228,room.stages.bind(false) if room.grouped() else mission.screen,false,38),"Chọn nhiệm vụ và cấp AI. Mỗi lượt chỉ có một mạng.")
	if training and review:tip(btn("Huấn luyện viên",520,539,228,training.screen,false,38),"Lộ trình 10 phút, báo cáo, bài di chuyển và kèo bot.")
	panel(881,77,399,455,Color("0e1924"))
	if room.grouped():
		label("NHÓM    /    "+("TRƯỞNG PHÒNG" if room.leader() else "KHÁN GIẢ" if room.members[room.uid].watch else "THÀNH VIÊN"),45,121,15,accent)
		room.map_caption=label("",42,151,34)
		room.map_caption.size=Vector2(795,62)
		room.map_caption.clip_text=true
		room.map_help=label("",46,225,17)
	else:
		label("DUEL     /     MAP TÙY CHỈNH" if custom else "KHU TẬP     /     0%d"%(opt("Scene")+1),45,121,15,accent)
		label((custom.doc.name if custom else MAPS[opt("Scene")]).to_upper(),42,151,29 if custom and custom.doc.name.length()>18 else 42)
		label("Né đòn, giữ góc và chặn bot áp sát." if mode==4 else ("Đứng giữa sân, xoay theo mục tiêu bay." if motion.locked_center() else "Xoay đủ vòng, di chuyển khắp sân." if free_zone() else "Luyện từ sau vạch chắn, mục tiêu ở phía trước."),46,225,18)
	tip(btn("Trường bắn",46,283,183,choose.bind("Zone",0),not free_zone(),48),"Tập ngắm về một phía. Thanh chắn ở giữa tách người chơi và khu bia.")
	tip(btn("Đấu súng 360°",239,283,188,choose.bind("Zone",1),free_zone(),48),"Tracking giữ bạn tại tâm. Trong các bài tập khác, bạn có thể di chuyển khắp sân.")
	tip(btn("Tìm độ nhạy & góc nhìn    →",46,347,381,finder,false,48),"Thử cả Flick và Tracking. So sánh sens và FOV với cấu hình gốc trước khi áp dụng.")
	label("ĐỐI KHÁNG VỚI BẠN",46,418,13,accent) if not room.grouped() else label("HỒ SƠ CHUỘT",46,418,13,accent)
	if not room.grouped():label("Nhóm → Tạo phòng → Đối kháng PvP",46,444,17)
	else:label("%s    /    %s    /    %d DPI"%[GAMES[int(opt("Game"))],("%.3f"%opt("Sensitivity"))+("%" if opt("Game")==4 else ""),opt("DPI")],46,444,19)
	if room.grouped():room.group_controls()
	else:solo_buttons()
	btn("Nhiệm vụ",44,539,219,room.stages.bind(true) if room.grouped() else room.solo_menu,false,38)
	tip(btn("Hướng dẫn",762,539,228,quick_guide,false,38),"Cách luyện tập, chơi cùng bạn và xử lý lỗi kết nối.")
	tip(btn("Tạo & quản lý map    ↗",1005,539,228,maps.open,custom!=null,38),"Tạo, nhập, lưu và chọn bản đồ JSON cho Duel 360°.")
	for i in 5:
		var x=44+i*240
		tip(btn("0%d   /   %s"%[i+1,MAPS[i]],x,585,229,choose.bind("Scene",i),false,67),"Xem trước "+MAPS[i]+" và dùng bối cảnh này cho lượt tập tiếp theo.")
		var marker=panel(x,585,229,4,accent if not custom and i==opt("Scene") else Color("344655"))
		if room.grouped():room.markers.append(marker)
	if room.grouped():room.refresh_party()
	hint_default="Rê chuột lên bài tập để xem cách chơi. Đổi phím trong Cài đặt → Phím và tư thế."
	if room.grouped():
		for item in ui.get_children():
			if not item is Button:continue
			if item.text.begins_with("Nhận sát thương") or (not room.leader() and (item.position.y in [283.,347.,539.,585.] and item.text!="Hướng dẫn")):
				item.disabled=true
				item.tooltip_text="Dành cho trưởng phòng" if not room.leader() else "Bài cá nhân hoặc tùy chọn chỉ áp dụng khi chơi một mình"
		hint_default="Mở Nhóm để xem thành viên, địa chỉ kết nối và chia sẻ nhạc."
	hint_line.text=hint_default

func solo_buttons():
	label("BÀI TẬP    /    1 NGƯỜI",908,105,15,DIM)
	var steps=[0,1,2,4]
	var titles=["Flick   /   Chuyển tâm","Tracking   /   Bám mục tiêu","Peek   /   Giữ góc","Duel   /   Đấu phản xạ"]
	var tips=["Bắn từng bia. Bia tiếp theo đổi vị trí ngay sau khi trúng.","Giữ laser trên mục tiêu để ghi điểm. Ở 360° bạn đứng tại tâm, mục tiêu bay đổi tốc độ, độ cao và bán kính.","Chờ bot ló khỏi chắn. Ở sân 360°, bot chạy cắt ngang từ nhiều hướng.","Bot có thể nghiêng, giữ góc và bắn trượt. Chỉ bên bắn trúng mới ghi điểm. Nấp sau vật chắn để ngắt ngắm."]
	for i in 4:
		var n=btn(titles[i],907,141+i*57,307,choose.bind("Drill",steps[i]),mode==steps[i],47)
		tip(n,"Theo dõi bot chạy cắt ngang quanh sân. Bắn trước khi bot đổi hướng." if i==2 and free_zone() else tips[i])
	label("%d giây   /   %s"%[opt("Seconds"),"Laser • LUX" if mode==1 else GUNS[opt("Weapon")]],910,375,16,DIM)
	if mode==4:
		label(("Bot %d ms   •   100 HP   •   3 ống hồi"%effective_ms()) if opt("Damage") else "Bot %d ms   •   Bạn miễn sát thương"%effective_ms(),910,402,15,accent)
	tip(btn("BẮT ĐẦU     →",907,432,307,start.bind(mode),true,60),tips[steps.find(mode)])

func rate(game,v):
	return Profiles.rate(game,v,opt("Custom yaw"))
func inverse(game,q):
	return Profiles.inverse(game,q,opt("Custom yaw"))
func bounded(v):
	return clamp(v,0.0,200.0) if opt("Game")==4 else clamp(v,0.001,100.0)

func scoped_sensitivity(power: int,base: float) -> float:
	var game_id=int(opt("Game"))
	var section="scope_sensitivity_%d"%game_id
	var automatic=bounded_for(game_id,inverse(game_id,rate(game_id,base)/power))
	return bounded_for(game_id,float(cfg.get_value(section,str(power),automatic)))

func mouse_ads_rate() -> float:
	var game_id=int(opt("Game"))
	var base=rate(game_id,sens)
	var blend=ads*ads*(3.-2.*ads)
	if gear.parts.x in [2,3,4,5]:
		var power=int(gear.Attachments.POWER[gear.parts.x])
		return lerpf(base,rate(game_id,scoped_sensitivity(power,sens)),blend)
	return base/lerpf(1.0,magnification(),blend)

func scope_sensitivity_menu():
	shell(5,"")
	var game_id=int(opt("Game"))
	label("Độ nhạy ống ngắm",80,104,32)
	label("%s   •   Độ nhạy gốc %.3f"%[GAMES[game_id],float(opt("Sensitivity"))],82,164,18,DIM)
	for i in range(2):
		var power=2 if i==0 else 4
		var y=230+i*79
		label("Ống ngắm %d×"%power,90,y+10,21)
		var value=SpinBox.new()
		value.position=Vector2(400,y)
		value.size=Vector2(280,45)
		value.min_value=0. if game_id==4 else .001
		value.max_value=200. if game_id==4 else 100.
		value.step=.001
		value.value=scoped_sensitivity(power,float(opt("Sensitivity")))
		value.value_changed.connect(save_scope_sensitivity.bind(power))
		ui.add_child(value)
	btn("Quy đổi từ độ nhạy gốc",90,415,390,convert_scope_sensitivity,true)
	label("Chia tốc độ quay theo độ phóng đại để giữ cảm giác rê tâm trong kính.",90,483,17,DIM)
	btn("←  Chuột",90,610,205,settings)

func save_scope_sensitivity(value: float,power: int):
	cfg.set_value("scope_sensitivity_%d"%int(opt("Game")),str(power),bounded(value))
	save()

func convert_scope_sensitivity():
	var game_id=int(opt("Game"))
	var base=rate(game_id,float(opt("Sensitivity")))
	for power in [2,4]:save_scope_sensitivity(inverse(game_id,base/power),power)
	scope_sensitivity_menu()
func cm():
	return 914.4/(opt("DPI")*rate(opt("Game"),opt("Sensitivity")))
const NAMES={"Polite":"Tắt thoại tự phát của bot","Bot profanity":"Cho phép lời tục của bot","Enemy quality":"Đồ họa kẻ địch","Bots":"Số bot ban đầu","Waves":"Tăng dần   /   n + 1","Damage":"Duel  •  Người chơi nhận sát thương","Bot level":"AI đối thủ","Auto reload":"Tự nạp đạn","Atmosphere":"Hiệu ứng môi trường","Quality":"Đồ họa","Motion":"Chuyển động tay","Flash":"Chớp đầu nòng","Game":"Trò chơi","Sensitivity":"Độ nhạy","Custom yaw":"Yaw riêng","Invert Y":"Đảo trục dọc","Seconds":"Thời gian (s)","Speed":"Tốc độ","Size":"Kích thước","Bot ms":"Bot ms","Target":"Mục tiêu","Adaptive":"Tự điều chỉnh","Head only":"Chỉ tính đầu","Interface style":"Phong cách","Crosshair":"Tâm ngắm","Fullscreen":"Toàn màn hình","Gun":"Hiện súng","Weapon":"Loại súng","Scope":"Ống của súng","Laser scope":"Ống laser","Recoil":"Độ giật","Volume":"Âm lượng","WASD":"Di chuyển"}
const HELP={"Polite":"Tắt giọng giả, phụ đề và cử chỉ đi kèm thoại tự phát của bot.","Bot profanity":"Bật bản lời tục khi bot nổi cáu. Tắt để dùng câu nói nhẹ hơn.","Enemy quality":"Thấp dùng mẫu gốc. Vừa dùng Sentinel nhẹ. Cao thêm vật liệu. Ultra dùng giáp chi tiết, độc lập với môi trường.","Bots":"Chọn từ 1 đến 10 đối thủ cùng lúc. Bot bị hạ xuất hiện lại sau một khoảng nghỉ.","Waves":"Hạ đủ n bot để tăng lên n + 1. Đếm lại từ 0 mỗi khi tăng, tối đa 10 bot.","Damage":"Bật để bạn và bot cùng có 100 HP và 3 ống. Tắt để miễn sát thương cho bạn. Bot vẫn có máu và biết băng bó.","Bot level":"Từ truy đuổi, nấp, nghe và trượt đến đi vòng, dùng dao và nghi binh. Bot ms lần lượt ×1,35 / 1 / 0,8 / 0,64 / 0,5.","Auto reload":"Nạp băng mới khi hết đạn. Bạn cũng có thể bấm phím Nạp đạn trong lúc chơi.","Atmosphere":"Tuyết, hạt bụi, đốm sáng hoặc mưa tùy sân. Tự tắt ở chế độ Tốc độ và khi đo độ nhạy.","Quality":"Tốc độ dựng 3D ở 70%. Cân bằng giữ 2×. Đẹp thêm khử răng cưa và vân bề mặt. Ultra thêm bóng động và hình học chi tiết.","Flash":"Tắt chớp khi bắn mà vẫn giữ chuyển động của súng.","Motion":"Bật chuyển động tay khi đi và khi đứng yên. Khi ngắm, chuyển động được giảm dần.","Game":"Chọn game để tự đổi độ nhạy theo cm/360°. Minecraft Java dùng thang 0–200%.","Sensitivity":"Nhập con số trong game. Chọn đúng trò chơi trước khi nhập.","DPI":"DPI thực của chuột, dùng để tính cm/360°. Ứng dụng không đổi DPI phần cứng.","Custom yaw":"Số độ quay trên một count ở độ nhạy 1, chỉ dùng cho Custom.","Invert Y":"Đảo hướng nhìn khi đưa chuột lên hoặc xuống.","Seconds":"Thời lượng một lượt. Bài đo độ nhạy có thời gian riêng.","Speed":"Tốc độ bài tập. Duel có HP cố định cùng tốc độ tối đa cho cả hai bên.","Size":"Hệ số kích thước mục tiêu. Duel và bài đo giữ kích thước chuẩn.","Bot ms":"Mốc gốc 100–2000 ms. Tùy cấp AI, tối thiểu 80 ms. Lv 3–5 có thể phản ứng nhanh hơn khi bạn sơ hở. Gõ số để lưu ngay, không cần Enter.","Target":"Chọn bia cầu hoặc hình người. Duel dùng robot.","Adaptive":"Dựa vào tỉ lệ của lượt trước để điều chỉnh bài tiếp theo.","Head only":"Chỉ tính đầu ở bài tập thường. Duel bật sát thương luôn tính riêng từng bộ phận.","Interface style":"Đổi kiểu chữ, bảng màu, nút, chuyển cảnh và HUD trong trận.","Crosshair":"Chiều dài mỗi vạch tâm ngắm.","Fullscreen":"Bật chế độ toàn màn hình. Tắt để trở lại kích thước cũ.","Gun":"Ẩn hoặc hiện mô hình súng trong góc nhìn thứ nhất.","Weapon":"Mỗi dòng có ngoại hình, độ giật và nhịp bắn khác nhau. SMG và Carbine bắn liên tục.","Laser scope":"Chọn kính cho súng laser trong Tracking. Bài đo giữ cùng thước ngắm cho mọi mức thử.","Scope":"Lưu riêng cho súng vừa chọn. Độ nhạy khi ngắm thay đổi theo mức phóng đại.","Recoil":"Sau mỗi phát, tâm ngắm sẽ nhích lên. Tắt khi cần đo độ nhạy.","Volume":"Âm lượng tiếng súng, trúng đích, bước chân và hiệu ứng. Âm lượng nhạc nằm trong Âm thanh.","WASD":"Cho phép đi lại trong trường bắn. Trong Tracking 360° bạn đứng cố định tại tâm sân.","FOV":"Góc nhìn ngang khi không ngắm, tính theo độ.","FPS":"Giới hạn khung hình mỗi giây. Đặt 0 để bỏ giới hạn."}
func field(k,i,values):
	var x=80+int(i/4.0)*603
	var y=236+(i%4)*76
	if i in [8,9]:
		x=80 if i==8 else 683
		y=538
	panel(x,y,515,65,Color("14202d"))
	var field_node
	if values.is_empty():
		var b=CheckButton.new()
		if k=="Waves":b.name="GrowingBotWaves"
		b.text=NAMES.get(k,k)
		b.button_pressed=opt(k)
		b.toggled.connect(change.bind(k))
		field_node=b
		b.position=Vector2(x+16,y+10)
		b.size=Vector2(480,44)
	else:
		label(NAMES.get(k,k),x+20,y+20,17)
		if k=="Bot ms":
			var b=LineEdit.new()
			b.name="DuelTime"
			b.text=str(int(opt(k)))
			b.max_length=4
			b.select_all_on_focus=true
			b.alignment=HORIZONTAL_ALIGNMENT_CENTER
			b.text_changed.connect(update_ms.bind(b))
			b.text_submitted.connect(func(_text): b.release_focus())
			b.focus_exited.connect(commit_ms.bind(b))
			field_node=b
		elif k=="Bots":
			var b=OptionButton.new()
			b.name="InitialBotCount"
			for count in range(int(values[0]),int(values[1])+1):
				b.add_item(str(count),count)
			b.select(clampi(int(opt(k)),int(values[0]),int(values[1]))-int(values[0]))
			b.item_selected.connect(func(index):change(b.get_item_id(index),k))
			field_node=b
		elif values[0] is String:
			var b=OptionButton.new()
			for a in values:
				b.add_item(a)
			b.select(int(opt(k)))
			if k=="Game":
				b.item_selected.connect(switch_game)
			else:
				b.item_selected.connect(change.bind(k))
			field_node=b
		else:
			var b=SpinBox.new()
			b.min_value=values[0]
			b.max_value=values[1]
			b.step=values[2]
			b.value=opt(k)
			b.value_changed.connect(change.bind(k))
			b.get_line_edit().text_changed.connect(func(_text): b.set_meta("dirty",true))
			field_node=b
		field_node.position=Vector2(x+249,y+12)
		field_node.size=Vector2(247,42)
	if k not in ["Waves","Bot ms","Bots"]:field_node.name="Option_"+k.replace(" ","_")
	if field_node is OptionButton:
		field_node.fit_to_longest_item=false
		field_node.clip_text=true
	field_node.theme=interface_theme
	ui.add_child(field_node)
	tip(field_node,HELP[k])
	var field_area=panel(x,y,228 if not values.is_empty() else 1,64,Color.TRANSPARENT)
	field_area.mouse_filter=Control.MOUSE_FILTER_STOP
	tip(field_area,HELP[k])
func preset_ms(ms):
	put("Bot ms",ms)
	var node=ui.find_child("DuelTime",true,false)
	if node:
		node.text=str(ms)
		node.modulate=Color.WHITE
func update_ms(text,line):
	var value=text.strip_edges()
	if value.is_valid_int() and int(value)>=100 and int(value)<=2000:
		line.modulate=Color.WHITE
		if opt("Bot ms")!=int(value):
			put("Bot ms",int(value))
	else:
		line.modulate=Color("ffb674")
func commit_ms(line):
	if not line.is_inside_tree():
		return
	update_ms(line.text,line)
	line.text=str(int(opt("Bot ms")))
	line.modulate=Color.WHITE
func commit_numbers():
	var ms=ui.find_child("DuelTime",true,false)
	if ms:
		commit_ms(ms)
	for n in ui.find_children("*","SpinBox",true,false):
		if n.get_meta("dirty",false) or n.get_line_edit().has_focus():
			n.set_meta("dirty",false)
			n.apply()
func change(v,k):
	put(k,v)
	if k in ["Interface style","Weapon"]:
		settings()
	if k=="Fullscreen" and not testing and not settings_editing:
		sync_window()
func switch_game(i):
	commit_numbers()
	var q=rate(opt("Game"),opt("Sensitivity"))
	put("Game",i)
	put("Sensitivity",bounded(snapped(inverse(i,q),0.001)))
	settings()
var scroll_memory={}
var settings_focus={}
func remember_control(scroll):
	var current=get_viewport().gui_get_focus_owner()
	if current and scroll.is_ancestor_of(current):
		settings_focus[scroll.get_meta("section",active_tab)]=scroll.get_path_to(current)

func restore_control(scroll,index):
	if not is_instance_valid(scroll) or not scroll.is_inside_tree():return
	if settings_focus.has(index):
		var focus=scroll.get_node_or_null(settings_focus[index])
		if focus is Control and focus.is_visible_in_tree() and focus.focus_mode!=Control.FOCUS_NONE:focus.grab_focus()
	scroll.scroll_vertical=scroll_memory.get(index,0)

func remember_scroll():
	var scroll=ui.get_node_or_null("SettingsScroll")
	if scroll:
		remember_control(scroll)
		scroll_memory[scroll.get_meta("section",active_tab)]=scroll.scroll_vertical

func tab(i):
	active_tab=i
	settings()
func scroll_settings(first: int):
	var end=ui.get_child_count()
	var scroll=ScrollContainer.new()
	scroll.name="SettingsScroll"
	scroll.set_meta("section",active_tab)
	restore_control.call_deferred(scroll,active_tab)
	scroll.position=Vector2(80,223)
	scroll.size=Vector2(1134,374)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO
	scroll.follow_focus=true
	scroll.theme=interface_theme
	ui.add_child(scroll)
	var contents=Control.new()
	contents.custom_minimum_size=Vector2(1118,0)
	scroll.add_child(contents)
	for i in range(end-1,first-1,-1):
		var item=ui.get_child(i) as Control
		if not item:continue
		var point=item.position-Vector2(80,223)
		item.reparent(contents,false)
		item.position=point
		contents.custom_minimum_size.y=maxf(contents.custom_minimum_size.y,point.y+item.size.y+13.)
		contents.move_child(item,0)

func normal_query(value):
	var q=value.to_lower().strip_edges()
	var accents=["aáàạảãâấầậẩẫăắằặẳẵ","eéèẹẻẽêếềệểễ","iíìịỉĩ","oóòọỏõôốồộổỗơớờợởỡ","uúùụủũưứừựửữ","yýỳỵỷỹ","dđ"]
	for letters in accents:
		for letter in letters:q=q.replace(letter,letters[0])
	return q

func setup_search(search):
	var entries=[
		["Chuột và ngắm",0,"sen sens sensitivity độ nhạy DPI game yaw đảo trục",tab.bind(0)],
		["Độ nhạy ống ngắm",0,"ADS sen scope 2x 4x",scope_sensitivity_menu],
		["Quy đổi độ nhạy",0,"chuyển game dpi sen",conversion_menu],
		["Phím và tư thế",3,"đi lại di chuyển nằm ngồi giữ nút bật tắt lean "+", ".join(BINDS),tab.bind(3)],
		["Vũ khí",4,"súng nạp đạn giật laser",tab.bind(4)],
		["Phụ kiện vũ khí",4,"ống ngắm nòng đèn laser",gear.attachments_menu.bind(int(opt("Weapon")))],
		["Trận và bot • Bài tập",1,"thời gian giây tốc độ mục tiêu bia bot ms",tab.bind(1)],
		["Trận và bot • Duel",6,"quân số AI độ khó sát thương tăng dần lời tục thoại",tab.bind(6)],
		["Hình ảnh",2,"fps giới hạn màn hình môi trường fov đồ họa chất lượng",tab.bind(2)],
		["Nhân vật và chiến đấu",2,"skin máu vết đạn trang phục mũ",show_visuals],
		["Giao diện và HUD",7,"tâm ngắm crosshair rung nhòe phong cách noel",tab.bind(7)],
		["Bảng hiệu năng",7,"fps vram draw calls 1% low",performance_settings],
		["Âm thanh và liên lạc",5,"nhạc loa hiệu ứng âm lượng music",tab.bind(5)],
		["Bộ đàm và micro",5,"voice mic microphone nói đàm thoại phím nói",radio_controls]]
	var results=VBoxContainer.new()
	results.position=Vector2(681,144)
	results.size.x=516
	results.z_index=36
	ui.add_child(results)
	search.text_changed.connect(func(raw):
		wipe(results)
		var q=normal_query(raw)
		if q.is_empty():return
		for row in entries:
			if not normal_query(row[0]+" "+row[2]).contains(q):continue
			var b=btn(row[0],0,0,516,open_search_result.bind(row),false,40)
			b.reparent(results,false)
			b.custom_minimum_size=Vector2(516,40)
			if results.get_child_count()==8:break
		if not results.get_child_count():
			var none=btn("Không tìm thấy mục phù hợp",0,0,516,func():pass)
			none.disabled=true
			none.reparent(results,false))
	search.text_submitted.connect(func(_v):
		if results.get_child_count() and not results.get_child(0).disabled:results.get_child(0).pressed.emit())

func open_search_result(row):
	active_tab=row[1]
	settings_focus.erase(active_tab)
	scroll_memory[active_tab]=0
	row[3].call()

func settings():
	shell(5,"")
	label("Cài đặt",80,95,32)
	save_note=label("Hồ sơ cá nhân" if save_ok else "Lỗi lưu hồ sơ",292,112,15,DIM)
	var search=LineEdit.new()
	search.name="SettingsSearch"
	search.placeholder_text="Tìm mục  ·  sen, mic, FPS, phím…"
	search.position=Vector2(681,98)
	search.size=Vector2(516,43)
	search.theme=interface_theme
	search.clear_button_enabled=true
	ui.add_child(search)
	var x=80
	for id in SETTINGS_ORDER:
		var width=198 if id==5 else (172 if id==7 else 140)
		var b=btn(TABS[id],x,164,width,tab.bind(id),active_tab==id or (id==1 and active_tab==6),46)
		b.add_theme_font_size_override("font_size",15)
		x+=8+width
	var scroll_start=ui.get_child_count()
	if active_tab==5:
		radio.draw()
		scroll_settings(scroll_start)
		btn("Bộ đàm và micro",80,610,230,radio_controls)
		btn("Xong và lưu",1000,610,198,save_settings_and_done,true)
		setup_search(search)
		return
	var groups=[
		{"Game":GAMES,"Sensitivity":[0 if opt("Game")==4 else 0.001,200 if opt("Game")==4 else 100,0.001],"DPI":[100,32000,50],"Custom yaw":[0.0001,1,0.0001],"Invert Y":[]},
		{"Seconds":[10,300,5],"Speed":[0.3,3,0.1],"Size":[0.5,2,0.1],"Bot ms":[100,2000,10],"Target":["Bia cầu","Robot","Lính"],"Head only":[],"Adaptive":[],"WASD":[]},
		{"FOV":[60,130,1],"FPS":[0,1000,10],"Fullscreen":[],"Quality":["Tốc độ","Cân bằng","Đẹp","Ultra  •  Chân thực"],"Atmosphere":[],"Enemy quality":["Thấp","Vừa   •   Sentinel","Cao","Ultra","Theo môi trường"]},
		{},
		{"Weapon":GUNS,"Gun":[],"Recoil":[],"Motion":[],"Flash":[],"Auto reload":[],"Laser scope":LENSES},{},
		{"Bots":[1,10,1],"Waves":[],"Bot level":["Lv 1 • Tân binh","Lv 2 • Cân bằng","Lv 3 • Chiến thuật","Lv 4 • Tinh nhuệ","Lv 5 • Ác mộng"],"Damage":[],"Polite":[],"Bot profanity":[]},{"Interface style":InterfaceStyle.NAMES,"Crosshair":[2,25,1]}]
	var group=groups[active_tab]
	if active_tab in [1,6]:
		btn("Luật bài tập",80,234,255,tab.bind(1),active_tab==1,43)
		btn("Duel và quân số",345,234,250,tab.bind(6),active_tab==6,43)
		label("Chỉ chủ phòng đổi luật nhóm. Thay đổi cho lượt sau." if room.grouped() else "Áp dụng từ lượt tiếp theo.",683,247,16,DIM)
	var field_start=ui.get_child_count()
	var i=0
	for k in group:
		field(k,8 if k=="Polite" else (9 if k=="Bot profanity" else i),group[k])
		i+=1
	if active_tab==0:
		lab.native_setting()
		label("FOV riêng cho bài đo. FOV khi chơi ở mục Hiển thị.",686,346,16,DIM)
		tip(btn("So sánh giữa các game",683,398,515,conversion_menu,false,64),"Đổi độ nhạy giữa các game khi cùng DPI và quãng xoay 360°.")
		label("Minecraft Java   /   0–200%" if opt("Game")==4 else "Quy đổi theo góc xoay ngang, không dùng ADS.",685,497,16,DIM)
		btn("Độ nhạy ống ngắm 2× / 4×",683,536,515,scope_sensitivity_menu,true,48)
	if active_tab==1:
		label("Đổi độ khó trong mục Duel và quân số.",84,554,16,DIM)
		label("Bot ms",85,622,16,DIM)
		for mi in 4:
			var ms=[200,350,500,600][mi]
			tip(btn(str(ms)+" ms",185+mi*114,613,106,preset_ms.bind(ms),false,38),"Đặt thời hạn bắn của bot Duel thành %d ms."%ms)
	if active_tab==6:
		panel(683,236,515,294,Color("14202d"))
		label("DUEL    /    QUÂN SỐ",711,262,17,accent)
		label("Cố định",711,305,20)
		label("Giữ 1–10 đối thủ. Bot bị hạ sẽ quay lại.",711,338,16,DIM)
		label("Tăng dần   •   n + 1",711,388,20)
		label("Ví dụ   2 bot → hạ 2 → 3 bot → hạ 3 → 4 bot",711,422,16,DIM)
		label("Tối đa 10 bot. Đặt lại khi bắt đầu lượt mới.",711,456,16,DIM)
		label("Bot cơ bản %d ms   •   Gốc %d ms ở Bài tập."%[effective_ms(),opt("Bot ms")],711,494,15,accent)
	if active_tab==2:
		btn("Nhân vật và chiến đấu",683,394,515,show_visuals,true,54)
	if active_tab==7:
		btn("Bảng hiệu năng   /   FPS",683,236,515,performance_settings,false,58)
		var impact_toggle=CheckButton.new()
		impact_toggle.theme=interface_theme
		impact_toggle.text="Rung và nhòe khi giao tranh"
		impact_toggle.position=Vector2(683,313)
		impact_toggle.size=Vector2(515,50)
		impact_toggle.button_pressed=opt("Impact effects")
		impact_toggle.toggled.connect(func(value):put("Impact effects",value))
		ui.add_child(impact_toggle)
		label("Phong cách áp dụng cho menu và HUD ở lần dựng kế tiếp.",80,425,16,DIM)
	if active_tab in [1,6]:
		for child in ui.get_children().slice(field_start):child.position.y+=52
	if active_tab==3:
		binding_menu()
	if active_tab==4:
		label("Băng đạn    P9  15    •    V12  32    •    ARC  30    •    L40  12    •    S7  5    •    SG8  8",686,545,13,accent)
		btn("Phụ kiện vũ khí",686,565,330,gear.attachments_menu.bind(int(opt("Weapon"))),true,38)
	scroll_settings(scroll_start)
	if active_tab==3:btn("Bộ đàm và micro   →",310,610,260,radio_controls)
	setup_search(search)
	hint_default="Tùy chọn trận, trang bị và đồ họa áp dụng ở lượt sau. Esc để hủy."
	hint_line.text=hint_default
	tip(btn("Đặt lại mục này",80,610,204,restore_tab.bind(group)),"Chỉ khôi phục nhóm cài đặt đang mở.")
	tip(btn("Xong và lưu",1000,610,198,save_settings_and_done,true),"Lưu thay đổi và quay về màn trước.")
func performance_settings():
	shell(5,"")
	label("Bảng hiệu năng",80,104,32)
	label("Chọn chỉ số hiện trong trận và trong menu Esc.",80,164,18,DIM)
	label("1% low lấy tối đa 1.440 khung gần nhất. VRAM là số Godot báo.",80,202,16,DIM)
	performance_hud.show_options(close_performance_settings)

func close_performance_settings():
	performance_hud.close_options()
	settings()

func restore_tab(group):
	commit_numbers()
	if active_tab==7:
		put("Impact effects",true)
		if cfg.has_section("performance_hud"):cfg.erase_section("performance_hud")
	if active_tab==0 and cfg.has_section("scope_sensitivity_%d"%int(opt("Game"))):cfg.erase_section("scope_sensitivity_%d"%int(opt("Game")))
	if active_tab==1:
		preset_ms(defaults["Bot ms"])
	if active_tab==3:
		if cfg.has_section("keys"):
			cfg.erase_section("keys")
		save()
	for k in group:
		if k!="Scope":put(k,0 if k=="Interface style" else defaults.get(k,false))
	if active_tab==4 and cfg.has_section("optics"):
		cfg.erase_section("optics")
		save()
	settings()
func key(i):
	return int(cfg.get_value("keys",str(i),KEYS[i]))
func latch(i):
	return cfg.get_value("keys","tap"+str(i),i==PRONE_KEY)
func key_label(code):
	if code==KEY_QUOTELEFT:return " `  /  ~"
	if code>0:
		return OS.get_keycode_string(code)
	return {1:"Chuột trái",2:"Chuột phải",3:"Chuột giữa",8:"Chuột 4",9:"Chuột 5"}.get(-code,"Chuột")
func binding_menu():
	var columns=[[0,1,2,3,4,5,PRONE_KEY,PEEK_KEY,6,7,8],[9,10,11,12,13,14,15,16,17,18,19,PICKUP_KEY,MOD_KEY]]
	for column in columns.size():
		var x=80+column*603
		panel(x,225,515,45+39*columns[column].size(),Color(interface_style.card,.42))
		label(["DI CHUYỂN & TƯ THẾ","CHIẾN ĐẤU & TRANG BỊ"][column],x+16,233,13,accent)
		for row in columns[column].size():
			var i=columns[column][row]
			var y=253+39*row
			label(BINDS[i],x+16,y+4,16)
			var binding=btn((key_label(key(8))+" + "+key_label(key(0))) if i==PEEK_KEY and key(i)==0 else key_label(key(i)),x+175,y,157,listen.bind(i),false,32)
			binding.add_theme_font_size_override("font_size",14)
			tip(binding,"Bấm để đổi phím. Nếu trùng, hai phím sẽ đổi chỗ.")
			if i in [5,6,7,8,10,PRONE_KEY]:
				var toggle=CheckButton.new()
				toggle.theme=interface_theme
				toggle.text="Nhấn 1 lần"
				toggle.add_theme_font_size_override("font_size",14)
				toggle.position=Vector2(x+355,y)
				toggle.size=Vector2(145,32)
				toggle.button_pressed=latch(i)
				toggle.toggled.connect(set_latch.bind(i))
				ui.add_child(toggle)
				tip(toggle,"Tích để nhấn bật/tắt. Bỏ tích để giữ phím.")
	tip(label("Chữa trị • Nhấn để tiêm, giữ để băng bó",699,767,15,DIM),"Đổi phím Chữa trị ở hàng phía trên.")

func radio_key_hint(i):
	return ("Bấm " if latch(i) else "Giữ ")+key_label(key(i))

func radio_controls():
	shell(5,"")
	room.voice.finish(false)
	label("Bộ đàm và micro",80,104,31)
	label(BINDS[TEAM_RADIO_KEY],82,197,21)
	label("Sảnh nhóm và trận co-op",82,229,16,DIM)
	btn(key_label(key(TEAM_RADIO_KEY)),390,191,220,listen.bind(TEAM_RADIO_KEY))
	var toggle=CheckButton.new()
	toggle.theme=interface_theme
	toggle.text="Bấm để bật / tắt"
	toggle.position=Vector2(638,195)
	toggle.button_pressed=latch(TEAM_RADIO_KEY)
	toggle.toggled.connect(set_latch.bind(TEAM_RADIO_KEY))
	ui.add_child(toggle)
	tip(toggle,"Bỏ tích để giữ phím trong lúc nói.")

	label("Micro",82,316,21)
	var devices=room.voice.microphones()
	var selected=room.voice.resolved_microphone()
	var picker=OptionButton.new()
	picker.position=Vector2(390,306)
	picker.size=Vector2(545,46)
	picker.theme=interface_theme
	picker.clip_text=true
	for device in devices:
		picker.add_item("Mặc định của hệ thống" if device=="Default" else device)
	picker.selected=maxi(0,devices.find(selected))
	picker.item_selected.connect(func(index):room.voice.select_microphone(devices[index]))
	ui.add_child(picker)
	btn("Làm mới",954,306,180,radio_controls)
	if not devices.has(room.voice.preferred_microphone()):
		label("Micro đã lưu hiện không có. Đang dùng thiết bị mặc định.",390,369,16,DIM)


	label("Khuếch đại micro",82,412,21)
	var boost=HSlider.new()
	boost.name="VoiceGain"
	boost.min_value=-12
	boost.max_value=30
	boost.step=1
	boost.value=room.voice.gain_db()
	boost.position=Vector2(390,409)
	boost.size=Vector2(455,36)
	ui.add_child(boost)
	var gain_text=label("%+d dB"%int(boost.value),863,412,18)
	boost.value_changed.connect(func(db):
		cfg.set_value("voice","gain_db",db)
		gain_text.text="%+d dB"%int(db)
		save())
	btn("Đặt lại",954,404,180,func():boost.value=0.,false,42)
	label("Giọng nhỏ thì tăng dần. Nếu bị rè, giảm về 0 dB. Chỉ áp dụng cho bộ đàm.",82,468,17,DIM)
	label("Không có tín hiệu? Chọn đúng micro và kiểm tra quyền micro trong Windows.",82,502,17,DIM)
	label("Trong co-op, Ctrl + F9 dùng để đo mạng.",82,536,17,DIM)
	btn("Xong và lưu",1000,610,198,save_settings_and_done,true)
	btn("← Cài đặt",80,610,210,settings)

func set_latch(value,i):
	cfg.set_value("keys","tap"+str(i),value)
	save()
func listen(i):
	capture=i
	panel(0,0,1280,720,Color(0.01,0.04,0.07,0.92)).mouse_filter=Control.MOUSE_FILTER_STOP
	label("Đổi phím   /   "+BINDS[i],375,269,32,accent)
	label("Bấm phím hoặc nút chuột mới. Esc để hủy.",375,353,21)
func assign(code):
	var swapped=""
	var old=key(capture)
	for i in BINDS.size():
		if key(i)==code and i!=capture:
			swapped=BINDS[i]
			cfg.set_value("keys",str(i),old)
	cfg.set_value("keys",str(capture),code)
	save()
	close_binding_capture()
	if swapped!="":show_hint("Đã đổi chỗ với "+swapped+"  •  "+key_label(old))

func close_binding_capture():
	if capture==TEAM_RADIO_KEY:
		radio_controls()
	else:
		settings()
func peek_requested():
	if key(PEEK_KEY)!=0:return raw_held(PEEK_KEY)
	return raw_held(8) and raw_held(0)

func raw_held(i):
	return locked.get(i,false) if latch(i) else actions.get(i,false)

func held(i):
	if i==5:
		return Travel.wants_low(raw_held(5),raw_held(14),terrain,base_pos+Vector3.UP*jump_y)
	if i==8 and raw_held(14):return false
	return raw_held(i)

func press_action(i):
	if latch(i):
		locked[i]=not raw_held(i)
		if i in [6,7] and held(i):locked[13-i]=false
	if i==14:
		locked[5]=false
		locked[PRONE_KEY]=false
func conversion_menu():
	shell(4,"Quy đổi độ nhạy")
	label("Cùng DPI và quãng xoay ngang 360°   /   %.2f cm"%cm(),260,150,22,accent)
	var q=rate(opt("Game"),opt("Sensitivity"))
	for i in GAMES.size():
		var v=inverse(i,q)
		label(GAMES[i],265,201+58*i,21)
		var ok=abs(bounded_for(i,v)-v)<0.000001
		label(("%.5f"%v+("%" if i==4 else "")) if ok else "Ngoài phạm vi",602,201+58*i,21,accent)
		if ok:
			btn("Đang dùng" if i==opt("Game") else "Sử dụng",960,195+58*i,210,use_game.bind(i,v),i==opt("Game"))
	label("Cùng DPI, không ADS. Minecraft Java dùng thang 0–200%. Lưu đến 0.001.",260,561,16,DIM)
	tip(btn("Quay lại",260,625,180,settings),"Trở lại nhóm Chuột.")
func bounded_for(i,v):
	return clamp(v,0.0,200.0) if i==4 else clamp(v,0.001,100.0)
func use_game(i,v):
	put("Game",i)
	put("Sensitivity",bounded(snapped(v,0.001)))
	settings()
func reset():
	put("Adaptive",false)
	for k in defaults:
		put(k,defaults[k])
	settings()
func finder():
	lab.intro()
func hip_fov():
	return float(lab.current[1]) if mode==3 and lab.current.size()>1 else float(opt("FOV"))
func apply_sens(v):
	put("Sensitivity",bounded(snapped(v,0.001)))
	home()
func mesh(parent,pos,dim,col,ball=false,lit=false):
	var n=MeshInstance3D.new()
	var m
	if ball:
		m=SphereMesh.new()
		m.radial_segments=24
		m.rings=12
	else:
		m=BoxMesh.new()
	var mat=StandardMaterial3D.new()
	mat.albedo_color=col
	if lit:
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material=mat
	n.mesh=m
	parent.add_child(n)
	n.position=pos
	n.scale=dim
	return n
func box(p,d,col):
	mesh(arena,p,d,col)
func make_shader(code):
	var sh=Shader.new()
	sh.code=code
	return sh
func materials():
	var noise=FastNoiseLite.new()
	noise.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency=.023
	noise.fractal_octaves=5
	noise.seed=421
	var tile=noise.get_seamless_image(256,256)
	tile.generate_mipmaps()
	grain_map=ImageTexture.create_from_image(tile)
	sky_program=make_shader("""
shader_type sky;
uniform vec3 top_color;
uniform vec3 rim_color;
uniform sampler2D cloud : filter_linear_mipmap,repeat_enable;
uniform bool night;
void sky(){
	vec3 dir=normalize(EYEDIR);
	float height=max(0.001,dir.y);
	vec3 sun=normalize(vec3(-0.54,0.57,-0.84));
	float angle=clamp(dot(dir,sun),0.,1.);
	vec2 uv=dir.xz/(height+.12);
	vec3 c=mix(rim_color,top_color,smoothstep(.02,.89,pow(height,.62)));
	if(!night){
		float noise=texture(cloud,uv*.28).r*.72+texture(cloud,uv*.78).r*.28;
		float sheet=smoothstep(.52,.74,noise)*smoothstep(.01,.23,height);
		c=mix(c,vec3(.96,.962,.94),sheet*.68);
		c+=vec3(1.,.78,.47)*(.32*pow(angle,12.)+.53*pow(angle,133.)+.6*smoothstep(.996,.998,angle));
	}else{
		c+=vec3(.13,.12,.29)*pow(angle,11.)+vec3(.82,.88,1.)*smoothstep(.997,.998,angle);
		c+=smoothstep(.81,.89,texture(cloud,uv*.46).r)*vec3(.18,.1,.24);
	}
	COLOR=c;
}
""")
	motes_program=make_shader("""
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform int zone;
varying float dim;
void vertex(){
	vec3 flake_pos=MODEL_MATRIX[3].xyz;
	float s=flake_pos.x+flake_pos.z*7.;
	float t=TIME*.44;
	float rise=zone==0 ? -2.5 : (zone==2?-8.:.41);
	flake_pos.y=mod(flake_pos.y+t*rise,10.);
	flake_pos.x+=sin(s+t)*.71;
	flake_pos.z+=cos(t*1.7+s)*.43;
	vec3 to_view=(VIEW_MATRIX*vec4(flake_pos,1.)).xyz;
	float z=max(0.,-to_view.z);
	dim=smoothstep(2.,6.,z)*(1.-smoothstep(23.,40.,z));
	vec2 bounds=vec2(.046,.046);
	if(zone==2)bounds=vec2(.017,.175);
	POSITION=PROJECTION_MATRIX*vec4(to_view+vec3(VERTEX.xy*bounds,0.),1.);
}
void fragment(){
	vec2 a=UV*2.-1.;
	ALBEDO=zone==3?vec3(.73,.43,1.):(zone==1||zone==4?vec3(1.,.84,.52):vec3(.86,.94,1.));
	ALPHA=dim*(1.-smoothstep(.14,1.,dot(a,a)))*.61;
}
""")
	art_shader=make_shader("""
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 bot_cloth=vec3(1.0);
void fragment(){
	vec3 c=COLOR.rgb;
	ALBEDO=c.r>c.g*1.9?c:c*bot_cloth;
}
""")
	sentinel_mat=material_for(make_shader("""
shader_type spatial;
render_mode unshaded,cull_disabled;
uniform vec3 bot_cloth=vec3(1.0);
void fragment(){
	vec3 c=COLOR.rgb;
	float l=dot(c,vec3(.3,.6,.1));
	if(c.r>c.g*1.9) c=vec3(.83,.39,.14);
	else c=mix(vec3(.095,.118,.125),vec3(.38,.415,.31),l)*bot_cloth;
	ALBEDO=c;
}
"""))
	view_shader=make_shader("""
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform int quality;
uniform float flash_strength=0.0;
uniform vec2 ads_stock_offset=vec2(0.0);
uniform sampler2D texture_field : filter_linear_mipmap,repeat_enable;
uniform vec3 bounce;
varying vec3 local;
void vertex(){
	local=VERTEX;
	float stock=smoothstep(-.045,.245,VERTEX.z);
	VERTEX.yz-=ads_stock_offset*stock;
}
void fragment(){
	vec3 c=COLOR.rgb;
	if(quality>0){
		vec3 n=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
		vec3 v=normalize(-VERTEX);
		n*=dot(n,v)<0.0?-1.0:1.0;
		vec3 key=normalize(vec3(-.33,.68,.54));
		float light=max(dot(n,key),0.0);
		c=c*(.70+.50*light)+vec3(light*.022);
		if(quality>=2){
			vec2 uv=local.xz+local.y*vec2(.73,1.16);
			float grain=texture(texture_field,uv*18.0).r;
			float brush=texture(texture_field,uv*vec2(6.0,38.0)).r;
			float rim=pow(1.0-max(dot(n,v),0.0),2.0);
			float spec=pow(max(dot(n,normalize(v+key)),0.0),12.0);
			c=c*(.82+.24*grain+.10*brush)+bounce*.085*rim+vec3(.17,.15,.13)*spec;
		}
	}
	ALBEDO=c+vec3(0.30,0.132,0.014)*flash_strength*smoothstep(0.0,0.52,-local.z);
}
""")
	level_shader=make_shader("""
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 haze;
uniform sampler2D surface_field : filter_linear_mipmap,repeat_enable;
uniform int area;
uniform bool details;
uniform bool fine_surface;
varying vec3 world;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}
void fragment(){
	vec3 c=COLOR.rgb;
	float dist=distance(world,CAMERA_POSITION_WORLD);
	if(details){
		vec3 n=normalize(cross(dFdx(world),dFdy(world)));
		vec2 uv=world.xy*.57+vec2(world.z*.54,world.z*.066);
		float worn=texture(surface_field,uv).r-.48;
		float coarse=texture(surface_field,uv*.22).r;
		float bright=smoothstep(.64,.94,max(c.r,max(c.g,c.b)));
		float undulation=(worn*.132+(coarse-.5)*.17);
		if(fine_surface){
			float grain=texture(surface_field,uv*9.0).r-.48;
			float scratches=texture(surface_field,uv*vec2(2.0,15.0)).r-.48;
			undulation+=(grain*.28+scratches*.17)*(1.0-smoothstep(12.0,42.0,dist));
		}
		float bottom=smoothstep(.0,.73+coarse*.2,world.y);
		c=c*(.64+.36*bottom+undulation);
		float spec=pow(abs(dot(normalize(CAMERA_POSITION_WORLD-world),n)),7.);
		c+=vec3(.032,.045,.053)*spec*(1.-bright);
		vec3 sun=normalize(vec3(-.54,.57,-.84));
		float sunwash=max(0.,dot(normalize(world-CAMERA_POSITION_WORLD),sun));
		if(area!=3){
			c+=vec3(.23,.15,.058)*pow(sunwash,8.)*smoothstep(3.,35.,dist);
			c+=vec3(.061,.056,.051)*abs(n.y);
		}else{
			c+=mix(vec3(.035,.01,.068),vec3(.0,.069,.084),smoothstep(-13.,13.,world.x))*(1.-bright);
			c+=.15*bright*c;
		}
	}
	ALBEDO=mix(c,haze,smoothstep(14.,84.,dist)*.55);
}
""")
	floor_shader=make_shader("""
shader_type spatial;
render_mode unshaded;
uniform vec3 tint;
uniform vec3 ink;
uniform vec3 foot;
uniform vec4 limits=vec4(0.,-17.,22.,28.5);
uniform float height_scale=1.;
uniform int sector;
uniform bool cover;
uniform bool divider;
uniform bool depot;
uniform bool hills=false;
varying vec3 relief;
uniform sampler2D occlusion : filter_linear, repeat_disable;
uniform bool polish;
uniform sampler2D grain : filter_linear_mipmap,repeat_enable;
varying vec2 p;
float stripe(float x,float width){
	float aa=max(fwidth(x),0.001);
	return 1.0-smoothstep(width,width+aa,abs(x));
}
void vertex(){
	p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xz;
	relief=NORMAL;
}
void fragment(){
	vec2 u=p+vec2(0.,5.);
	vec2 tile=floor(u*0.333333);
	float variation=fract(0.193*tile.x+tile.y*0.45);
	vec2 g=abs(fract(u/3.0+0.5)-0.5)*3.0;
	vec2 aa=max(fwidth(u),vec2(0.002));
	vec2 edge=1.0-smoothstep(vec2(0.006),aa+0.006,g);
	vec2 gap=limits.zw-abs(p-limits.xy);
	float border=min(gap.x,gap.y);
	float shade=0.72+0.065*variation+0.15*smoothstep(0.,3.,border);
	shade-=max(edge.x,edge.y)*0.14;
	shade-=0.21*(1.0-smoothstep(0.0,0.85,border));
	if(sector==4){
		vec2 beam=abs(fract((u+vec2(2.92,1.62))/3.75+0.5)-0.5);
		shade-=0.19*(1.0-smoothstep(0.01,0.037,min(beam.x,beam.y)));
	}
	if(sector==3){
		shade+=0.2*max(0.,cos(u.x*2.2))*smoothstep(3.,14.,abs(u.y));
	}
	if(cover)shade-=0.38*(1.-smoothstep(0.,0.38,max(abs(p.x-0.8)-2.0,abs(p.y+7.7)-1.06)));
	if(divider)shade-=0.28*(1.-smoothstep(0.,0.2,abs(p.y+0.5)-0.29));
	vec2 delta=p-foot.xz;
	shade-=0.45*(1.-smoothstep(0.,0.67,length(delta)))*foot.y;
	shade-=0.22*(1.-smoothstep(0.,0.4,length((delta-vec2(.42,-.21))*vec2(.6,1.))))*foot.y;
	if(depot && polish){
		vec2 dir=vec2(.66,-.43)*height_scale;
		float proj=clamp(dot(delta,dir)/dot(dir,dir),.02,1.1);
		float width=.16+.10*proj;
		float penumbra=.085+.09*proj;
		float hull=1.-smoothstep(width-penumbra,width+penumbra,length(delta-dir*proj));
		float helmet=1.-smoothstep(.10,.33,length(delta-dir*1.52));
		shade*=1.-.33*max(hull,helmet);
	}
	float mark=stripe(abs(u.x)-11.68,.022)*step(abs(u.y),11.68);
	mark+=stripe(abs(u.y)-11.68,.022)*step(abs(u.x),11.68);
	vec3 c=tint*shade;
	if(depot){
		float occ=texture(occlusion,(p+vec2(24.,46.))/vec2(48.,60.)).r;
		c*=vec3(1.)-vec3(.94,.83,.73)*occ;
		float path=stripe(abs(p.x)-16.86,.046)*step(-35.,p.y)*step(p.y,4.);
		float stopline=stripe(p.y+35.0,.045)*step(abs(p.x),17.);
		c=mix(c,vec3(.97,.69,.26),.65*max(path,stopline));
		float pulse=exp(-.55*abs(p.y+37.8))*pow(max(cos(p.x*.83776),0.),6.);
		c+=pulse*ink*.35;
	}
	if(polish){
		float grit=texture(grain,p*.69).r;
		float erosion=texture(grain,p*.175).r;
		float macro=texture(grain,p*.043).r;
		c*=.76+.14*grit+.22*erosion+.126*macro;
		float scuff=smoothstep(.64,.83,grit*erosion+.12)*smoothstep(.55,.87,macro+.23);
		c+=scuff*.064;
		if(sector==0) c+=vec3(.14,.18,.19)*smoothstep(.56,.8,macro*.75+erosion*.25);
		if(sector==1) c+=vec3(.17,.13,.072)*smoothstep(.54,.81,macro*.65+grit*.35);
		if(sector==2) c+=vec3(.088,.121,.126)*smoothstep(.49,.71,erosion*.45+macro*.55);
		float seam=1.-smoothstep(.04,.06+aa.x,min(g.x,g.y));
		c+=seam*.024;
		if(sector==3){
			float ripple=.19*grit+.4*erosion+.12*sin(5.2*p.y+.4*p.x);
			float s=p.x+ripple+0.11*p.y;
			float wet=pow(abs(sin(.51*s)),18.)*(.34+.18*cos(9.5*p.y));
			c+=wet*erosion*2.2*mix(vec3(.21,.56,.64),vec3(.65,.16,.52),smoothstep(-7.,7.,s));
		}
	}
	if(hills){
		vec3 n=normalize(relief);
		float slope=smoothstep(.015,.18,1.-n.y);
		c=mix(c,vec3(.49,.38,.27),slope*.42);
		c*=.48+.78*max(0.,dot(n,normalize(vec3(-.52,.78,.4))));
		// Paint on the actual triangles. Fade the perimeter into the berm.
		c=mix(c,ink,.58*stripe(border-.40,.04));
		c=mix(c,vec3(.23,.26,.19),.66*(1.-smoothstep(-18.,0.,border)));
	}else{
		c=mix(c,ink,0.57*clamp(mark,0.,1.));
	}
	ALBEDO=c;
}
""")
func material_for(sh):
	var mat=ShaderMaterial.new()
	mat.shader=sh
	return mat
func art(parent,key,mat=null):
	if not art_cache.has(key):
		var f=FileAccess.open("res://art/"+key+".afm",FileAccess.READ)
		assert(f!=null,key)
		var count=f.get_32()
		var index_count=f.get_32()
		assert(count<500000 and index_count<1500000)
		var data=[]
		data.resize(Mesh.ARRAY_MAX)
		var v=var_to_bytes(PackedVector3Array())
		v.encode_u32(4,count)
		v.append_array(f.get_buffer(count*12))
		data[Mesh.ARRAY_VERTEX]=bytes_to_var(v)
		var c=var_to_bytes(PackedColorArray())
		c.encode_u32(4,count)
		c.append_array(f.get_buffer(count*16))
		data[Mesh.ARRAY_COLOR]=bytes_to_var(c)
		data[Mesh.ARRAY_INDEX]=f.get_buffer(index_count*4).to_int32_array()
		var surface=ArrayMesh.new()
		surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		surface.surface_set_material(0,material_for(art_shader))
		art_cache[key]=surface
	var node=MeshInstance3D.new()
	node.mesh=art_cache[key]
	if mat!=null:
		node.material_override=mat
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if parent!=weapon and key not in ["ball","flash"] and mat==null:
		var detailed=ultra.active if parent==arena else enemy_tier()>=2
		if detailed:
			if ultra.active:node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
			node.material_override=ultra.unit if parent!=arena else ultra.geometry
	if enemy_tier()==1 and (key in ["upper","lower"] or key.begins_with("arm") or key.begins_with("leg") or key.begins_with("boot")):
		node.material_override=sentinel_mat
	parent.add_child(node)
	return node
func setup_view():
	var quality=int(opt("Quality"))
	if quality==last_quality:
		return
	last_quality=quality
	get_viewport().scaling_3d_scale=0.70 if quality==0 else 1.0
	get_viewport().msaa_3d=[Viewport.MSAA_DISABLED,Viewport.MSAA_2X,Viewport.MSAA_4X,Viewport.MSAA_8X][quality]
func make_actor():
	var joints=[]
	var model=Node3D.new()
	arena.add_child(model)
	var style=1 if mode==4 else int(opt("Target"))
	if mode==3 or style==0:
		art(model,"ball")
	else:
		var tier=enemy_tier()
		art(model,["bot"+str(style),"sentinel","sentinel","operator"][tier])
		for j in [-1,1]:
			var arm=art(model,"arm"+str(style))
			arm.visible=mode!=4
			arm.position=Vector3(j*0.347,-0.357,0)
			var thigh=art(model,"leg"+str(style))
			thigh.position=Vector3(j*0.135,-0.84,0)
			var shin=art(thigh,"boot"+str(style))
			shin.position=Vector3(0,-0.34,0.025)
			joints.append([arm,thigh,shin])
	model.scale=Vector3.ONE*(1.0 if mode in [3,4] else opt("Size"))
	return [model,joints]

func build():
	if previous_depot_sky_fog!=null:
		cam.environment.fog_sky_affect=previous_depot_sky_fog
		previous_depot_sky_fog=null
	custom=room.layout if online() else ((mission.layout() if mission.active else maps.current) if mode==4 else null)
	terrain=custom.terrain if custom else null
	cam.far=4000.
	var keyset=[int(opt("Scene")),int(opt("Quality")),int(opt("Interface style")),opt("Gun"),visual("Weapons")]
	if mode==3 and prepared_lab==keyset and is_instance_valid(bot) and bot.is_inside_tree():
		# Re-arm the same lab. Keep terrain, materials, laser beams and sky alive.
		arena.visible=true
		cam.rotation=Vector3.ZERO
		cam.position=Vector3(0,1.65,2)
		bot.visible=false
		gear.restart_lab()
		fx_age=1.
		hit_mark=0.
		previous_position=cam.position
		pose_weapon(0.)
		return
	prepared_lab=keyset if mode==3 else []
	entrance=null
	respawn_time=0.
	casings=null
	wipe(arena)
	bot_uniform_cache.clear()
	gear.park_visuals()
	wipe(weapon)
	arena.visible=true
	setup_view()
	current_map=custom.theme if custom else (room.scene if online() else int(opt("Scene")))
	var sky=cam.environment.sky if cam.environment.sky else Sky.new()
	var top=Color(SKY_TOP[current_map])
	var edge=Color(HORIZON[current_map])
	var field=material_for(sky_program)
	field.set_shader_parameter("top_color",Vector3(top.r,top.g,top.b))
	field.set_shader_parameter("rim_color",Vector3(edge.r,edge.g,edge.b))
	field.set_shader_parameter("cloud",grain_map)
	field.set_shader_parameter("night",current_map==3)
	sky.sky_material=field
	cam.environment.background_mode=Environment.BG_SKY
	cam.environment.sky=sky
	ultra.configure()
	course=null
	squad=null
	var mapmat=material_for(level_shader)
	var h=Color(HORIZON[current_map])
	mapmat.set_shader_parameter("haze",Vector3(h.r,h.g,h.b))
	mapmat.set_shader_parameter("surface_field",grain_map)
	mapmat.set_shader_parameter("area",current_map)
	mapmat.set_shader_parameter("details",opt("Quality")>0)
	mapmat.set_shader_parameter("fine_surface",opt("Quality")==2)
	if custom:
		if custom.get_meta("depot_east",false):previous_depot_sky_fog=cam.environment.fog_sky_affect
		custom.build(self)
	if opt("Atmosphere") and opt("Quality")>0 and mode!=3 and (not custom or custom.weather>=0):
		var cloud=MultiMeshInstance3D.new()
		var flakes=MultiMesh.new()
		flakes.transform_format=MultiMesh.TRANSFORM_3D
		flakes.mesh=QuadMesh.new()
		flakes.instance_count=630 if ultra.active else (490 if opt("Quality")==2 else 220)
		var rand=RandomNumberGenerator.new()
		var area=custom.bounds if custom else Rect2(-19,-37,38,42)
		rand.seed=2003
		for j in flakes.instance_count:
			flakes.set_instance_transform(j,Transform3D(Basis.IDENTITY,Vector3(rand.randf_range(area.position.x,area.end.x),rand.randf_range(0,10),rand.randf_range(area.position.y,area.end.y))))
		cloud.multimesh=flakes
		cloud.custom_aabb=AABB(Vector3(area.position.x-2,-1,area.position.y-2),Vector3(area.size.x+4,14,area.size.y+4))
		cloud.material_override=material_for(motes_program)
		cloud.material_override.set_shader_parameter("zone",custom.weather if custom else current_map)
		arena.add_child(cloud)
	if not custom and ultra.active:
		ultra.build()
	elif not custom:
		var landscape=art(arena,"map"+str(current_map),mapmat)
		landscape.scale=Vector3(1.5,1.24,1.9)
		landscape.position=Vector3(0,-.055,-7.5)
	var hills=terrain!=null and terrain.heightfield!=null
	floor_mat=ultra.terrain if ultra.active and not hills else material_for(floor_shader)
	if custom and custom.get_meta("depot_east",false) and opt("Quality")==2:
		if not depot_floor_program:
			depot_floor_program=make_shader(floor_shader.code.replace("render_mode unshaded;", "render_mode diffuse_burley;"))
		floor_mat=material_for(depot_floor_program)
	if hills:floor_mat.set_shader_parameter("hills",true)
	var c=Color(custom.doc.get("ground","#687781")) if custom else Color(CONCRETE[current_map])
	floor_mat.set_shader_parameter("tint",Vector3(c.r,c.g,c.b))
	floor_mat.set_shader_parameter("grain",grain_map)
	floor_mat.set_shader_parameter("ink",Vector3(accent.r,accent.g,accent.b))
	floor_mat.set_shader_parameter("sector",current_map)
	floor_mat.set_shader_parameter("divider",not free_zone())
	floor_mat.set_shader_parameter("cover",mode==2 and not free_zone())
	floor_mat.set_shader_parameter("polish",opt("Quality")!=0)
	floor_mat.set_shader_parameter("depot",mode==4 and not custom)
	if custom and (not ultra.active or hills):
		var mid=custom.bounds.get_center()
		floor_mat.set_shader_parameter("limits",Vector4(mid.x,mid.y,custom.bounds.size.x*.5,custom.bounds.size.y*.5))
	if mode==4 and not custom:
		if not shade_cache.has(current_map):
			var pixels=FileAccess.get_file_as_bytes("res://art/shade%d.bin"%current_map)
			shade_cache[current_map]=ImageTexture.create_from_image(Image.create_from_data(768,768,false,Image.FORMAT_R8,pixels))
		floor_mat.set_shader_parameter("occlusion",shade_cache[current_map])
		if not ultra.active:art(arena,"depot%d"%current_map,mapmat)
	if hills:
		terrain.build_ground(arena,floor_mat)
	else:
		var floor_obj=MeshInstance3D.new()
		floor_obj.mesh=PlaneMesh.new()
		floor_obj.mesh.size=Vector2(290,290) if ultra.active else Vector2(46,59)
		floor_obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		floor_obj.position=Vector3(0,0,-17)
		if custom:
			floor_obj.mesh.size=custom.bounds.size
			floor_obj.position=custom.floor_box().get_center()+Vector3.UP*.2
		floor_obj.material_override=floor_mat
		arena.add_child(floor_obj)
	if not free_zone():
		if ultra.active:art(arena,"lowwall")
		else:art(arena,"divider").scale.x=1.5
		if mode==2:
			art(arena,"shutter")
			sign3d("02",Vector3(0,2.87,-6.64),110)
			sign3d("P E E K    /    H A L L",Vector3(0,2.16,-6.64),20)
	var model=make_actor()
	bot=model[0]
	actor_joints=model[1]
	target_visual=null
	if mode!=4 and not actor_joints.is_empty() and visual("Models"):
		target_visual=VisualAssets.character(visual("GLB skin"))
		if target_visual:
			for legacy in bot.get_children():
				if legacy is Node3D:legacy.visible=false
			bot.add_child(target_visual)
			target_visual.position.y=-1.60
			var sks=target_visual.find_children("*","Skeleton3D",true,false)
			if not sks.is_empty():
				var anim=AnimationPlayer.new()
				target_visual.add_child(anim)
				anim.add_animation_library("",VisualAssets.clips(target_visual.get_path_to(sks[0])))
				if anim.has_animation("idle"):anim.play("idle")
				target_visual.set_meta("motion_player",anim)
				if target_visual.find_child("SWAT_Body",true,false):
					target_visual.set_meta("hit_skeleton",sks[0])
	if mode==4:
		course=DuelCourse.new(self)
	cam.keep_aspect=Camera3D.KEEP_WIDTH
	cam.fov=hip_fov()
	spawn_player()
	cam.near=0.013
	cam.cull_mask &= ~(1<<16)
	weapon.visible=opt("Gun")
	weapon_mat=ultra.gun_material() if ultra.active else material_for(view_shader)
	if not ultra.active:weapon_mat.set_shader_parameter("quality",opt("Quality"))
	weapon_mat.set_shader_parameter("texture_field",grain_map)
	weapon_mat.set_shader_parameter("bounce",Vector3(h.r,h.g,h.b))
	gear.configure_arms(Vector3(h.r,h.g,h.b))
	gear.fresh()
	ads=0
	fx_age=1
	pace=0
	sway=0
	stride=0
	run_axis=0.
	run_blend=0.
	hit_mark=0
	previous_position=cam.position
	pose_weapon(0.0)
const COVER=AABB(Vector3(-0.53,0,0.4),Vector3(1.06,2.05,0.22))
var base_pos=Vector3.ZERO
var jump_y=0.0
var vy=0.0
var crouch=0.0
var landing_load=0.
var lean=Vector2.ZERO
var seen=-1
var waiting=0.0
var late=0
var message=""
# Warm the actual first-person render path (not only an isolated viewport)
# once per map/quality combination. No frame is presented until loading ends.
func warm_round_view():
	if terrain:prepare_climb_arms()
	if testing or DisplayServer.get_name()=="headless" or not visual("Weapons") or not opt("Gun") or gear.pulse():return
	var key=str([current_map,opt("Quality"),visual("Models"),visual("Weapons"),ultra.active,mode])
	if view_warm_keys.has(key):return
	var original=active_weapon
	for id in gear.CAP.size():
		gear.equip(id)
		pose_weapon(0.)
		RenderingServer.force_draw(false)
		RenderingServer.force_draw(false)
	gear.equip(original)
	pose_weapon(0.)
	view_warm_keys[key]=true

func warm_field_render(session):
	var camera_transform=cam.global_transform
	var selected=active_weapon
	var original_parts=gear.parts
	var old_zoom=zoomed
	var old_fx=fx_age
	var stamp=Time.get_ticks_usec()
	for i in range(4):
		if room.game!=session:return
		cam.rotation.y=camera_transform.basis.get_euler().y+i*PI*.5
		pose_weapon(0.)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
	if room.game!=session:return
	cam.global_transform=camera_transform
	for id in gear.CAP.size():
		gear.equip(id,gear.Attachments.selected(cfg,id))
		fx_age=.01
		pose_weapon(0.)
		burst.show()
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		if room.game!=session:return
	for optic in range(1,gear.Attachments.OPTICS.size()):
		gear.equip(selected,Vector3i(optic,3,1))
		zoomed=true
		pose_weapon(.5)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		if room.game!=session:return
	gear.equip(selected,original_parts)
	zoomed=old_zoom
	fx_age=old_fx
	pose_weapon(0.)
	await warm_hit_effects(session)
	if room.game==session:print("FIELD_WARM_RENDER_MS ",(Time.get_ticks_usec()-stamp)/1000.)


func warm_hit_effects(session=null):
	if DisplayServer.get_name()=="headless":return
	var ragdoll=afm_physics
	if is_instance_valid(ragdoll):ragdoll.warm_draw(cam,course)
	var pool=null
	var point=cam.global_position-cam.global_basis.z*1.1
	# Compile the actual projectile and impact materials behind the loading screen.
	# Temporary instances leave the shot ring, hit events and RNG untouched.
	var previews:Array[MeshInstance3D]=[]
	# Solo missions also have room.game. Their first enemy shot needs the
	# same tracer and custom impact shader as an offline duel.
	if bullets and bullets.visuals and (not online() or not (testing and OS.get_cmdline_user_args().has("--skip-shot-warm"))):
		var fx=bullets.visuals
		for model in [fx.traces[0].beam,fx.traces[0].tip,fx.marks[0][0]]:
			var preview=MeshInstance3D.new()
			preview.mesh=model.mesh
			preview.material_override=model.material_override
			preview.cast_shadow=model.cast_shadow
			arena.add_child(preview)
			var scale_factor=[.025,2.,1.][previews.size()]
			preview.global_transform=Transform3D(cam.global_basis.scaled(Vector3.ONE*scale_factor),point+cam.global_basis.x*(previews.size()-1)*.12)
			previews.append(preview)
	if shared_combat_path():
		pool=ensure_effects()
		pool.warm_offline(point,cam.global_basis,squad.units if squad else [])
	if session and room.coop and session.forest and not session.forest.trees.branches.is_empty():
		session.forest.trees.effect(0,point,false)
	# Keep the loading screen over the main viewport while actual instances draw.
	for i in 3:
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		if i==0:
			for preview in previews:
				if is_instance_valid(preview):preview.queue_free()
		if ragdoll!=afm_physics or (session and room.game!=session):return
	if is_instance_valid(ragdoll):ragdoll.finish_warm()
	if is_instance_valid(pool) and pool==effects_pool:pool.finish_offline_warm()
	if session and room.coop and session.forest:session.forest.trees.tick(2.,session.elapsed)

func start(m,staged=false):
	room.chat.cancel()
	close_quick()
	pause_game.reset()
	if not pause_game.restarting:round_settings.clear()
	pause_game.restarting=false
	death_view.stop(self)
	bullets=preload("res://projectiles.gd").new()
	if review:review.active=false
	if m==4 and not online() and not mission.active and maps.current and maps.current.opposing_gates().is_empty():
		show_hint("Duel cần cửa ở biên đối diện, cách ít nhất 6–12 m về phía trước. Kiểm tra player và gates.")
		return
	reset_motion()
	commit_numbers()
	mode=m
	locked.clear()
	actions.clear()
	zoomed=false
	time_live=0
	base_pos=Vector3(0,0,2)
	move_speed=0.
	jump_y=0
	vy=0
	crouch=0
	lean=Vector2.ZERO
	late=0
	waiting=0
	seen=-1
	wipe(ui)
	setup_interface_style()
	last_menu_page=-1
	var loading_game=room.game if staged else null
	build()
	afm_physics=null
	if mode==4:
		afm_physics=preload("res://afm_ragdoll.gd").new()
		arena.add_child(afm_physics)
		afm_physics.setup(self)
	if staged:
		room.loading_text.text="Đang chuẩn bị nhân vật và hiệu ứng…"
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		if room.game!=loading_game:return
	warm_round_view()
	sens=opt("Sensitivity")
	clock=opt("Seconds")
	if motion.locked_center():motion.anchor()
	if m==3:
		sens=lab.current[0]
		clock=lab.seconds
	elapsed=-2.0
	hits=0
	shots=0
	reaction=0
	tracked=0
	difficulty=1
	if m!=3 and opt("Adaptive"):
		for row in history:
			if row[0]==MODES[m]:
				difficulty=1.15 if row[1]>=90 else (0.85 if row[1]<60 else 1.0)
				break
		if m==0 and opt("Target")==0:
			bot.scale/=difficulty
	kick=0
	cooldown=0
	playing=true
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	field_hud=preload("res://field_hud.gd").new()
	field_hud.setup(self)
	hud=label("",434,17,14)
	hud.visible=m==3
	hud.size.x=412
	hud.clip_text=true
	hud.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	cue=label("",568,226,30)
	if m==4 and not online():
		cue.position=Vector2(390,155)
		cue.size=Vector2(500,45)
		cue.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		cue.add_theme_constant_override("outline_size",5)
		cue.add_theme_color_override("font_outline_color",BG)
	if mode!=3:
		casings=Travel.Casings.new(arena,terrain)
		bullets.setup_visuals(self)
	gear.hud()
	radio.noise_hud()
	if m==3:lab.hud()
	else:radio.fixture()
	if combat() and not online():course.fight.hud()
	bearing=label("",554,93,22,INK)
	bearing.add_theme_constant_override("outline_size",4)
	bearing.add_theme_color_override("font_outline_color",BG)
	bearing.size=Vector2(172,34)
	bearing.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	reticle=Control.new()
	reticle.z_index=-1
	ui.add_child(reticle)
	hud.z_index=3
	cue.z_index=3
	bearing.z_index=3
	if m in [1,3]:
		cue.position=Vector2(440,189)
		cue.size=Vector2(400,47)
		cue.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		cue.add_theme_constant_override("outline_size",4)
		cue.add_theme_color_override("font_outline_color",BG)
	reticle.position=Vector2(640,360)
	reticle.draw.connect(draw_cross)
	if online():
		room.game.mount()
		if shared_combat_path():prepare_fitted_treatment()
		return
	if m==4:prepare_fitted_treatment()
	spawn()
	previous_bot=bot.position
	pose_bot(0.0)
	if m!=3:
		enter_round()
	if m==4 and review and squad and not mission.active:review.begin()
	if m==4 and not testing and DisplayServer.get_name()!="headless":
		room.show_loading("Đang chuẩn bị hiệu ứng trúng đạn…")
		await warm_hit_effects()
		room.hide_loading()

func draw_cross():
	if hit_mark>0:
		for i in 4:
			var arm=Vector2.RIGHT.rotated(PI*0.25+i*PI*0.5)
			reticle.draw_line(arm*9,arm*17,BG,4,true)
			reticle.draw_line(arm*9,arm*17,Color.WHITE,2,true)
	if gear.pulse() and gear.lock:
		reticle.draw_arc(Vector2.ZERO,13.,0.,TAU,32,Color("53ffd1"),2,true)
	if ads>=0.9 and opt("Gun") and not gear.pulse() and mode!=3:
		if gear.parts.x in [1,6]:reticle.draw_circle(Vector2.ZERO,1.4,Color(1.,.23,.18,.75))
		return
	if ads>=0.9 and (gear.pulse() or mode==3):
		if gear.embedded_sights() and opt("Gun"):return
		reticle.draw_circle(Vector2.ZERO,3.2,Color("ff4343"))
		if last_scope==4:
			reticle.draw_arc(Vector2.ZERO,19.,0.,TAU,60,Color("ff5537"),1.7,true)
			for aim in [Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP]:
				reticle.draw_line(aim*19,aim*26,Color("ff5537"),2.)
		if last_scope in [2,3,5]:
			reticle.draw_arc(Vector2.ZERO,690,0,TAU,144,Color(0.01,0.02,0.03,0.97),815)
			reticle.draw_arc(Vector2.ZERO,280,0,TAU,144,BG,8,true)
			reticle.draw_arc(Vector2.ZERO,273,0,TAU,144,Color("456270"),2,true)
			for j in 13:
				reticle.draw_arc(Vector2.ZERO,270-j*2,0,TAU,140,Color(.014,.025,.039,.26*pow(1.-j/13.,2)),2.2,true)
			if last_scope==5:
				for dir in [-1,1]:
					for j in range(1,9):
						var y=24.*j
						reticle.draw_line(Vector2(dir*5,y),Vector2(dir*(6+j*8),y),Color(.02,.02,.02,.81),1.0)
						reticle.draw_circle(Vector2(dir*(10+j*8),y),1.7,Color(.04,.04,.04,.75))
			if last_scope==2:reticle.draw_arc(Vector2.ZERO,58.,-PI*.89,-PI*.11,48,Color("e3341a"),3.,true)
			for v in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
				reticle.draw_line(v*10,v*282,BG,1.3,true)
				reticle.draw_line(v*224,v*280,BG,5)
				for i in range(1,7):
					var p=v*i*31
					var t=v.orthogonal()*(8 if i%2==0 else 4)
					reticle.draw_line(p-t,p+t,BG,1.5,true)
		return
	for v in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		reticle.draw_line(v*3,v*(3+opt("Crosshair")),BG,4)
		reticle.draw_line(v*3,v*(3+opt("Crosshair")),accent,2)
func shoot_fx():
	if combat() and not online():course.fight.player.mark_combat()
	gear.inspect_left=0.
	radio.shot(active_weapon)
	fx_age=0.0
	fx_seed+=1
	burst.rotation.z=fx_seed*2.166
func pose_weapon(dt):
	if hit_mark>0:
		hit_mark-=dt
		if hit_mark<=0:
			reticle.queue_redraw()
	var old=ads
	var barrel=gear.parts.y
	var ads_time=[0.135,0.146,0.175,0.202,0.232,.19][active_weapon]*gear.Attachments.ADS_TIME[barrel]
	ads=move_toward(ads,1.0 if zoomed else 0.0,dt/ads_time)
	var ease=ads*ads*(3.0-2.0*ads)
	var power=lerpf(1.0,magnification(),ease)
	var hfov=tan(deg_to_rad(hip_fov())*0.5)
	if old!=ads or dt==0:
		cam.fov=rad_to_deg(2.0*atan(hfov/power))
		if dt>0 and is_instance_valid(reticle):
			reticle.queue_redraw()
	var delta=cam.position.distance_to(previous_position)
	previous_position=cam.position
	pace+=min(delta,0.14)*2.36
	sway=move_toward(sway,min(1.0,delta/max(0.001,dt)*0.25),dt*6.0)
	var move=(1.0-ease) if opt("Motion") and mode!=3 else 0.0
	var clock_fx=Time.get_ticks_msec()*0.001
	var breathing=(0.0022*sin(clock_fx*2.6)+0.006*sin(pace*2.0)*sway)*move
	var travel=0.009*sin(pace)*sway*move
	if combat() and course.fight.player.limp():
		breathing-=.033*maxf(0.,sin(pace))*sway*move
		travel+=.012*cos(pace)*sway*move
	if fair():
		travel*=.46
		breathing*=.56
		if sprinting:
			travel+=.029*sin(run_phase)*move
			breathing+=.022*sin(run_phase*2.)*move
	var a=fx_age
	fx_age+=dt
	var amp=[0.9,0.52,0.79,1.17,1.36,1.75][active_weapon]*gear.Attachments.RECOIL[barrel]
	var recoil=amp*minf(1.0,(a+0.005)*90.0)*exp(-17.0*a)*cos(a*23.0)
	var macro=WEAPON_VIEW_SCALE
	var ratio=hfov/1.257
	var back=[-0.495,-0.59,-0.617,-0.66,-0.69,-.62][active_weapon]
	var pose=Vector3(0.258+travel,-0.213+breathing,back)
	if active_weapon==0:
		pose=Vector3(0.174+travel,-0.17+breathing,back)
	var iron_pitch=0.
	var ads_pose=Vector3(0,-AIM_HEIGHT[last_scope],-0.39)
	var scoped=gear.parts.x in [2,3,4,5]
	if not gear.pulse() and mode!=3:
		if scoped:
			var rear=gear.Attachments.scope_rear_z(active_weapon,gear.parts.x)+gear.Attachments.SCOPE_GLASS_OFFSET
			ads_pose=Vector3(0,-gear.Attachments.SCOPE_HEIGHT,-gear.SCOPE_EYE_RELIEF/macro-rear)
		elif gear.parts.x in [1,6]:
			ads_pose=Vector3(0,-(.024+.63*gear.Attachments.RED_DOT_HEIGHT if gear.parts.x==6 else gear.Attachments.RED_DOT_HEIGHT),gear.REFLEX_ADS_DEPTH[active_weapon])
		else:
			ads_pose=Vector3(0,-.092,gear.IRON_ADS_DEPTH[active_weapon])
			var lift=.024 if active_weapon==0 else .043
			var front=[.25,.35,.35,.35,.35,.745][active_weapon]
			ads_pose.y-=lift
			iron_pitch=atan2(lift,front)
	if gear.embedded_sights():
		var line=gear.visual_weapon.iron_pose(Vector3(ratio,ratio,1))
		gear.visual_weapon.set_ads_view(ads>=.9)
		iron_pitch=line.rotation.x
		ads_pose=line.origin
	pose=pose.lerp(ads_pose,ease)
	pose.y-=sin(ads*PI)*0.016
	if scoped:
		pose.x+=.045*sin(ads*PI)
		pose.y-=.025*sin(ads*PI)
	pose.z+=recoil*lerpf(.056,.017,ease) if scoped else recoil*.056
	weapon.position=pose*Vector3(ratio,ratio,1)*macro
	weapon.scale=Vector3(ratio,ratio,1)*macro
	weapon.rotation=Vector3(iron_pitch*ease+(0.049*(1-ease)+recoil*0.094*(1-0.66*ease))*ratio,0.18*(1.0-ease)*ratio,-0.032*(1.0-ease)-0.083*sin(ads*PI)+0.023*recoil)
	var view_prone=Prone.from_depth(crouch) if online() else prone.weight
	if view_prone>.02 and ease<1.:
		var crawl_load=view_prone*(1.-ease)
		var crawl_phase=pace*2.
		weapon.position+=Vector3(-.079,-.075+.012*sin(crawl_phase)*sway,.031)*crawl_load
		weapon.rotation.z+=(-.39+.042*cos(crawl_phase)*sway)*crawl_load
	if sprinting and fair():
		weapon.rotation.z+=.057*sin(run_phase)*move
		weapon.rotation.x+=.029*sin(run_phase*2.)*move
	weapon.visible=opt("Gun") and (last_scope not in [2,3,5] or ads<0.90)
	moving_part.position.z=0.052*sin(min(1.0,a/0.083)*PI)
	hands.position.z=-recoil*0.005
	burst.visible=opt("Flash") and a<0.034 and ease<0.75
	burst.scale=Vector3.ONE*max(0.05,(1.0-a/0.034))*amp*gear.Attachments.FLASH[barrel]
	if a<0.1 or fire_light!=0.0:
		fire_light=max(0.0,1.0-a/0.058)*gear.Attachments.FLASH[barrel] if opt("Flash") else 0.0
		weapon_mat.set_shader_parameter("flash_strength",fire_light)
		gear.arm_material.set_shader_parameter("flash_strength",fire_light)
	gear.pose_receiver(ads,fire_light)
	gear.animate()
	gear.pose_inspection(dt)
	if not online():
		if combat():course.fight.pose_player(null,dt)
		else:stop_dressing_view(dt)
	if blade.active() and (not combat() or not course.fight.player.busy()):
		weapon.visible=false
		blade.show_on(cam,true)
		blade.model.visible=opt("Gun")
	elif is_instance_valid(blade.model):blade.model.visible=false
	if climb_weight>0.:
		var held_model=blade.model if blade.active() and is_instance_valid(blade.model) else weapon
		held_model.position+=Vector3(.035,-.16,.08)*climb_weight
		held_model.rotation+=Vector3(-.46,.13,.28)*climb_weight
		hands.position.z-=.075*climb_weight
	gear.update_arms()
	gear.fitted_optics(0. if blade.active() or climb_weight>0. else ads)
	if not online():
		var active=show_climb_arms(climb.pose_data() if climb else PackedFloat32Array(),base_pos+Vector3.UP*jump_y,true)
		if active:reticle.hide()
		elif is_instance_valid(reticle) and not reticle.visible:reticle.show()
func pose_bot(dt):
	if mode==4:
		if not squad:return
		for unit in squad.units:unit.animate(dt)
		return
	var b=bot.position
	var travel=b-previous_bot
	previous_bot=b
	floor_mat.set_shader_parameter("foot",Vector3(b.x,1.0 if bot.visible and not actor_joints.is_empty() else 0.0,b.z))
	if actor_joints.is_empty() or not bot.visible:
		return
	if not free_zone():
		bot.rotation.y=atan2(cam.position.x-b.x,cam.position.z-b.z)
	var step_size=min(0.13,Vector2(travel.x,travel.z).length())
	var speed=min(1.0,step_size/max(dt,0.0001)*0.4)
	stride+=step_size*3.65
	run_blend=move_toward(run_blend,speed,dt*(8. if speed>run_blend else 5.5))
	var side_speed=travel.dot(bot.global_basis.x)/maxf(.001,dt)
	run_axis=move_toward(run_axis,clampf(side_speed/3.,-1.,1.),dt*6.2)
	var gait=sin(stride)*run_blend
	if is_instance_valid(target_visual) and target_visual.has_meta("motion_player"):
		var anim=target_visual.get_meta("motion_player")
		var key="walk0" if run_blend>.12 else "idle"
		if anim.has_animation(key) and anim.current_animation!=key:anim.play(key,.12)
	if motion.locked_center():
		for i in 2:
			var j=actor_joints[i]
			var s=-1. if i==0 else 1.
			j[0].rotation=Vector3(-.33,.0,s*(.67+.09*sin(age*2.9)))
			j[1].rotation=Vector3(-.46+.1*s*sin(age*3.7),.0,s*.21)
			j[2].rotation.x=.78+.14*s*sin(3.7*age)
		bot.rotation.z=lerp_angle(bot.rotation.z,-motion.velocity*.16,minf(dt*6.,1.))
		return
	for i in 2:
		var arm=actor_joints[i][0]
		var thigh=actor_joints[i][1]
		var calf=actor_joints[i][2]
		var dir=1 if i==0 else -1
		var step=gait*dir
		var lag=sin(stride-.51)*run_blend*dir
		arm.rotation.x=-.29-.37*lag
		arm.rotation.z=-dir*.146-.13*lag*run_axis
		thigh.rotation.z=-dir*.102+step*.44*run_axis
		thigh.rotation.x=-.14+step*.22
		calf.rotation.x=.17+maxf(0.,-step)*.82
	bot.rotation.z=-run_axis*.105+.038*gait
	bot.rotation.x=.09*run_blend
	if mode==2 and opt("Target")!=0:
		bot.position.y=1.60*opt("Size")-.059*run_blend*(.77+.65*cos(2.*stride))
func sign3d(t,p,sz):
	var l=Label3D.new()
	l.text=t
	l.font_size=sz
	l.pixel_size=0.01
	l.outline_size=0
	l.position=p
	l.modulate=accent
	arena.add_child(l)
func spawn():
	bot.visible=true
	if mode==3:
		lab.target()
		return
	if mode==4:
		squad=preload("res://squad.gd").new(self)
		squad.begin()
		return
	if training and training.drill!="":
		training.place()
		return
	age=0
	visible_age=0
	side=[-1,1].pick_random()
	delay=randf_range(0.35,1.45)
	var y=randf_range(1.1,3.4) if mode==3 or opt("Target")==0 else 1.6*opt("Size")
	bot.position=Vector3(randf_range(-5,5)*difficulty,y,-9)
	if mode==0:
		bot.position.z=-randf_range(9.,27.)
		bot.position.x=randf_range(-1.,1.)*min(14.,-bot.position.z*.68)*difficulty
	if mode in [1,2]:
		motion.reset()
		return
	if free_zone():
		for attempt in 40:
			ring_phase=randf_range(-PI,PI)
			bot.position=Vector3(sin(ring_phase)*16,bot.position.y,-16+cos(ring_phase)*20)
			if bot.position.distance_to(cam.position)>4 and (mode!=4 or cam.is_position_in_frustum(bot.position)):
				break
		bot.rotation.y=atan2(cam.position.x-bot.position.x,cam.position.z-bot.position.z)
		return
	for i in 30:
		if not hidden_by_box(bot.position):
			break
		if mode in [2,4]:
			break
		bot.position.x=randf_range(-6.5,6.5)
func surface_contact(a: Vector3,b: Vector3):
	var hitbox=range_wall
	var hit=null if free_zone() else hitbox.intersects_segment(a,b)
	if mode==2 and not free_zone():
		var barrier=AABB(Vector3(-2,0,-7.25),Vector3(4,4,.5))
		var peek_hit=barrier.intersects_segment(a,b if hit==null else hit)
		if peek_hit!=null:
			hit=peek_hit
			hitbox=barrier
	var stop: Vector3=b if hit==null else hit
	if a.y>=0. and stop.y<0.:
		return [a.lerp(stop,a.y/(a.y-stop.y)),Vector3.UP,"ground"]
	if hit==null:return []
	var axis=((stop-hitbox.get_center())/hitbox.size).abs().max_axis_index()
	var normal=Vector3.ZERO
	normal[axis]=signf(stop[axis]-hitbox.get_center()[axis])
	return [stop,normal,"concrete"]

func paint_range_contact(point: Vector3,normal: Vector3,material_tag: String):
	bullets.paint_impact(self,point,normal,material_tag)

func hidden_by_box(p):
	if training and training.drill!="":return training.blocked(p)
	if mode==4:
		return course.blocked(cam.position,p)
	if free_zone():
		return false
	if range_wall.intersects_segment(cam.position,p)!=null:
		return true
	if mode==2 and AABB(Vector3(-2,0,-7.25),Vector3(4,4,0.5)).intersects_segment(cam.position,p)!=null:
		return true
	return false
func practice_hit():
	if active_weapon!=5 or mode==3:return on_target()
	for ray in gear.pattern(-cam.global_basis.z,-1,gear.Attachments.SPREAD[gear.parts.y]):
		if on_target(ray):return true
	return false

func on_target(direction=null):
	if mode==3 and lab.measured:return lab.is_on_target()
	if combat():return course.fight.ray(course,false,cam.position,-cam.global_basis.z)[0]>=0
	if mode==4 and (course.phase==DuelCourse.Phase.DOWN or (course.phase==DuelCourse.Phase.OPEN and course.door_progress<=.62)):
		return false
	if not bot.visible:
		return false
	var origin=cam.position
	var dir=direction if direction!=null else -cam.global_basis.z
	if is_instance_valid(target_visual) and target_visual.has_meta("hit_skeleton"):
		var head_only=mode in [1,3] or opt("Head only")
		var closest=INF
		for part in CombatGeometry.rig_volumes(target_visual.get_meta("hit_skeleton")):
			if head_only and part[0]!=0:continue
			closest=minf(closest,CombatGeometry.capsule(origin,dir,part[1],part[2],part[3]))
		return is_finite(closest) and not hidden_by_box(origin+dir*closest)
	var d=bot.position-origin
	var t=d.dot(dir)
	if t<0:
		return false
	var p=origin+dir*t
	if p.distance_to(bot.position)<=0.24*bot.scale.x and not hidden_by_box(p):
		return true
	if mode==3 or mode==1 or opt("Head only") or (mode!=4 and opt("Target")==0):
		return false
	var hit=AABB(Vector3(-0.31,-0.87,-0.17),Vector3(0.62,0.62,0.34)).intersects_ray(bot.to_local(origin),bot.global_basis.inverse()*dir)
	return hit!=null and not hidden_by_box(bot.to_global(hit))
func ground_y(pos):
	return terrain.ground_y(pos) if terrain else 0.

# base_pos is the support under the player. Keep world height when leaving a ledge.
func terrain_step(goal,dt,low):
	var peak=fall.fall_peak_y
	var state=terrain.advance(base_pos,jump_y,vy,crouch,goal,dt,fall)
	var feet=base_pos+Vector3.UP*jump_y
	var moved=state[0]+Vector3.UP*state[1]
	if not actor_motion(feet,moved,1.65-state[3]).is_equal_approx(moved):
		fall.fall_peak_y=peak
		state=terrain.advance(base_pos,jump_y,vy,crouch,base_pos,dt,fall)
	base_pos=state[0]
	jump_y=state[1]
	vy=state[2]
	crouch=state[3]
	if state[4]:touchdown(low)

func touchdown(low):
	landing_load=.12 if low else .18
	if travel.landed(low) or fall.tier>0:fall.sound(cam,radio,fall.tier)
	if combat() and fall.tier==2:
		var loss=fall.apply(course.fight.player,low,not opt("Damage"))
		if loss>0:
			for unit in squad.units:
				unit.fight.say("Rơi -%d HP"%loss+("" if opt("Damage") else " (miễn)"))
		if course.fight.player.hp<=0:course.fight.fall_death(course,true,fall.distance)

func prepare_climb_arms():
	if not is_instance_valid(climb_arms):
		climb_arms=preload("res://climb_arms.gd").new()
		climb_arms.setup(self)

func show_climb_arms(data,feet: Vector3,active: bool) -> bool:
	if data.is_empty() or not active:
		if is_instance_valid(climb_arms):climb_arms.hide()
		return false
	prepare_climb_arms()
	weapon.hide()
	if is_instance_valid(blade.model):blade.model.hide()
	climb_arms.pose(data,feet)
	return true

func start_climb():
	if not terrain or not custom or online() or gear.busy() or blade.time>0 or vy!=0.:return false
	var look=-cam.global_basis.z
	climb=terrain.try_climb(custom.bounds,base_pos,look,climb_run_up.speed(look) if held(14) else 0.)
	if climb and climb.style and combat():
		var fighter=course.fight.player
		if fighter.arm_disabled(2) or fighter.arm_disabled(3):climb=null
	if not climb:return false
	pending_climb_jump=0.
	climb_run_up.remaining=0.
	locked[PRONE_KEY]=false
	fall=preload("res://fall.gd").new()
	lower_scope()
	lean=Vector2.ZERO
	velocity=Vector3.ZERO
	move_speed=0.
	reticle_offset=Vector2.ZERO
	if cue.text=="Trần thấp":cue.text=""
	sprinting=false
	travel.quiet_jump=false
	radio.foley(cam,"swing",.48)
	return true

func step_climb_jump_buffer(dt: float):
	if pending_climb_jump<=0.:return
	if jump_y>0. or vy!=0. or prone.weight>.02 or travel.remaining>0. or unavailable() or (combat() and course.fight.player.limp()):
		pending_climb_jump=0.
		return
	pending_climb_jump=maxf(0.,pending_climb_jump-dt)
	if held(14) and held(0):
		if start_climb():return
		if pending_climb_jump>0.:return
	travel.quiet_jump=held(5)
	vy=5.6

func step_climb(dt,quiet):
	var previous=climb.elapsed
	var feet=climb.advance(dt)
	var destination=climb.settle(terrain) if climb.progress()>=1. else feet
	if not actor_motion(base_pos+Vector3.UP*jump_y,destination,1.20).is_equal_approx(destination):
		climb.elapsed=previous
		return
	base_pos=climb.support(terrain,feet)
	jump_y=maxf(0.,feet.y-base_pos.y)
	climb_weight=climb.weight()
	crouch=.44*climb_weight
	cam.position=feet+Vector3.UP*(1.65-crouch)
	cam.rotation.x-=climb_pitch
	climb_pitch=-.092*sin(TAU*climb.progress())*climb_weight
	cam.rotation.x+=climb_pitch
	cam.rotation.z=-.078*climb_weight
	radio.last_walk=base_pos
	if climb.progress()>=1.:
		base_pos=climb.settle(terrain)
		jump_y=0.
		crouch=0.
		cam.rotation.z=0.
		stop_climb()
		if not quiet:radio.foley(cam,"land",.84)

func actor_motion(from: Vector3,to: Vector3,height: float,bot_owner=null) -> Vector3:
	if from.is_equal_approx(to):return to
	var bodies=[]
	var span_x=absf(to.x-from.x)+.681
	var span_z=absf(to.z-from.z)+.681
	if online():
		for pawn in room.game.units.values():
			if pawn.c!=bot_owner and pawn.body.hp>0:
				if absf(pawn.base.x-from.x)>span_x or absf(pawn.base.z-from.z)>span_z:continue
				bodies.append([pawn.base+Vector3.UP*pawn.jump,1.65-pawn.crouch])
	elif combat() and bot_owner and course.fight.player.hp>0:
		bodies.append([base_pos+Vector3.UP*jump_y,1.65-crouch])
	if squad and combat():
		for unit in squad.units:
			if unit==bot_owner:continue
			var at:Vector2=unit.anchor()
			if absf(at.x-from.x)>span_x or absf(at.y-from.z)>span_z:continue
			if unit.fight.enemy.hp<=0 or unit.phase==unit.Phase.DOWN or (unit.phase==unit.Phase.OPEN and unit.door_progress<=.62):continue
			bodies.append([Vector3(at.x,unit.floor_y+unit.visual_jump,at.y),1.65-lerpf(.62*unit.crouched,1.18,unit.prone_pose.weight)])
	elif not online() and bot and bot.visible and opt("Target")!=0 and mode in [0,1,2]:
		bodies.append([Vector3(bot.position.x,0.,bot.position.z),1.65*opt("Size")])
	return preload("res://actor_spacing.gd").move(from,to,height,bodies)

func move_player(dt,axes,ctrl,requested_low,mouse_side):
	if motion.locked_center():
		motion.anchor()
		return
	if combat() and (course.fight.player.hp<=0 or (squad.single() and course.phase==DuelCourse.Phase.DOWN)):return
	step_climb_jump_buffer(dt)
	if climb:
		step_climb(dt,requested_low)
		return
	fall.tick(dt)
	var before=base_pos
	var run=held(14)
	var grounded=jump_y<=0. and vy<=0. and travel.remaining<=0.
	var body=course.fight.player if combat() else null
	var medical_seat=body and body.requests_treatment_seat() and requested_low and not run
	var staying_down=body and body.field_dressing and prone.weight>=.80 and not run
	var forced=(staying_down or (body and body.disabled_legs())) and not medical_seat
	var lying=raw_held(PRONE_KEY) and not medical_seat
	prone.update(dt,lying,false,run or medical_seat,grounded,forced)
	var crawling=prone.weight>.02
	if medical_seat or (crawling and (held(10) or (body and body.field_dressing))):axes=Vector2.ZERO
	var low=Travel.wants_low(requested_low,run,terrain,base_pos+Vector3.UP*jump_y)
	ctrl=ctrl and not run
	if crawling:ctrl=false
	var aim=axes if ctrl else Vector2.ZERO
	aim.x=clamp(aim.x+mouse_side,-1,1) if not crawling else 0.
	if low:aim.y=Prone.peek_depth(float(peek_requested())) if not medical_seat and not crawling else 0.
	lean=lean.move_toward(aim,dt*7)
	var fold=body.fold() if body else 0.
	if travel.step(dt,requested_low and not crawling,velocity,jump_y<=0 and vy<=0,not body or (not body.limp() and not body.busy())):
		radio.foley(cam,"skid",.92)
	var sliding=not travel.slide_motion.is_zero_approx()
	crouch=move_toward(crouch,maxf(.86*fold,.78 if sliding else (.62 if low else 0.)),dt*7)
	if crawling:crouch=maxf(crouch,lerpf(.62,Prone.DEPTH,prone.weight))
	var airborne=jump_y>0 or vy>0
	if not terrain and airborne:
		var state=fall.step(jump_y,vy,0.,INF,dt)
		jump_y=state[0]
		vy=state[1]
		if state[2]:touchdown(low)
	var goal=base_pos
	if Travel.integrated and ctrl and not sliding:move_speed=0.
	if (sliding or not ctrl or airborne) and (free_zone() or opt("WASD") or mode==4):
		var fast=run and not low and not sliding and not crawling
		var max_speed=course.fight.walk_speed(course.fight.player,fast) if combat() else (Travel.RUN if fast else Travel.WALK)
		var stride=Travel.stride(move_speed,max_speed,dt) if combat() else max_speed*dt
		move_speed=course.fight.accelerate(move_speed,max_speed,dt) if combat() and axes.length_squared()>0 else (0. if combat() else max_speed)
		goal=base_pos+Vector3(axes.x,0,-axes.y).normalized().rotated(Vector3.UP,cam.rotation.y)*stride*(.5 if low else 1.)
		if crawling:
			var crawl=prone.crawl_stride(dt,axes!=Vector2.ZERO,body.speed_scale() if body else 1.,held(10) or (body and body.field_dressing))
			goal=base_pos+Vector3(axes.x,0,-axes.y).normalized().rotated(Vector3.UP,cam.rotation.y)*dt*crawl
		if ctrl and not sliding:goal=base_pos
		if sliding:
			goal=base_pos+travel.slide_motion
			move_speed=travel.slide_speed
		goal=fall.steer(base_pos,goal,velocity,airborne,dt)
		if custom:
			var limited=custom.bounds.grow(-.46)
			goal.x=clampf(goal.x,limited.position.x,limited.end.x)
			goal.z=clampf(goal.z,limited.position.y,limited.end.y)
		else:
			goal.x=clamp(goal.x,-19.4,19.4)
			goal.z=clamp(goal.z,(-36.4 if mode==4 else -42.7) if free_zone() else .62,5.7 if mode==4 else 9.6)
		goal=actor_motion(base_pos+Vector3.UP*jump_y,goal+Vector3.UP*jump_y,1.65-crouch)-Vector3.UP*jump_y
		if not terrain:
			var safe=course.slide(base_pos,goal,.40) if mode==4 else goal
			var height=Vector3.UP*jump_y
			if actor_motion(base_pos+height,safe+height,1.65-crouch).is_equal_approx(safe+height):base_pos=safe
	if terrain:
		terrain_step(goal,dt,low)
		if jump_y<=0 and terrain.forced_low(base_pos):
			low=true
			if run:cue.text="Trần thấp"
			elif cue.text=="Trần thấp":cue.text=""
		elif cue.text=="Trần thấp":cue.text=""
	if sliding:travel.stop_if_blocked(before,base_pos)
	var offset=Vector3(lean.x*.7,lean.y*Prone.EYE_LEAN_HEIGHT,0).rotated(Vector3.UP,cam.rotation.y)
	var eye=base_pos+Vector3.UP*(1.65-crouch+jump_y)+offset
	if terrain:
		cam.position=terrain.eye_position(base_pos,jump_y,crouch,offset)
	else:cam.position=course.slide(base_pos,eye,.21) if mode==4 else eye
	if fall.remaining>0. and not crawling:cam.position.y=maxf(base_pos.y+1.03,cam.position.y-fall.dip())
	landing_load=maxf(0.,landing_load-dt)
	if opt("Motion") and not crawling and jump_y<=0.:
		var stride_load=.012*(1.-cos(run_phase*2.)) if run and not low and crouch<.20 else 0.
		var dip=stride_load+.045*sin(PI*clampf(landing_load/.18,0.,1.))
		if Travel.integrated:dip=minf(dip,maxf(0.,cam.position.y-base_pos.y-1.03))
		cam.position.y-=dip
	if casings and casings.crossed(0,before,base_pos,jump_y<=0 and (sliding or (run and not low))):
		radio.foley(cam,"casing",1.)
	velocity=(base_pos-before)/maxf(.0001,dt)
	climb_run_up.tick(velocity,sprinting,dt)
	if terrain:velocity.y=0.
	cam.rotation.z=-lean.x*.19-.12*travel.remaining/Travel.SLIDE-.16*fold+fall.shake()
	update_impact_view(dt,body)
	if mode==4:aim_motion(velocity.length()*maxf(.0001,dt))
func melee():
	if not squad or online():return
	if elapsed<0 or unavailable() or not course.fight.player.can_attack() or cooldown>0 or gear.menu or blade.time>0:return
	gear.loading=0.
	gear.changing=0.
	lower_scope()
	blade.attack()
	cooldown=.63
	radio.foley(cam,"swing",.86)
	var direction=-cam.global_basis.z
	var victim=null
	var nearest=INF
	var zone=-1
	for c in squad.units:
		var hit=c.fight.ray(c,false,cam.position,direction)
		if hit[1]<nearest:
			nearest=hit[1]
			victim=c
			zone=hit[0]
	if nearest>Blade.REACH:return
	var back=direction.dot(victim.actor.global_basis.z)>.45
	radio.foley(victim.actor,"slash",.96)
	var msg=victim.fight.strike(victim,false,zone,Blade.power(zone,nearest,back),false,[cam.position+direction*nearest,direction])
	victim.fight.say(msg)
	hit_mark=.14
	reticle.queue_redraw()

func fire():
	if climb:return
	if not playing or online() or respawn_time>0. or (mode==4 and not squad):return
	if mode==4 and blade.active():
		if blade.drawn:melee()
		return
	if cooldown>0 or elapsed<0 or mode==1 or (mode==3 and lab.part!=0):
		return
	if mode==4:
		if not course.fight.player.can_attack() or course.fight.player.lost_gun(active_weapon):return
		if squad and not online():squad.trigger()
		return
	if mode==3 and lab.measured and not lab.running:return
	if mode==3 and lab.measured and lab.detection():
		lab.shoot()
		return
	if not gear.consume():return
	shots+=1
	cooldown=0.09 if mode==3 else INTERVAL[active_weapon]
	shoot_fx()
	if mode!=3:
		radio.note_noise("shot")
		casings.drop(base_pos)
		var direction=-cam.global_basis.z
		var rays=gear.pattern(direction,-1,gear.Attachments.SPREAD[gear.parts.y]) if active_weapon==5 else [direction]
		for ray in rays:bullets.paint_shot(self,cam.global_position,ray,active_weapon,Vector3.ZERO)
	if training and training.drill!="":
		training.shot(practice_hit())
		return
	if mode==3 and lab.measured:
		lab.shoot()
		return
	if practice_hit():
		var head_hit=not actor_joints.is_empty() and (bot.position-cam.position).cross(-cam.global_basis.z).length()<.24*bot.scale.x
		hits+=1
		hit_mark=0.105
		reticle.queue_redraw()
		reaction+=visible_age if mode==2 else age
		radio.play("head" if head_hit else "hit")
		spawn()
	elif mode==2:
		motion.feint()
		radio.play("plate",.17)
	if opt("Recoil") and mode!=3:
		cam.rotation.x=min(1.4,cam.rotation.x+[0.018,0.008,0.012,0.023,0.042,.074][active_weapon]*gear.Attachments.RECOIL[gear.parts.y])
var quick_panel:CanvasLayer
var return_ui:CanvasLayer
var return_hint
var return_help=""
var return_focus
var return_mouse
var return_cursor
var live_cfg:ConfigFile
var base_cfg:ConfigFile
var round_settings={}
var saved_radio=[]

func open_music():
	open_section(5)

func open_section(index):
	active_tab=index
	quick_settings()

func quick_open():
	return is_instance_valid(quick_panel) and quick_panel.is_inside_tree()

func quick_settings():
	if quick_open() or room.loading():return
	return_ui=ui
	return_hint=hint_line
	return_help=hint_default
	return_focus=get_viewport().gui_get_focus_owner()
	return_cursor=get_viewport().get_mouse_position()
	return_mouse=Input.mouse_mode
	room.voice.finish(false)
	actions.clear()
	locked.clear()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	quick_panel=CanvasLayer.new()
	quick_panel.layer=48
	add_child(quick_panel)
	ui=quick_panel
	live_cfg=cfg
	settings_baseline=cfg.encode_to_text()
	base_cfg=ConfigFile.new()
	base_cfg.parse(settings_baseline)
	cfg=ConfigFile.new()
	cfg.parse(settings_baseline)
	saved_radio=[radio.tracks.duplicate(true),radio.index,radio.repeat,radio.speaker_on,radio.music_level]
	settings_editing=true
	settings()

func close_quick():
	if quick_open():finish_settings(false)

func write_settings(profile:ConfigFile) -> bool:
	return testing or profile.save(SAVE)==OK

func finish_settings(accept):
	if accept:
		# Apply only changes made by this overlay, preserving live match records.
		var merged=ConfigFile.new()
		merged.parse(live_cfg.encode_to_text())
		for section in base_cfg.get_sections():
			for k in base_cfg.get_section_keys(section):
				if not cfg.has_section_key(section,k) and merged.has_section_key(section,k):merged.erase_section_key(section,k)
		for section in cfg.get_sections():
			for k in cfg.get_section_keys(section):
				var value=cfg.get_value(section,k)
				if not base_cfg.has_section_key(section,k) or var_to_str(value)!=var_to_str(base_cfg.get_value(section,k)):
					merged.set_value(section,k,value)
		save_ok=write_settings(merged)
		if not save_ok:
			if is_instance_valid(save_note):save_note.text="Lỗi ghi hồ sơ"
			return
		if playing:
			for k in ["Bots","Bot level","Bot ms","Damage","Waves","Seconds","Target","Size","Speed","Weapon","Quality","Enemy quality","Head only","Adaptive","WASD","Recoil","Auto reload","Laser scope","Gun"]:
				if not round_settings.has(k):round_settings[k]=live_cfg.get_value("options",k,defaults[k])
		live_cfg.clear()
		live_cfg.parse(merged.encode_to_text())
	else:
		radio.tracks=saved_radio[0]
		radio.index=saved_radio[1]
		radio.repeat=saved_radio[2]
		radio.speaker_on=saved_radio[3]
		radio.music_level=saved_radio[4]
	cfg=live_cfg
	ui=return_ui
	hint_line=return_hint
	hint_default=return_help
	remember_scroll()
	performance_hud.close_options()
	remove_child(quick_panel)
	quick_panel.queue_free()
	quick_panel=null
	capture=-1
	settings_editing=false
	settings_baseline=""
	setup_interface_style()
	if not testing:
		sync_window()
		if room.voice.resolved_microphone()!=room.voice.mic_device:room.voice.apply_microphone()
	if accept:
		Engine.max_fps=int(opt("FPS"))
		if playing:sens=opt("Sensitivity")
	Input.mouse_mode=return_mouse
	if not testing and return_mouse==Input.MOUSE_MODE_VISIBLE:get_viewport().warp_mouse(return_cursor)
	if is_instance_valid(return_focus) and return_focus.is_inside_tree():return_focus.grab_focus()
	return_ui=null
	live_cfg=null
	base_cfg=null
	saved_radio.clear()
	if accept and not playing and is_instance_valid(lab.intro_button) and lab.intro_button.get_parent()==ui:
		lab.intro()

func leave_offline():
	close_quick()
	if mission.active:
		if not mission.check_end():mission.screen()
	else:home()

func _input(e):
	if lab and not playing and not quick_open() and lab.sweep_input(e):
		get_viewport().set_input_as_handled()
		return
	if room and room.chat.input(e):return
	if room and is_instance_valid(room.sheet) and e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE:
		room.cancel_sheet()
		get_viewport().set_input_as_handled()
		return
	if quick_open() and capture<0:
		if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_ESCAPE:
			close_quick()
			get_viewport().set_input_as_handled()
		return
	if e is InputEventKey and e.keycode==KEY_F9 and e.ctrl_pressed and e.pressed and not e.echo and online() and not room.solo and capture<0:
		if room.net_trace.active:
			var path=room.net_trace.stop()
			show_hint("Đã lưu báo cáo mạng" if path!="" else "Không ghi được báo cáo mạng")
		else:
			room.net_trace.begin(room)
			show_hint("Đang đo mạng • Ctrl + F9 để lưu")
		get_viewport().set_input_as_handled()
		return
	if e is InputEventKey and e.keycode==KEY_F9 and e.pressed and not e.echo and playing and capture<0 and (not online() or room.solo):
		if Recorder.active:
			var file=Recorder.stop()
			if file!="":show_hint("Đã lưu phép đo F9. Xem log để lấy đường dẫn.")
			print("AIMFORGE_TRACE ",file)
		elif Recorder.begin(self):
			show_hint("Đang ghi hiệu năng • F9 để lưu")
		get_viewport().set_input_as_handled()
		return
	if room and room.loading():return
	if e is InputEventKey and e.echo:
		return
	if not playing and capture<0 and settings_editing and e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE:
		home()
		return
	var code=0
	if e is InputEventKey:
		code=e.keycode
	elif e is InputEventMouseButton and e.button_index in [1,2,3,8,9]:
		code=-e.button_index
	if capture>=0:
		if code and e.pressed:
			get_viewport().set_input_as_handled()
			if code==KEY_ESCAPE:
				close_binding_capture()
			else:
				assign(code)
		return
	if room and not settings_editing and room.voice.input(e,code):
		get_viewport().set_input_as_handled()
		return
	if playing and code==KEY_ESCAPE and e.pressed:
		get_viewport().set_input_as_handled()
		if room.loading():return
		if online() and room.game.workshop.opened():room.game.workshop.finish(self,false)
		elif gear.menu:gear.show_menu(false)
		else:pause_game.escape()
		return
	if pause_game.opened or pause_game.frozen:return
	if playing and is_instance_valid(field_hud) and field_hud.handle(e):
		get_viewport().set_input_as_handled()
		return
	if death_view.waiting(self):
		if code==KEY_SPACE and e.pressed:
			death_view.stop(self)
			if not online():finish()
			get_viewport().set_input_as_handled()
		return
	if online():
		room.game.input(e,code)
		return
	if not playing:
		return
	if e is InputEventKey and e.pressed and code in [KEY_F7,KEY_F8]:
		if radio.shortcut(e):return
	if entrance and (elapsed<0 or respawn_time>0) and code!=KEY_ESCAPE:return
	if mode==4 and not squad:return
	if gear.handle(e,code):return
	if e is InputEventMouseMotion:
		if combat() and course.fight.player.field_dressing and course.fight.player.heal>0.:return
		if mode==3 and (elapsed<0 or lab.part==1):return
		if mode==3 and lab.measured:
			lab.add_mouse(e.screen_relative)
			return
		var v=e.screen_relative*deg_to_rad(mouse_ads_rate())
		cam.rotation.y-=v.x
		if training and training.drill=="academy" and v.length_squared()>0.:training.academy.mouse()
		cam.rotation.x=clamp(cam.rotation.x+v.y*(1 if opt("Invert Y") else -1),-1.4,1.4)
	if not code:
		return
	if code==key(PICKUP_KEY) and e.pressed and not e.is_echo() and combat() and elapsed>=0:
		pick_up_player()
		return
	for i in KEYS.size():
		if key(i)!=code:
			continue
		actions[i]=e.pressed
		if i==13 and not e.pressed and combat() and elapsed>=0:
			course.fight.release_treatment()
		if not e.pressed:
			return
		press_action(i)
		if fair() and (i==14 or (i==10 and held(14))):lower_scope()
		if mode==4 and i in [15,16] and elapsed>=0 and not unavailable() and course.fight.player.can_attack() and not gear.menu:
			if i==16:melee()
			elif blade.time<=0:
				gear.loading=0.
				gear.changing=0.
				blade.drawn=not blade.drawn
				lower_scope()
				radio.play("switch",.55)
		if i==13 and not e.is_echo() and not climb and combat() and elapsed>=0 and (not squad.single() or course.phase!=DuelCourse.Phase.DOWN):
			course.fight.player.press_treatment()
		if i==4 and mode!=3 and elapsed>=0 and prone.weight<=.02 and jump_y<=0 and vy<=0 and travel.remaining<=0 and not motion.locked_center() and not unavailable() and (not combat() or not course.fight.player.limp()):
			if start_climb():return
			if terrain and held(14) and held(0) and Vault.run_ledge_ahead(terrain,base_pos,-cam.global_basis.z):
				pending_climb_jump=Vault.INPUT_BUFFER
				return
			travel.quiet_jump=held(5)
			vy=5.6
		if i==9:
			fire()
		return
func magnification():
	return ZOOMS[last_scope]
var closing=false
func close_cleanly():
	close_quick()
	if closing:return
	closing=true
	set_process(false)
	set_process_input(false)
	if room:room.close()
	radio.shutdown()
	# Let the audio thread retire stopped playbacks before the tree is destroyed.
	await get_tree().create_timer(.25,true,false,true).timeout
	get_tree().quit()

func _notification(what):
	if what==NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		close_cleanly()
		return
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and room:
		room.chat.cancel()
		room.voice.finish(false)
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and playing and not testing and not quick_open():
		if online():
			room.game.blur()
			return
		if not pause_game.opened:pause_game.change(true)
func accuracy():
	return 100.0*tracked/max(0.001,elapsed) if mode==1 else 100.0*hits/max(1,shots)
func _exit_tree():
	if Recorder.active:Recorder.stop()
	if room:room.close()

func _process(dt):
	if pause_game.frozen and not quick_open():
		if room.active():room.tick(dt)
		return
	if quick_open():
		if not room.active() or room.solo:return
		var draft=cfg
		cfg=live_cfg
		ui=return_ui
		settings_editing=false
		room.tick(dt)
		if quick_open():
			cfg=draft
			ui=quick_panel
			settings_editing=true
		return
	var sample_started=Recorder.clock()
	recorded__process(dt)
	death_view.tick(self,dt)
	Recorder.finish_part(0,sample_started)

func recorded__process(dt):
	if Recorder.active and online() and not room.solo:Recorder.stop()
	performance_hud.tick()
	if room and room.active():
		var forest_game=room.game if room.game and room.coop and room.drill<0 and room.layout and room.layout.doc.get("meta",{}).has("trees") else null
		var cpu_start=Time.get_ticks_usec() if forest_game else 0
		room.tick(dt)
		if forest_game and dt>.1:
			print("FOREST_SLOW_FRAME ",{"frame_ms":dt*1000.,"process_ms":(Time.get_ticks_usec()-cpu_start)/1000.,"physics_ms":Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.,"stage":"loading" if room.loading() else ("countdown" if forest_game.elapsed<0 else "combat"),"rounds":bullets.rounds.size(),"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)})
		if not room.personal or online():return

	if not playing or room.loading() or (mode==4 and not squad):
		return
	if mission.active and mission.check_end():return
	if review and review.active:review.fade_card(dt)
	if casings:casings.tick(dt)
	if entrance:
		if respawn_time>0.:
			respawn_time=maxf(0.,respawn_time-dt)
			entry_pose(1.-respawn_time/1.35)
			cue.text="Vào sân" if respawn_time>0. else ""
			return
		entry_pose(clampf(1.+(elapsed+dt)*.5,0.,1.))
		if entrance:
			elapsed+=dt
			cue.text="READY  %d"%ceil(-elapsed)
			return
	blade.step(dt)
	gear.step(dt)
	elapsed+=dt
	cue.text="READY  %d"%ceil(-elapsed) if elapsed<0 else ""
	if elapsed<0:
		if mode==3:
			hud.text=lab.instruction()
			lab.transition(dt)
		pose_weapon(dt)
		return
	if mode==3:
		lab.step(dt)
		return
	if not mission.active:clock-=dt
	age+=dt
	cooldown-=dt
	if mode!=3 and not death_view.waiting(self):
		var axes=Vector2(int(held(3))-int(held(2)),int(held(0))-int(held(1)))
		var lateral=int(held(7))-int(held(6))
		move_player(dt,axes,held(8),raw_held(5),lateral)
		var want_ads=not blade.active() and travel.remaining<=0 and held(10) and not (fair() and held(14)) and not gear.busy() and not gear.menu and not unavailable()
		if zoomed!=want_ads:
			zoomed=want_ads
			reticle.queue_redraw()
		if not blade.active() and held(9) and active_weapon in [1,2] and mode in [0,2,4]:
			fire()
	pose_weapon(dt)
	if mode in [1,2]:motion.step(dt)
	if not fair() and (free_zone() or mode==4) and bot.visible:
		var local=cam.to_local(bot.position)
		var angle=rad_to_deg(atan2(local.x,-local.z))
		bearing.text=("←   Trái  %d°"%abs(angle) if angle<0 else "Phải  %d°   →"%angle) if not cam.is_position_in_frustum(bot.position) else ""
	else:
		bearing.text=""
	if mode==1:
		gear.trace(minf(dt,dt+clock))
		if gear.lock:
			cue.text="LOCK"
			cue.add_theme_color_override("font_color",accent)
	elif mode==4:
		if review and review.active:review.tick(dt)
		squad.tick(dt)
		bullets.tick(self,dt)
		if mission.active and mission.check_end():return
	elif mode==2 and bot.visible and not hidden_by_box(bot.position):
		visible_age+=dt
	if mode in [0,2] and bullets.visuals:bullets.visuals.tick(dt,self,paint_range_contact)
	pose_bot(dt)
	if training:training.tick(dt)
	if not playing:return
	if not mission.active and clock<=0 and not death_view.waiting(self):
		finish()
func finish():
	if mission.active:
		mission.check_end()
		return
	if online() or (mode==4 and not squad):return
	reset_motion()
	playing=false
	if mode==3:
		lab.finish_trial()
		return
	if training and training.drill!="":
		training.drill_done()
		return
	var samples=squad.total("attempts") if mode==4 else hits
	history.push_front([MODES[mode],accuracy(),hits,reaction*1000/max(1,samples),sens,Time.get_datetime_string_from_system(false,true),tracked,late,shots,samples,squad.total("enemy_shots") if mode==4 else 0,gear.best if mode==1 else 0.,int(opt("FOV")),GAMES[opt("Game")],int(opt("DPI")),course.range_ms if mode==4 else 0,("health" if opt("Damage") else "invulnerable") if combat() else ""])
	if combat():history[0].append_array(course.fight.rounds+course.fight.total_damage)
	history.resize(min(200,history.size()))
	cfg.set_value("data","history",history)
	save()
	if mode==4 and review and review.active:
		var result=review.finish()
		if training and shots>=5:training.log_score("duel","duel",accuracy())
		if training and training.pending=="duel":training.advance()
		review.screen(result)
		return
	stats()
func advice():
	if history.is_empty():
		return "Khởi động với Flick, sau đó thử Tracking và Peek."
	var worst=101
	var name_of_mode=""
	for m in MODES.slice(0,3):
		var n=0
		var total=0.0
		for row in history.slice(0,12):
			if row[0]==m:
				total+=row[1]
				n+=1
		if n==0:
			return "Thử thêm "+m+" để có dữ liệu so sánh."
		if total/n<worst:
			worst=total/n
			name_of_mode=m
	return "Tập thêm 3 lượt "+name_of_mode+" rồi so sánh với hôm trước."
func stats():
	shell(2,"Lịch sử luyện tập")
	tip(btn("Lịch sử sens & FOV",24,298,166,lab.history_view),"Góc nhìn và độ nhạy đã đo, đối chứng và đề xuất cá nhân.")
	label("Gợi ý   •   "+advice(),260,130,18,accent)
	if history.size()>0 and history[0][0]=="Duel":
		var latest=history[0]
		if latest.size()>=21:
			label("Duel    /    Bạn %d  –  %d Bot      •      Gây %d HP     /     Nhận %d HP      •      Trúng %d/%d phát"%[latest[17],latest[18],latest[19],latest[20],latest[2],latest[8]],260,165,16,DIM)
		elif latest.size()>=17:
			label("Duel    /    Bạn %d trên %d phát    •    Bot %d trên %d phát    •    %d mẫu trúng"%[latest[2],latest[8],latest[7],latest[10],latest[9]],260,165,16,DIM)
		else:
			label("Duel trước v0.6    /    Chỉ số cũ có thể bao gồm phát trượt.",260,165,16,DIM)
	elif history.size()>0 and history[0][0]=="Tracking" and history[0].size()>=12:
		label("Laser    /    Bám liên tục tốt nhất   %.2f s"%history[0][11],260,165,16,DIM)
	label("THỜI GIAN",275,205,14,DIM)
	label("BÀI TẬP",530,205,14,DIM)
	label("TỈ LỆ",695,205,14,DIM)
	label("TRÚNG / BÁM",840,205,14,DIM)
	label("TB (ms)",1005,205,14,DIM)
	label("SENS",1150,205,14,DIM)
	for i in min(7,history.size()):
		var row=history[i]
		var y=245+i*49
		panel(260,y-7,970,43,PANEL)
		label(row[5],275,y,16)
		label(row[0],530,y,16)
		label("%.1f%%"%row[1],695,y,17,accent)
		label("%.1f s"%row[6] if row[0]=="Tracking" else str(row[2]),840,y,17)
		label("%.0f ms"%row[3] if (row[9] if row.size()>9 else (row[8] if row[0]=="Duel" and row.size()>8 else row[2]))>0 else "—",1005,y,17)
		label("%.3f"%row[4],1150,y,17)
	if history.is_empty():
		label("Hoàn thành một lượt để xem kết quả.",275,285)
	else:
		btn("Tập lại",260,630,185,start.bind(MODES.find(history[0][0])),true)
	btn("Xuất CSV",1020,630,190,files.bind("csv"))
	notice=label("",480,640,16,accent)
func block_pos(i):
	return Vector3((int(i)%7-3)*2,1.3,-6+floor(float(i)/7)*1.25)
func editor():
	shell(3,"Map Editor   /   Custom")
	label("Chọn ô để đặt hoặc gỡ vật cản. Tối đa 4 khối.",260,133,19)
	label("VÙNG MỤC TIÊU",475,201,15,accent)
	for i in 28:
		btn("■" if i in blocks else "+",260+i%7*86,247+int(i/7.0)*72,78,change_block.bind(i),i in blocks,64)
	label("▲   NGƯỜI CHƠI",478,550,15,accent)
	btn("Chơi thử",927,249,275,preview,true)
	btn("Nhập JSON",927,316,275,files.bind("load"))
	btn("Xuất JSON",927,383,275,files.bind("save"))
	btn("Dọn bản đồ",927,450,275,clear_map)
	notice=label("Đã đặt %d / 4 khối"%blocks.size(),260,621,17,DIM)
func clear_map():
	blocks=[]
	store_map()
func change_block(i):
	if i in blocks:
		blocks.erase(i)
	elif blocks.size()<4:
		blocks.append(i)
	store_map()
func store_map():
	cfg.set_value("data","blocks",blocks)
	save()
	editor()
func preview():
	put("Map",2)
	start(0)
func files(action):
	dialog=FileDialog.new()
	ui.add_child(dialog)
	dialog.access=FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode=FileDialog.FILE_MODE_OPEN_FILE if action=="load" else FileDialog.FILE_MODE_SAVE_FILE
	dialog.add_filter("*.csv" if action=="csv" else "*.json")
	dialog.current_file="aimforge.csv" if action=="csv" else "arena.json"
	dialog.file_selected.connect(file_action.bind(action))
	dialog.popup_centered(Vector2i(850,520))
func file_action(path,action):
	if action=="load":
		notice.text="Map không hợp lệ"
		var f=FileAccess.open(path,FileAccess.READ)
		if not f or f.get_length()>4096:
			return
		var data=JSON.parse_string(f.get_as_text())
		if not data is Array or data.size()>4:
			return
		var validated=[]
		for i in data:
			if typeof(i)!=TYPE_FLOAT or i<0 or i>=28 or i!=floor(i) or int(i) in validated:
				return
			validated.append(int(i))
		blocks=validated
		store_map()
	else:
		var f=FileAccess.open(path,FileAccess.WRITE)
		if not f:
			notice.text="Không ghi được tệp"
			return
		if action=="csv":
			f.store_csv_line(["mode","percent","hits","mean_ms","sens","date","tracking_seconds","late","shots","reaction_samples","bot_shots","best_lock_seconds","horizontal_fov","game","dpi","bot_ms","reaction_rule","player_rounds","bot_rounds","dealt","received"])
			for row in history:
				var out=row.duplicate()
				while out.size()<21:out.append("")
				if row.size()<17 and row[0]=="Duel":out[16]="legacy"
				f.store_csv_line(PackedStringArray(out))
		else:
			f.store_string(JSON.stringify(blocks))
		notice.text="Đã xuất tệp"
func smoke():
	var probe=ConfigFile.new()
	probe.set_value("data","ok",true)
	assert(probe.save("res://test.tmp")==OK)
	probe.clear()
	assert(probe.load("res://test.tmp")==OK and probe.get_value("data","ok"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("res://test.tmp"))
	if DisplayServer.get_name()!="headless" and OS.get_cmdline_user_args().has("--screens"):
		await captures()
	settings()
	conversion_menu()
	finder()
	stats()
	editor()
	change_block(2)
	file_action("res://map-test.tmp","save")
	clear_map()
	file_action("res://map-test.tmp","load")
	assert(blocks==[2])
	DirAccess.remove_absolute(ProjectSettings.globalize_path("res://map-test.tmp"))
	clear_map()
	for i in 3:
		start(i)
		elapsed=1
		bot.position=Vector3(0,1.65,-9)
		assert(on_target()==(i!=2))
		fire()
		_process(0.016)
		finish()
	file_action("res://csv-test.tmp","csv")
	assert(FileAccess.get_file_as_string("res://csv-test.tmp").contains("Tracking"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("res://csv-test.tmp"))
	verify_lab()
	verify_equipment()
	assert(is_equal_approx(rate(4,100),0.15))
	for i in 5:
		assert(is_equal_approx(rate(i,inverse(i,0.07)),0.07))
	active_tab=1
	settings()
	var input=ui.find_child("DuelTime",true,false)
	input.text="600"
	input.text_changed.emit(input.text)
	save_settings_and_done()
	assert(opt("Bot ms")==600)
	put("Damage",false)
	start(4)
	elapsed=1
	assert(course.range_ms==600)
	for i in 80:
		_process(.016)
	assert(course.phase==DuelCourse.Phase.RUN)
	assert(bot.visible)
	var wave=course.wave
	var last_pos=bot.position
	cam.rotation.y=PI
	fire()
	assert(course.wave==wave and bot.visible and course.phase!=DuelCourse.Phase.DOWN)
	assert(bot.position==last_pos and shots==1 and course.attempts==0)
	cam.rotation.y=0
	bot.position=Vector3(0,1.6,-1.2)
	cam.look_at(bot.position)
	course.known=cam.position
	course.corner=false
	course.set_phase(DuelCourse.Phase.AIM)
	course.load_pose=0
	course.animate(.14)
	course.tick(.005)
	assert(course.locked_at>=0)
	course.locked_at=1000000
	course.tick(.002,1450000)
	assert(late==0)
	course.solution=cam.position+Vector3(2.,1.,0)
	course.next_sample=2000000
	course.locked_at=1000000
	course.tick(.002,1601000)
	assert(late==0 and course.enemy_shots==1 and playing)
	course.set_phase(DuelCourse.Phase.AIM)
	course.fight.bot_lockout=0.
	course.tick(.002)
	course.solution=course.torso()
	course.next_sample=2000000
	course.locked_at=1000000
	course.tick(.002,1601000)
	bullets.tick(self,.12)
	assert(late==1 and course.enemy_shots==2 and playing and bot.visible)
	assert(course.fight.player.hp==100)
	course.fight.strike(course,false,1)
	assert(course.fight.enemy.hp==66)
	cooldown=0
	var sample_time=mini(Time.get_ticks_usec()-1,317000)
	seen=Time.get_ticks_usec()-sample_time
	course.seen_at=seen
	cam.rotation.x+=.34
	fire()
	assert(hits==0 and course.attempts==0 and seen>0)
	cooldown=0
	cam.look_at(bot.position)
	fire()
	bullets.tick(self,.12)
	assert(hits==1 and course.phase==DuelCourse.Phase.DOWN)
	assert(course.attempts==1 and reaction>=sample_time/1000000.)
	course.tick(1.8)
	assert(course.wave==wave+1)
	finish()
	active_tab=1
	settings()
	preset_ms(500)
	assert(opt("Bot ms")==500)
	var field_ms=ui.find_child("DuelTime",true,false)
	field_ms.text="5"
	field_ms.text_changed.emit("5")
	assert(opt("Bot ms")==500)
	assert(cfg.save("res://save-test.tmp")==OK)
	var profile=ConfigFile.new()
	assert(profile.load("res://save-test.tmp")==OK and profile.get_value("options","Bot ms")==500)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("res://save-test.tmp"))
	print("TIMING_AND_DUEL_OK")
	print("DUEL_MOVEMENT_CONVERSION_OK")
	for i in 5:
		tab(i)
		put("Weapon",i)
		put("Scope",3)
		put("Laser scope",3)
		put("Scene",i)
		put("Zone",1)
		start([0,1,2,4,0][i])
		elapsed=1
		var a=bot.position
		actions[14]=true
		move_player(4,Vector2(0,1),false,false,0)
		assert(base_pos.z< -10 or mode==4)
		move_player(8,Vector2(0,-1),false,false,0)
		assert(base_pos.z>6 or mode in [1,4])
		if mode==1:assert(base_pos==motion.CENTER)
		actions[10]=true
		put("Scope",3)
		_process(0.01)
		assert(zoomed and ads>0 and ads<1)
		for k in 26:
			_process(0.01)
		if mode==1:assert(cam.fov<50 and not weapon.visible)
		else:assert(last_scope==0 and weapon.visible and is_equal_approx(cam.fov,hip_fov()))
		shoot_fx()
		pose_weapon(0.01)
		assert(burst.visible==false)
		pose_weapon(0.01)
		assert(moving_part.position.z>0)
		actions[10]=false
		_process(0.01)
		assert(not zoomed)
		for k in 26:
			_process(0.01)
		assert(weapon.visible and is_equal_approx(cam.fov,103.0))
		shoot_fx()
		pose_weapon(0.012)
		assert(burst.visible==(mode!=1))
		pose_weapon(0.17)
		pose_weapon(0.012)
		assert(not burst.visible)
	assert(key(6)==-9 and key(7)==-8)
	capture=6
	assign(KEY_Q)
	set_latch(true,6)
	start(0)
	entry_pose(1.)
	elapsed=0.
	var e=InputEventKey.new()
	e.keycode=KEY_Q
	e.pressed=true
	_input(e)
	e.pressed=false
	_input(e)
	assert(held(6))
	e.pressed=true
	_input(e)
	assert(not held(6))
	set_latch(false,6)
	_input(e)
	assert(held(6))
	e.pressed=false
	_input(e)
	assert(not held(6))
	put("Zone",0)
	start(0)
	move_player(5,Vector2(0,1),false,false,0)
	assert(base_pos.z>0)
	print("ZONES_BINDINGS_SCOPE_OK")
	for q in [0,2,3,1]:
		put("Quality",q)
		put("FOV",[60,103,130,90][q])
		put("Gun",q!=0)
		put("Flash",false)
		put("Motion",false)
		start(0)
		assert(weapon.visible==(q!=0))
		shoot_fx()
		pose_weapon(0.01)
		assert(not burst.visible and fire_light==0.0)
		assert(get_viewport().msaa_3d==[Viewport.MSAA_DISABLED,Viewport.MSAA_2X,Viewport.MSAA_4X,Viewport.MSAA_8X][q])
		assert(ultra.active==(q==3) and ultra.sun.shadow_enabled==(q==3))
		assert(is_equal_approx(cam.fov,float(opt("FOV"))))
	put("Gun",true)
	put("Flash",true)
	put("Motion",true)
	print("QUALITY_AND_ANIMATION_OK")
	verify_duel_health()
	verify_movement()
	verify_preview()
	verify_ten()
	verify_room_menu()
	await verify_stealth()
	home()
	print("AIMFORGE_TEST_OK")
	await close_cleanly()



func capture_frame(filename):
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://../work/"+filename+".png")

func captures():
	seed(85)
	put("Drill",4)
	put("Bot ms",600)
	home()
	await capture_frame("duel_home")
	tab(1)
	await capture_frame("duel_ms")
	for i in 5:
		put("Scene",i)
		put("Zone",0)
		start(4)
		elapsed=1
		actions.clear()
		for step in 140:
			_process(.016)
		await capture_frame("duel"+str(i))
		cam.position=Vector3(2.5,6.5,3.5)
		cam.look_at(Vector3(0,1.0,-17))
		await capture_frame("overview"+str(i))
		base_pos=Vector3(0,0,2)
		cam.position=base_pos+Vector3(0,1.65,0)
		cam.rotation=Vector3.ZERO
		for step in 640:
			_process(.016)
		await capture_frame("near"+str(i))
	put("Scene",0)
	put("Zone",0)
	put("Drill",0)
	home()

func press_lab(caption):
	for b in ui.get_children():
		if b is Button and b.text.begins_with(caption):
			b.pressed.emit()
			return
	assert(false,"Missing lab button "+caption)

func verify_lab():
	var original_game=opt("Game")
	put("Game",0)
	var base=lab.read_current()
	for game in [1,0]:
		put("Game",game)
		finder()
		assert(lab.fov_locked)
	press_lab("Làm nóng")
	assert(lab.practice and lab.warmup)
	elapsed=1.
	clock=.001
	_process(.016)
	assert(lab.part==1)
	clock=.001
	_process(.016)
	assert(lab.part==2 and gear.pulse() and rig.mesh==art_cache["pulse"])
	clock=.001
	_process(.016)
	assert(lab.logbook().is_empty())
	press_lab("Nhanh")
	var sweep=InputEventKey.new()
	sweep.keycode=KEY_SPACE
	sweep.pressed=true
	_input(sweep)
	var move=InputEventMouseMotion.new()
	move.screen_relative=Vector2(8000,0)
	_input(move)
	sweep.pressed=false
	_input(sweep)
	assert(lab.reach>0.)
	press_lab("Bắt đầu đo")
	assert(lab.jobs.size()==50)
	for j in 5:
		assert(lab.jobs[j].tag==lab.jobs[9-j].tag and lab.jobs[j].seed==lab.jobs[0].seed)
	var original=bot.get_instance_id()
	var first=lab.block.seed
	elapsed=1.
	_process(.12)
	var goal=lab.goal
	lab.pause()
	press_lab("Tiếp tục")
	assert(first==lab.block.seed and original==bot.get_instance_id())
	elapsed=1.
	_process(.12)
	assert(goal==lab.goal and lab.count==0)
	var mouse=InputEventMouseMotion.new()
	var offset=lab._offset()
	mouse.screen_relative=Vector2(offset.x,-offset.y)/rate(opt("Game"),sens)
	_input(mouse)
	assert(on_target() and (-cam.global_basis.z).dot((bot.position-cam.position).normalized())>.999)
	fire()
	assert(lab.count==1 and lab.samples.is_empty())
	# Exercise both paths through the actual block scheduler and Vietnamese callbacks.
	verify_blocks()
	assert(lab.stage==1 and lab.progress.size()<=3)
	press_lab("Tiếp tục")
	assert(lab.stage==3 and lab.jobs.size()==20 and lab.pair[1]==base[1])
	lab.pause()
	press_lab("Rời bài đo")
	lab.toggle_lock()
	assert(lab.fov_locked)
	# Variable FOV tests must run on an adjustable profile.
	put("Game",3)
	base=lab.read_current()
	finder()
	press_lab("Ưu tiên")
	press_lab("Nhanh")
	lab.begin(0)
	verify_blocks()
	press_lab("Tiếp tục")
	assert(lab.stage==2)
	verify_blocks()
	assert(lab.pair[1]==110)
	assert(lab.fov_result.chosen=="110")
	lab.toggle_comfort("120")
	assert(lab.discomfort["120"] and lab.picked=="110")
	press_lab("Tiếp tục")
	assert(lab.stage==3 and lab.jobs.size()==24)
	var n=6
	for k in 2:
		for i in n:
			var j=k*2*n+i
			assert(lab.jobs[j].drill==lab.jobs[j+n].drill and lab.jobs[j].seed==lab.jobs[j+n].seed)
			assert(lab.jobs[j].tag!=lab.jobs[j+n].tag)
	assert(lab.jobs[0].tag==lab.jobs[-1].tag)
	verify_blocks(true)
	assert(lab.missing.size()==2 and lab.logbook().is_empty())
	press_lab("Đo lại cặp thiếu")
	verify_blocks()
	assert(not lab.confirmed and lab.report_data.ci95[0]>0 and lab.read_current()==base)
	assert(lab.logbook().size()==1 and lab.message=="Tạm thời")
	press_lab("Đối chứng lại")
	verify_blocks()
	assert(not lab.confirmed and lab.latest_record.daily.count==1)
	lab.test_date=lab.Days.date_for(lab.Days.day(lab.today())+1)
	press_lab("Đối chứng lại")
	verify_blocks()
	assert(lab.confirmed and lab.latest_record.daily.count==2)
	print("LAB_CROSS_DAY_OK")
	press_lab("Theo bài tập")
	press_lab("←   Quay lại")
	press_lab("Tập thích nghi")
	for j in 3:lab.finish_trial()
	press_lab("Áp dụng sens")
	assert(lab.read_current()==lab.pair)
	press_lab("Hoàn tác")
	assert(lab.read_current()==base)
	var saved=ConfigFile.new()
	assert(saved.parse(cfg.encode_to_text())==OK)
	var saved_row=saved.get_value("calibration","sessions")[0]
	assert(saved_row.v2.ci95.size()==2)
	assert(saved_row.fov_study.chosen=="110" and saved_row.picked=="110")
	assert(saved_row.discomfort["120"] and saved_row.fov_study.rows["110"].low>0.)
	press_lab("Lịch sử & đề xuất")
	press_lab("Chi tiết")
	press_lab("Theo bài tập")
	press_lab("←   Quay lại")
	press_lab("So lại với hiện tại")
	verify_blocks(false,true)
	assert(not lab.confirmed and is_zero_approx(lab.report_data.gain))
	# A positive mean alone must not unlock Apply when the paired interval spans zero.
	for d in lab.results["base"]:
		for i in lab.results["base"][d].size():
			lab.results["base"][d][i].score=50.
			lab.results["new"][d][i].score=93. if i%2 else 13.
	lab.schedule.seed=831
	lab._decide()
	assert(is_equal_approx(lab.report_data.gain,3.) and lab.report_data.ci95[0]<0. and not lab.confirmed)
	assert(lab.read_current()==base)
	lab.test_date=""
	print("LAB_V2_UNCERTAIN_GAIN_REJECTED_OK")
	var legacy=saved_row.duplicate(true)
	legacy.erase("v2")
	lab.record_view(legacy)
	press_lab("←   Lịch sử")
	press_lab("Về bài đo")
	press_lab("FOV   •")
	press_lab("Ưu tiên")
	lab.begin(2)
	assert(lab.FLICKS[lab.level]==12 and lab.SEGMENTS[lab.level]==10)
	lab.pause()
	press_lab("Rời bài đo")
	put("Game",4)
	put("Sensitivity",0.)
	finder()
	lab.begin(1)
	assert(lab.lo>0. and is_finite(lab.current[0]))
	lab.pause()
	press_lab("Rời bài đo")
	put("Game",original_game)
	put("Sensitivity",base[0])
	print("PAIRED_LAB_OK")
	print("LAB_V2_ABBA_BOOTSTRAP_HISTORY_UI_OK")

func verify_blocks(omit=false,tie=false):
	var guard=0
	while playing and guard<100:
		guard+=1
		elapsed=1.
		_process(.016)
		var job=lab.block
		assert(not lab.step_text.text.contains("°") and lab.running)
		var better=(str(job.tag)=="new" or str(job.tag)=="110") and not tie
		var tracking=lab.is_tracking()
		if tracking:
			actions[9]=true
			assert(gear.pulse())
		var total=lab.warm_count()+(lab.SEGMENTS[lab.level] if tracking else lab.FLICKS[lab.level])
		for j in total:
			if tracking:
				lab.tr.t=1.99
				lab.tr.on=1.65 if better else 1.
				_process(.016)
			else:
				if lab.detection():
					lab._measure(lab.shown_at+.001)
					lab.tr.t=lab.shown_at+(.17 if better else .48)
				else:lab.tr.t=.27 if better else 1.14
				lab.tr.over=1
				lab.tr.landed=true
				lab.aim=lab.goal
				lab.shoot()
			if omit and guard==1 and j==total-2:lab.engaged=false
		if omit and guard==1:job.valid=false
		assert(job.samples.size()==total-(maxi(2,1 if tracking else lab.WARMUP[lab.level]) if lab.stage==1 else (1 if tracking else lab.WARMUP[lab.level])))
	assert(guard<100)

func verify_equipment():
	start(0)
	elapsed=1.
	var e=InputEventMouseButton.new()
	e.button_index=5
	e.pressed=true
	_input(e)
	assert(gear.busy())
	_process(.6)
	assert(active_weapon==3)
	var k=InputEventKey.new()
	k.keycode=key(11)
	k.pressed=true
	_input(k)
	assert(gear.menu)
	k.keycode=KEY_1
	_input(k)
	_process(.41)
	assert(not gear.menu and active_weapon==0)
	fire()
	assert(gear.ammo[0]==14)
	k.keycode=key(12)
	_input(k)
	assert(gear.loading>0)
	_process(.4)
	assert(gear.mag.position.y<0.)
	_process(.92)
	assert(gear.ammo[0]==15)
	gear.ammo[0]=0
	_process(.02)
	assert(gear.loading>0)
	gear.choose(3)
	_process(.61)
	assert(gear.ammo[0]==0 and active_weapon==3)
	put("Auto reload",false)
	gear.ammo[3]=0
	fire()
	assert(not gear.busy())
	gear.reload_mag()
	assert(gear.loading>0)
	put("Auto reload",true)
	for i in 5:
		gear.choose(i)
		_process(.65)
		assert(active_weapon==i)
	start(1)
	elapsed=1.
	actions[9]=true
	bot.position=Vector3(0,1.65,-9)
	gear.trace(.275)
	assert(gear.lock and gear.rays[0].visible and tracked==.275)
	bot.position.x+=2
	gear.trace(.05)
	assert(not gear.lock and tracked==.275 and gear.best==.275)
	assert(shots==0)
	print("EQUIPMENT_LASER_OK")

func verify_duel_health():
	put("Damage",true)
	put("Scene",0)
	put("Weapon",2)
	put("Speed",1.)
	put("Zone",1)
	put("Bot ms",500)
	put("Head only",true)
	start(4)
	elapsed=1.
	var c=course
	var rules=c.fight
	var me=rules.player
	var other=rules.enemy
	assert(combat() and rules.walk_speed(me)==rules.walk_speed(other))
	assert(rules.bot_ammo==gear.ammo and rules.bot_ammo[2]==30)
	c.corner=false
	c.shift=Vector2.ZERO
	bot.position=Vector3(0,1.6,-1.6)
	bot.rotation=Vector3.ZERO
	c.set_phase(DuelCourse.Phase.AIM)
	c.known=cam.position
	c.animate(.2)
	cam.look_at(bot.position)
	assert(rules.ray(c,false,cam.position,-cam.global_basis.z)[0]==0)
	var other_ray=(cam.position-c.aim_from()).normalized()
	assert(rules.ray(c,true,c.aim_from(),other_ray)[0]==0)
	c.solids.append(AABB(Vector3(-1,0,0),Vector3(2,3,.2)))
	assert(rules.ray(c,true,c.aim_from(),other_ray)[0]==-1)
	assert(not on_target())
	c.solids.pop_back()
	cam.look_at(bot.to_global(Vector3(0,-.54,.0)))
	fire()
	bullets.tick(self,.12)
	assert(hits==1 and other.hp==66 and gear.ammo[2]==29 and c.phase!=DuelCourse.Phase.DOWN)
	assert(c.clear_fire())
	c.solution=c.torso()
	c.locked_at=1
	c.discharge()
	bullets.tick(self,.12)
	assert(me.hp==66 and rules.bot_ammo[2]==29 and late==1)
	assert(rules.start_heal(me))
	var saved=gear.ammo[2]
	cooldown=0.
	fire()
	assert(gear.ammo[2]==saved)
	rules.strike(c,true,4)
	assert(me.heal==0 and me.meds==3 and me.hp==43 and rules.walk_speed(me)<4.)
	rules.strike(c,true,4)
	assert(me.limp() and me.hp==20)
	assert(rules.start_heal(me))
	me.step(2.5)
	assert(me.limp() and me.hp==65 and me.meds==2)
	assert(not me.start_treatment(true))
	assert(me.start_treatment(true,true) and me.treatment_zone==4)
	me.step(6.)
	assert(not me.limp() and me.hp==81 and me.meds==2)
	for i in 2:
		me.hp=14
		assert(rules.start_heal(me))
		me.step(2.5)
	assert(me.meds==0 and not rules.start_heal(me))
	for j in 2:rules.strike(c,false,2)
	assert(other.drop>0 and other.hp==28)
	rules.tick(c,1.2)
	assert(other.left and other.backup and not other.busy() and rules.active_id==0)
	other.backup=false
	rules.mirror_weapon(c)
	var bot_weapon=rules.active_id
	rules.bot_ammo[bot_weapon]=0
	gear.ammo[2]=0
	rules.bot_lockout=0.
	rules.reload_enemy(c)
	gear.reload_mag()
	assert(rules.bot_reload==gear.SECS[bot_weapon] and gear.loading==gear.SECS[2])
	gear.step(gear.SECS[2])
	rules.tick(c,gear.SECS[bot_weapon])
	assert(gear.ammo[2]==30 and rules.bot_ammo[bot_weapon]==gear.CAP[bot_weapon])
	rules.strike(c,false,0)
	assert(other.hp==0 and rules.rounds==[1,0])
	c.tick(1.72)
	assert(rules.enemy.hp==100 and rules.player.hp==100)
	assert(rules.player.meds==3 and rules.enemy.meds==3)
	rules.strike(c,true,0)
	assert(rules.player.hp==0 and rules.rounds==[1,1])
	squad.tick(1.72)
	assert(rules.player.hp==0 and death_view.waiting(self))
	var continue_key=InputEventKey.new()
	continue_key.keycode=KEY_SPACE
	continue_key.pressed=true
	_input(continue_key)
	assert(not playing and not death_view.active)
	assert(history[0][16]=="health" and history[0][17]==1 and history[0][18]==1)
	print("DUEL_HEALTH_OCCLUSION_MEDIC_AND_AMMO_OK")
func verify_movement():
	put("Zone",1)
	put("Speed",1.)
	start(1)
	elapsed=1
	clock=80.
	motion.random.seed=97
	spawn()
	var initial=motion.angle
	var angle_max=0.
	var top=0.
	var speed_set={}
	for i in 400:
		move_player(.05,Vector2.ONE,true,true,1)
		motion.step(.05)
		angle_max=maxf(angle_max,absf(motion.angle-initial))
		top=maxf(top,bot.position.y)
		speed_set[roundf(motion.velocity*10)]=true
		assert(base_pos==motion.CENTER and cam.position==Vector3(0,1.65,-17))
	assert(angle_max>6.28 and top>3.55 and speed_set.size()>8)
	put("Zone",0)
	start(2)
	motion.random.seed=49
	spawn()
	assert(not bot.visible)
	var exposed=0
	var hides=0
	var old=false
	for i in 1540:
		motion.step(.02)
		var v=bot.visible and not hidden_by_box(bot.position)
		if not old and v:exposed+=1
		elif old and not v:hides+=1
		old=v
	assert(exposed>=3 and hides>=3)
	lab.train(lab.read_current(),true)
	var original=bot.get_instance_id()
	var beams=gear.rays[0].get_instance_id()
	shots=5
	hits=4
	tracked=3.
	lab.launch()
	assert(original==bot.get_instance_id() and gear.rays[0].get_instance_id()==beams)
	print("FLIGHT_PEEK_AND_REUSE_OK")

func verify_preview():
	seed(907)
	put("Bots",2)
	put("Waves",true)
	put("Damage",true)
	put("Scene",0)
	put("Zone",1)
	put("Bot level",4)
	put("Bot ms",500)
	put("Weapon",2)
	tab(6)
	start(4)
	elapsed=1.
	var first=squad.units[0]
	var second=squad.units[1]
	assert(first.range_ms==250 and first.door!=second.door)
	assert(first.fight.player==second.fight.player and first.fight.enemy!=second.fight.enemy)
	assert(first.fight.bot_ammo!=[] and first.actor!=second.actor)
	var me=first.fight.player
	move_player(.25,Vector2.RIGHT,false,false,0)
	assert(is_equal_approx(move_speed,Travel.WALK))
	actions[14]=true
	move_player(.25,Vector2.LEFT,false,false,0)
	assert(is_equal_approx(move_speed,Travel.RUN))
	actions.clear()
	base_pos=Vector3(0,0,2)
	cam.position=Vector3(0,1.65,2)
	for c in squad.units:
		c.set_phase(c.Phase.AIM)
		c.corner=false
		c.actor.position=Vector3(0,1.6,-1.6+1.6*c.slot)
		c.actor.rotation=Vector3.ZERO
		c.animate(.21)
	cam.look_at(second.actor.position)
	assert(squad.pick(true)==second)
	var f=second.fight
	assert(f.volumes(second,false)[0][3]<.17 and f.volumes(second,false)[1][3]<.20)
	var edge=second.actor.position+Vector3(.19,.045,0)
	assert(f.ray(second,false,cam.position,(edge-cam.position).normalized())[0]!=0)
	fire()
	bullets.tick(self,.08)
	assert(second.fight.enemy.hp==0 and first.fight.enemy.hp==100 and squad.quota==2)
	first.fight.strike(first,true,2)
	first.fight.strike(first,true,2)
	assert(me.drop>0 and me.saved==2)
	squad.tick(.6)
	assert(me.drop>0)
	squad.tick(.56)
	assert(me.left and active_weapon==0 and me.backup)
	gear.choose(4)
	gear.step(1.)
	assert(active_weapon==0)
	first.fight.strike(first,false,0)
	assert(squad.quota==3 and squad.progress==0)
	squad.tick(.1)
	assert(me.hp==62 and squad.units.size()==3)
	assert(first.fight.start_heal(me))
	for j in 24:squad.tick(.1)
	assert(not me.backup and not me.left and not me.arm_disabled(2) and active_weapon==0 and me.meds==2)
	gear.choose(4)
	gear.step(1.)
	assert(active_weapon==4)
	assert(me.lost_gun(2) and loose_weapons.has(Vector2i(0,2)))
	assert(pick_up_player() and active_weapon==2 and not me.lost_gun(2))
	for bot in [false,true]:
		for mask in [4,8,12]:
			var patient=preload("res://combat.gd").Fighter.new()
			for zone in [2,3]:
				if mask&(1<<zone):patient.hurt(zone,2,32)
			patient.step(1.2)
			assert(patient.start_treatment(false,false,true,bot))
			assert(patient.step(1.) and patient.can_attack() and not patient.can_rehab_arm() and not patient.backup)
			patient.confirm(2,4,patient.hurt(2,4),72)
			patient.step(1.2)
			assert(patient.start_treatment(false))
			assert(patient.step(1.) and patient.arm_disabled(2) and patient.severed==4)
			assert(pickup_slot(0,base_pos,cam.position,patient,course)==-1)
	print("ARM_REHAB_VS_LOSS_OK")
	for n in [3,4,5]:
		assert(squad.units.size()==n)
		var doors={}
		for c in squad.units:
			assert(not doors.has(c.door))
			doors[c.door]=true
			c.fight.strike(c,false,0)
		squad.tick(1.8)
		assert(squad.units.size()==n+1)
	assert(first.fight.rounds[0]==14)
	first.fight.strike(first,true,0)
	squad.tick(1.8)
	for c in squad.units:
		assert(c.fight.player==first.fight.player and c.fight.player.hp==0)
	assert(death_view.waiting(self))
	var continue_key=InputEventKey.new()
	continue_key.keycode=KEY_SPACE
	continue_key.pressed=true
	_input(continue_key)
	assert(not playing)
	put("Waves",false)
	put("Bots",1)
	put("Damage",false)
	for level in 5:
		put("Bot level",level)
		start(4)
		var c=course
		c.set_phase(c.Phase.STRAFE)
		c.actor.position=Vector3(0,1.6,-1.6)
		c.actor.rotation=Vector3.ZERO
		c.route=PackedVector2Array([Vector2(1.5,-1.6)])
		c.known=cam.position
		c.load_pose=1.
		c.animate(0.)
		c.tick(.01,1000000)
		c.tick(.01,1800000)
		assert(c.walking and c.enemy_shots==1 and c.phase==c.Phase.STRAFE)
		c.fight.enemy.hurt(2,4)
		assert(c.fight.enemy.drop>0.)
		c.fight.tick(c,1.15)
		assert(c.fight.active_id==0 and c.fight.enemy.left)
		assert(c.fight.start_heal(c.fight.enemy))
		c.fight.tick(c,2.45)
		assert(c.fight.enemy.left and c.fight.active_id==0)
		c.tracking=false
		assert(c.fight.enemy.start_treatment(true))
		assert(c.fight.enemy.step(6.))
		assert(not c.fight.enemy.left and c.fight.enemy.lost_gun(2)==loose_weapons.has(Vector2i(-c.slot-1,2)))
		finish()
	var yt=preload("res://youtube.gd")
	var id="of9sUvtd2vk"
	assert(yt.parse("https://youtu.be/of9sUvtd2vk?si=WhoUNV8hjmJVeJIw")==id)
	assert(yt.parse("https://www.youtube.com/watch?t=10&v="+id)==id)
	assert(yt.parse("https://youtu.be/invalid")=="invalid" and yt.parse("https://youtu.be.other/a")=="")
	assert(yt.lookup(id,[{"title":id,"file":"af_test.wav"}])==1)
	assert(yt.lookup(id,[])==-1)
	assert(radio.effects.has("sprint") and radio.effects.has("out"))
	print("PREVIEW09_SQUAD_SPRINT_MOVING_FIRE_HANDOVER_MEDIA_OK")

func verify_ten():
	seed(1055)
	put("Quality",1)
	put("Enemy quality",1)
	put("Damage",true)
	put("Waves",false)
	put("Bots",5)
	put("Volume",0.)
	put("Zone",1)
	put("Weapon",2)
	put("Scope",3)
	maps.open()
	var raw=maps.edit.text
	var data=maps.check()
	print("SCHEMA ",maps.report)
	assert(data!=null and data.gates.size()==5 and data.solids.size()>4)
	var bad=data.doc.duplicate(true)
	bad.obstacles.append([0,6,4,2,4])
	assert(maps.parse(JSON.stringify(bad))==null)
	bad=data.doc.duplicate(true)
	bad.gates[0]=[0,1,0]
	assert(maps.parse(JSON.stringify(bad))==null)
	bad=data.doc.duplicate(true)
	bad.obstacles.append([0,-1,52,2,1])
	assert(maps.parse(JSON.stringify(bad))==null)
	assert(maps.parse("{")==null)
	assert(maps.save_copy(raw))
	var saved=maps.root.path_join(maps.selected)
	var export_path=saved+".check.json"
	maps.file_action(export_path,true)
	assert(FileAccess.file_exists(export_path))
	maps.edit.text="broken"
	maps.file_action(export_path,false)
	assert(maps.check()!=null and maps.edit.text==raw)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(export_path))
	maps=preload("res://map_library.gd").new(self)
	assert(maps.current!=null and maps.read_entry(0)==raw)
	home()
	start(4)
	elapsed=1.
	assert(custom!=null and base_pos==Vector3(0,0,6) and radio.speaker.position==Vector3(-24,4,-12))
	assert(course.nav.region.size.x>79 and squad.units.size()==5)
	assert(course.actor.get_child(0).mesh==art_cache["sentinel"])
	assert(course.blocked(Vector3(0,.6,0),Vector3(0,.6,-10)))
	assert(not course.blocked(Vector3(0,1.65,0),Vector3(0,1.65,-10)))
	for c in squad.units:
		assert(c.known!=cam.position and not c.tracking)
		assert(not squad.director.order(c.slot).duel)
	actions[10]=true
	_process(.34)
	assert(zoomed and ads==1.)
	var shift=InputEventKey.new()
	shift.pressed=true
	shift.keycode=key(14)
	_input(shift)
	assert(not zoomed and ads==0. and is_equal_approx(cam.fov,hip_fov()))
	actions[0]=true
	_process(.18)
	assert(sprinting and not zoomed and reticle_offset.length()>.01 and shot_direction()!=-cam.global_basis.z)
	actions.clear()
	_process(.02)
	assert(not sprinting and reticle_offset==Vector2.ZERO and shot_direction()==-cam.global_basis.z)
	var c=squad.units[0]
	c.actor.position=Vector3(-6,1.6,-27)
	c.actor.rotation=Vector3.ZERO
	c.set_phase(c.Phase.AIM)
	c.corner=false
	c.shift=Vector2.ZERO
	c.known=Vector3(-8,1.6,-10)
	var start_point=c.known
	cam.position=Vector3(-6,1.65,-23)
	base_pos=Vector3(-6,0,-23)
	c.observe(.25)
	assert(not c.tracking and c.known==start_point)
	base_pos.x+=.4
	cam.position.x+=.4
	c.observe(.12)
	assert(c.known==start_point)
	assert(not squad.director.hear(c,"shot",Vector3(90,1.65,90)))
	assert(not squad.director.hear(c,"step",cam.position))
	gear.ammo[2]=29
	gear.reload_mag()
	assert(c.known!=start_point and c.known!=cam.position and c.locked_at<0 and not c.clear_fire())
	assert(squad.director.hear(c,"sprint",cam.position))
	cam.position=Vector3(-6,1.65,-28)
	base_pos=Vector3(-6,0,-28)
	c.actor.position=Vector3(-6,1.6,-31)
	c.observe(.1)
	assert(c.tracking and c.known==cam.position)
	c.psyche.kind=c.psyche.HOT # This test exercises sprinting, not a sentry's slow approach.
	c.set_phase(c.Phase.CLOSE)
	c.route=PackedVector2Array([Vector2(-6,-27)])
	c.follow(.1)
	c.animate(.1)
	assert(c.sprinting and c.zoom_power()==1. and c.load_pose<.6)
	var director=squad.director
	director.assign([1],[7])
	assert(director.order(1).duel)
	director.assign([1,2,3],[7,8])
	assert(director.order(1).opponent==7 and director.order(2).opponent==8 and director.order(1).lane*director.order(2).lane<0.)
	start(4)
	elapsed=1.
	clock=90.
	# A kill during this navigation check can respawn the whole squad at OPEN.
	# Keep the same damage rules but isolate one uninterrupted gate cycle.
	course.fight.player.hp=10000
	for i in 190:
		_process(.025)
	for unit in squad.units:
		assert(unit.actor.position.is_finite() and unit.phase!=unit.Phase.OPEN)
		assert(custom.bounds.has_point(unit.anchor()),str([unit.slot,unit.anchor(),unit.phase,unit.shift,custom.bounds]))
	var rotated=data.doc.duplicate(true)
	rotated.gates=[[26.,-27.,-90.]]
	rotated.player=[-9.,4.,-90.]
	rotated.speaker=[-15.,4.,-12.]
	maps.current=maps.parse(JSON.stringify(rotated))
	assert(maps.current!=null)
	start(4)
	elapsed=1.
	assert(squad.units.size()==mini(int(opt("Bots")),10) and squad.cap==10 and is_equal_approx(cam.rotation.y,-PI*.5))
	assert(course.actor.position.x>26.)
	for i in 90:_process(.025)
	assert(course.actor.position.x<26.)
	print("CUSTOM_NAV_AND_PERCEPTION_OK")
	put("Damage",false)
	put("Bots",1)
	start(4)
	elapsed=1.
	actions[14]=true
	actions[10]=true
	actions[0]=true
	_process(.32)
	assert(not sprinting and zoomed and not fair() and squad.director.order(0).duel)
	maps.reset()
	maps.entries.clear()
	maps.persist()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(saved))
	start(1)
	assert(custom==null)
	print("TEN_ADS_MOVEMENT_MAP_IO_ROLES_OK")

func verify_room_menu():
	put("Bot level",4)
	for id in [1,6]:
		tab(id)
		var count=0
		for item in ui.find_children("*","Label",true,false):
			if item.text=="AI đối thủ":count+=1
		assert(count==int(id==6))
		if id==1:restore_tab({"Seconds":[],"Speed":[],"Size":[],"Bot ms":[],"Target":[],"Head only":[],"Adaptive":[],"WASD":[]})
	assert(opt("Bot level")==4)
	start(4)
	assert(course.skill==4)
	room.open()
	assert(not room.active())
	print("ROOM_SETTINGS_011_OK")

func verify_stealth():
	put("Volume",.3)
	for n in ["stone","grass","land","skid","swing","slash"]:
		assert(radio.effects[n]!=null and radio.effects[n].get_length()>.1)
	var floor_data=preload("res://map_data.gd").new()
	var doc=JSON.parse_string(FileAccess.get_file_as_string("res://examples/harbor.json"))
	doc.surfaces=[[-2,4,4,4,"grass"]]
	assert(floor_data.validate(JSON.stringify(doc))=="")
	assert(Travel.surface(2,Vector3(0,0,6),floor_data.surfaces)=="grass")
	assert(Travel.surface(2,Vector3(4,0,6),floor_data.surfaces)=="stone")
	doc.surfaces=[[0,0,-1,2,"grass"]]
	assert(floor_data.validate(JSON.stringify(doc))!="")
	var m=Travel.new()
	assert(m.landed(false) and not m.landed(true))
	m.quiet_jump=true
	assert(not m.landed(false) and m.landed(false))
	assert(not m.step(.01,true,Vector3.ZERO,true,true))
	m.step(.01,false,Vector3.ZERO,true,true)
	assert(m.step(.01,true,Vector3.RIGHT*5,true,true))
	var initial=m.velocity()
	m.step(.2,true,Vector3.LEFT*5,true,true)
	assert(m.velocity().x>0 and m.velocity().x<initial.x)
	assert(not m.step(.5,true,Vector3.RIGHT*5,true,true) and m.remaining==0)
	assert(Blade.power(0,1.7,false)==100 and Blade.power(1,1.7,true)==100)
	assert(Blade.power(1,1.7,false)==55 and Blade.power(1,.8,false)==100)
	put("Damage",true)
	put("Bots",1)
	put("Waves",false)
	put("Zone",1)
	start(4)
	elapsed=1.
	var c=squad.units[0]
	var f=c.fight
	c.set_phase(c.Phase.AIM)
	c.actor.position=cam.position+Vector3.FORWARD*1.3
	c.actor.rotation.y=PI
	assert(not c.can_see())
	radio.foley(c.actor,"sprint",1.)
	assert(c.actor.get_node("Footfall").max_distance==32.)
	radio.foley(c.actor,"sneak",1.)
	assert(is_equal_approx(c.actor.get_node("Footfall").max_distance,.85))
	c.actor.rotation.y=0.
	c.known=cam.position
	c.solution=cam.position
	c.locked_at=0
	c.animate(.05)
	var rounds_before=f.bot_ammo.duplicate()
	c.discharge()
	assert(c.blade.time>0 and f.player.hp==0 and f.bot_ammo==rounds_before)
	f.reset_player()
	assert(respawn_time>0 and entrance!=null)
	_process(1.36)
	assert(entrance==null and respawn_time==0.)
	squad.loss_timer=0.
	c.set_phase(c.Phase.RUN)
	c.actor.position=cam.position+Vector3.FORWARD*3.
	c.route=PackedVector2Array([c.anchor()+Vector2(0,2)])
	c.momentum=5.
	c.bot_ground_velocity=Vector2.DOWN*5.
	c.last_step=Vector2.DOWN
	c.duck=true
	c.dodge=.25
	c.follow(.04)
	assert(c.glide.remaining>0 and c.anchor().y>base_pos.z-3.)
	c.glide.remaining=0.
	c.set_phase(c.Phase.AIM)
	for fighter in [f.player,f.enemy]:
		fighter.hurt(4,2,Blade.power(4,.6,true))
		fighter.step(.2)
		assert(fighter.hp==64 and fighter.fold()>.99 and fighter.speed_scale()<.05)
	move_player(.2,Vector2.ZERO,false,false,0)
	c.animate(.2)
	assert(cam.position.y<.85 and c.actor.position.y<.9)
	for fighter in [f.player,f.enemy]:
		fighter.step(1.)
		assert(fighter.fold()==0 and fighter.limp())
	move_player(.2,Vector2.ZERO,false,false,0)
	c.actor.position=cam.position+Vector3.FORWARD*1.3
	cam.rotation=Vector3.ZERO
	cooldown=0.
	var ammo=gear.ammo.duplicate()
	var key_event=InputEventKey.new()
	key_event.keycode=key(16)
	key_event.pressed=true
	_input(key_event)
	pose_weapon(.1)
	assert(blade.time>0 and not blade.drawn and f.enemy.hp==0 and gear.ammo==ammo)
	blade.step(.65)
	pose_weapon(.1)
	assert(not blade.active() and not blade.model.visible)
	finish()
	print("STEALTH_SURFACES_LANDING_SLIDE_FOLD_MELEE_OK")
	# A disposable sound fixture exercises the same decoder as a local recording.
	var id="Test_Aim123"
	var name="af_"+str(Time.get_ticks_usec())+"_test.wav"
	var folder=ProjectSettings.globalize_path("res://music")
	var existed=DirAccess.dir_exists_absolute(folder)
	DirAccess.make_dir_recursive_absolute(folder)
	var path=folder.path_join(name)
	assert(not FileAccess.file_exists(path))
	assert(DirAccess.copy_absolute(ProjectSettings.globalize_path("res://sound/laser.wav"),path)==OK)
	radio.tracks.append({"file":name,"title":id})
	tab(5)
	var field=radio.url
	field.text="https://youtu.be/"+id
	field.text_changed.emit(field.text)
	DirAccess.remove_absolute(path)
	if not existed:DirAccess.remove_absolute(folder)
	assert(radio.index==radio.tracks.size() and radio.speaker.stream!=null and radio.speaker.stream==radio.stereo.stream)
	# Keep the test clip alive even on slow headless renders.
	radio.stereo.stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
	radio.stereo.stream.loop_end=radio.stereo.stream.get_length()*radio.stereo.stream.mix_rate
	await get_tree().physics_frame
	await get_tree().physics_frame
	key_event.keycode=KEY_F7
	assert(radio.shortcut(key_event))
	assert(radio.speaker.stream_paused and radio.stereo.stream_paused)
	key_event.shift_pressed=true
	var level=radio.music_level
	radio.shortcut(key_event)
	assert(is_equal_approx(level-.05,radio.music_level))
	key_event.keycode=KEY_F8
	radio.shortcut(key_event)
	assert(is_equal_approx(level,radio.music_level))
	radio.remove(radio.index)
	print("RADIO_LOCAL_ID_3D_OK")
