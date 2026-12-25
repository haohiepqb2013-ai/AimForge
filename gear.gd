extends RefCounted

const Attachments=preload("res://attachments.gd")
const IRON_ADS_DEPTH=[-.46,-.35,-.38,-.39,-.42,-.37]
const REFLEX_ADS_DEPTH=[-.43,-.31,-.33,-.35,-.36,-.33]
const SCOPE_EYE_RELIEF=.037
const VIEWMODEL_LAYER=1<<17
var parts=Vector3i.ZERO
var scope_feed: SubViewport
var scope_camera: Camera3D
var scope_glass: ShaderMaterial
var scoped_cue: Label
var scoped_cue_y=0.
var lamp: SpotLight3D
var lamp_on=false
var reflex_glass: ShaderMaterial

func reflex_glass_material() -> ShaderMaterial:
	if not reflex_glass:
		reflex_glass=g.material_for(g.make_shader(Attachments.REFLEX_GLASS))
	return reflex_glass

func attachments_menu(id: int):
	g.shell(5,"")
	g.label("Phụ kiện vũ khí",80,103,32)
	g.btn("←  Vũ khí",80,625,205,g.settings,true)
	var selected=Attachments.selected(g.cfg,id)
	attachment_picker("Vũ khí",138,g.GUNS,id,attachments_menu)
	attachment_picker("Thước ngắm / ống ngắm",211,Attachments.OPTICS,selected.x,save_attachment.bind(id,0))
	attachment_picker("Nòng",284,Attachments.BARRELS,selected.y,save_attachment.bind(id,1))
	attachment_picker("Đèn gắn súng",357,["Tháo", "Gắn"],selected.z,save_attachment.bind(id,2))
	attachment_picker("Bot tập luyện và Vượt ải",430,["Súng cơ bản", "Tự chọn theo vai trò"],g.opt("Bot attachments"),save_bot_attachments.bind(id))
	var barrel=selected.y
	g.label("Thời gian vào ADS %d%%  •  Độ giật %d%%  •  Tán đạn SG8 %d%%"%[roundi(Attachments.ADS_TIME[barrel]*100),roundi(Attachments.RECOIL[barrel]*100),roundi(Attachments.SPREAD[barrel]*100)],91,508,17,g.INK)
	g.label("Chớp đầu nòng %d%%  •  %s bật/tắt đèn trong trận"%[roundi(Attachments.FLASH[barrel]*100),g.key_label(g.key(g.LAMP_KEY))],91,540,17,g.DIM)
	g.label("Phụ kiện áp dụng cho tập luyện và Vượt ải offline.",91,574,17,g.DIM)

func attachment_picker(caption,y,choices,value,callback):
	g.label(caption,90,y+15,18)
	var picker=OptionButton.new()
	for choice in choices:picker.add_item(choice)
	picker.select(value)
	picker.position=Vector2(505,y)
	picker.size=Vector2(390,49)
	picker.item_selected.connect(callback)
	g.ui.add_child(picker)

func save_attachment(value,id,slot):
	var selected=Attachments.selected(g.cfg,id)
	selected[slot]=value
	g.cfg.set_value("attachments",str(id),selected)
	g.save()
	attachments_menu(id)

func save_bot_attachments(value,id):
	g.put("Bot attachments",value)
	attachments_menu(id)

func fitted_optics(ads: float):
	if is_instance_valid(scope_feed):
		var alignment=smoothstep(.45,1.,ads)
		var active=alignment>.02 and g.weapon.visible
		var update=SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
		if scope_feed.render_target_update_mode!=update:scope_feed.render_target_update_mode=update
		scope_glass.set_shader_parameter("eye_alignment",alignment if active else 0.)
		if active:
			scope_camera.global_transform=g.cam.global_transform
			var power=2. if parts.x==2 else 4.
			var ratio=tan(deg_to_rad(g.hip_fov())*.5)/1.257
			scope_camera.fov=rad_to_deg(2.*atan(Attachments.EYEPIECE_DIAMETER*g.WEAPON_VIEW_SCALE*ratio/(2.*SCOPE_EYE_RELIEF*power)))
		if active and is_instance_valid(g.cue) and not is_instance_valid(scoped_cue):
			scoped_cue=g.cue
			scoped_cue_y=scoped_cue.position.y
			scoped_cue.position.y=66.
		elif not active:restore_scope_cue()
	if is_instance_valid(lamp):lamp.visible=lamp_on and g.playing and g.weapon.visible and not g.blade.active()

func stop_scope():
	restore_scope_cue()
	if is_instance_valid(scope_feed):
		scope_feed.render_target_update_mode=SubViewport.UPDATE_DISABLED
		scope_glass.set_shader_parameter("eye_alignment",0.)

func restore_scope_cue():
	if is_instance_valid(scoped_cue):scoped_cue.position.y=scoped_cue_y
	scoped_cue=null

func mount_accessories(id):
	if parts==Vector3i.ZERO:return
	var holder=Attachments.build_visual(g,g.weapon,id,parts)
	if parts.x>=2:
		var glass=holder.get_node("ScopeBody/Eyepiece")
		scope_glass=glass.material_override
		scope_feed=SubViewport.new()
		scope_feed.name="ScopeFeed"
		var resolution=[256,384,512,640][int(g.opt("Quality"))]
		scope_feed.size=Vector2i(resolution,resolution)
		scope_feed.world_3d=g.cam.get_world_3d()
		scope_feed.gui_disable_input=true
		scope_feed.render_target_update_mode=SubViewport.UPDATE_DISABLED
		g.weapon.add_child(scope_feed)
		scope_camera=Camera3D.new()
		scope_camera.keep_aspect=Camera3D.KEEP_WIDTH
		scope_camera.cull_mask=g.cam.cull_mask & ~VIEWMODEL_LAYER
		scope_camera.environment=g.cam.environment
		scope_camera.near=.07
		scope_camera.far=g.cam.far
		scope_feed.add_child(scope_camera)
		scope_camera.current=true
		scope_glass.set_shader_parameter("scope_view",scope_feed.get_texture())
	if parts.z:
		lamp=SpotLight3D.new()
		lamp.spot_range=19.
		lamp.spot_angle=23.
		lamp.light_energy=2.2
		lamp.visible=false
		g.weapon.add_child(lamp)
		lamp.position=Vector3(.092,.006,-g.MUZZLES[id]*.63-.082)

const ARM_SURFACE="""
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform int quality;
uniform float flash_strength;
uniform vec3 bounce;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
varying vec3 local;

void vertex(){ local=VERTEX; }

void fragment(){
	vec3 color=COLOR.rgb;
	if(quality>0){
		vec3 normal=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
		vec3 view=normalize(-VERTEX);
		normal*=dot(normal,view)<0.0?-1.0:1.0;
		float light=max(dot(normal,normalize(vec3(-.42,.69,.59))),0.0);
		float edge=pow(1.0-max(dot(normal,view),0.0),2.0);
		color=color*(.78+.33*light)+bounce*.026*edge;
		if(quality>=2){
			vec2 uv=vec2(local.z+local.x*.71,local.y+local.x*.28);
			float fabric=1.0-smoothstep(.03,.14,COLOR.r-COLOR.b);
			float grain_value=texture(grain,uv*22.0).r;
			vec2 wave=uv*(quality==3?530.0:190.0);
			float fade=1.0-smoothstep(.25,2.5,max(fwidth(wave.x),fwidth(wave.y)));
			float weave=sin(wave.x)*sin(wave.y)*fade;
			float ribs=sin(wave.x*.27)*fade;
			color*=.81+.38*grain_value+fabric*(weave*(quality==3?.29:.17)+ribs*.12);
			if(quality==3){
				float spec=pow(max(dot(normal,normalize(view+vec3(-.42,.69,.59))),0.0),16.0);
				color+=mix(vec3(.095,.084,.068),vec3(.034,.047,.059),fabric)*spec;
				color+=bounce*.082*edge;
			}
		}
	}
	ALBEDO=color+vec3(.30,.132,.014)*flash_strength*smoothstep(0.0,.52,-local.z);
}
"""

var arm_shader: Shader
var arm_material: ShaderMaterial
var receiver_material: ShaderMaterial
var receiver_cap: MeshInstance3D
var receiver_sections={}
var receiver_section=-1
const RECEIVER_CUT_STEPS=16
var inspect_left=0.

func inspect_weapon():
	if g.opt("Gun") and not pulse() and not training and not menu and not busy() and not g.unavailable() and not g.blade.active() and g.ads<.05:
		inspect_left=1.55

func pose_inspection(dt):
	if busy() or g.zoomed or g.blade.active() or g.climb_weight>0.:
		inspect_left=0.
	if inspect_left<=0.:return
	inspect_left=maxf(0.,inspect_left-dt)
	var phase=1.-inspect_left/1.55
	var turn=smoothstep(0.,.28,phase)*(1.-smoothstep(.59,1.,phase))
	g.weapon.position+=Vector3(-.038,-.018,-.024)*turn
	g.weapon.rotation+=Vector3(.15,-.68,-.47)*turn

func configure_arms(bounce: Vector3):
	if not arm_shader:arm_shader=g.make_shader(ARM_SURFACE)
	arm_material=g.material_for(arm_shader)
	arm_material.set_shader_parameter("quality",g.opt("Quality"))
	arm_material.set_shader_parameter("grain",g.grain_map)
	arm_material.set_shader_parameter("bounce",bounce)

func pose_receiver(ads: float,flash: float):
	if not receiver_material:return
	var cut=smoothstep(.49,.93,ads)
	var limit=lerpf(.42,-.043,cut)
	if is_instance_valid(receiver_cap):
		var section=roundi(cut*RECEIVER_CUT_STEPS)
		limit=lerpf(.42,-.043,float(section)/RECEIVER_CUT_STEPS)
		if section!=receiver_section:
			receiver_section=section
			receiver_cap.mesh=receiver_section_mesh(g.rig.mesh,section,limit)
			receiver_cap.visible=receiver_cap.mesh!=null
	receiver_material.set_shader_parameter("rear_limit",limit)
	receiver_material.set_shader_parameter("flash_strength",flash)

func receiver_section_mesh(source: ArrayMesh,section: int,limit: float) -> ArrayMesh:
	if section==0:return null
	var key="%d/%d"%[source.get_instance_id(),section]
	if receiver_sections.has(key):return receiver_sections[key]
	var points=PackedVector2Array()
	for surface_index in range(source.get_surface_count()):
		var arrays=source.surface_get_arrays(surface_index)
		var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
		var indexed=not indices.is_empty()
		var vertex_count=indices.size() if indexed else vertices.size()
		for start in range(0,vertex_count,3):
			for edge in range(3):
				var first=start+edge
				var second=start+(edge+1)%3
				var a=vertices[indices[first] if indexed else first]
				var b=vertices[indices[second] if indexed else second]
				if (a.z>=limit)==(b.z>=limit):continue
				var point=a.lerp(b,(limit-a.z)/(b.z-a.z))
				points.append(Vector2(point.x,point.y))
	var mesh: ArrayMesh
	if points.size()>=3:
		var outline=Geometry2D.convex_hull(points)
		if outline.size()>3:
			outline.remove_at(outline.size()-1)
			var triangles=Geometry2D.triangulate_polygon(outline)
			if not triangles.is_empty():
				var cap=SurfaceTool.new()
				cap.begin(Mesh.PRIMITIVE_TRIANGLES)
				cap.set_color(Color("303944"))
				cap.set_normal(Vector3.BACK)
				for index in triangles:
					var point=outline[index]
					cap.add_vertex(Vector3(point.x,point.y,limit+.00035))
				mesh=cap.commit()
	receiver_sections[key]=mesh
	return mesh
# Round-local magazines, animated swap/reload, and the continuous tracking emitter.
const CAP=[15,32,30,12,5,8]
const SECS=[1.14,1.42,1.56,1.75,2.08,2.35]
const CHANGE=[.31,.36,.42,.46,.53,.48]
const GRIP=[.066,.334,.408,.45,.48,.408]
var g
var ammo=[]
var mag
var visual_weapon
var first_person
var visual_pool
var pooled={}
const GunRig=preload("res://weapon_rig.gd")
const ViewArms=preload("res://view_arms.gd")

func prepare_visuals():
	if not is_instance_valid(visual_pool):
		visual_pool=Node3D.new()
		visual_pool.name="VisualPool"
		visual_pool.visible=false
		g.add_child(visual_pool)
	for id in CAP.size():
		if not pooled.has(id):
			var model=GunRig.mount(visual_pool,id)
			if model:pooled[id]=model
	if g.visual("Models") and not is_instance_valid(first_person):
		first_person=ViewArms.create(visual_pool)

func park_visuals():
	if not is_instance_valid(visual_pool):return
	if is_instance_valid(visual_weapon) and visual_weapon.get_parent()==g.weapon:
		visual_weapon.reparent(visual_pool,false)
	visual_weapon=null
	if is_instance_valid(first_person) and first_person.get_parent()==g.weapon:
		first_person.reparent(visual_pool,false)

func equip_visual(id):
	prepare_visuals()
	var node=pooled.get(id)
	if not is_instance_valid(node):return null
	node.reparent(g.weapon,false)
	node.transform=Transform3D.IDENTITY
	node.pose(1.,0.,false)
	return node

func embedded_sights():
	return is_instance_valid(visual_weapon) and (g.active_weapon in [0,1,2] or visual_weapon.sketchfab)

func attach_arms():
	if not g.visual("Models"):return
	prepare_visuals()
	if not is_instance_valid(first_person):return
	if first_person.get_parent()!=g.weapon:first_person.reparent(g.weapon,false)
	first_person.transform=Transform3D.IDENTITY
	first_person.visible=true

func update_arms():
	if not is_instance_valid(first_person) or first_person.get_parent()!=g.weapon:return
	first_person.drive(g.active_weapon,g.hands,support,visual_weapon)
	g.hands.visible=false
	support.visible=false

var empty
var support
var target=-1
var swapped=false
var changing=0.0
var duration=0.0
var loading=0.0
var pop=[]
var items=[]
var menu=false
var status
var bar
var tipline
var title
var rays=[]
var dot
var lock=false
var streak=0.0
var best=0.0
var training=false

func _init(game):
	g=game
func enabled():
	return g.mode in [0,2,4]
func pulse():
	return g.mode==1 or (g.mode==3 and (g.lab.is_tracking() or g.lab.laser_ready))
func busy():
	return loading>0 or changing>0
func fresh():
	ammo=CAP.duplicate()
	menu=false
	pop.clear()
	items.clear()
	loading=0
	changing=0
	duration=0
	target=-1
	streak=0
	best=0
	lock=false
	training=g.mode==3
	rays.clear()
	if training or g.mode==1:
		for j in 2:
			var ray=g.mesh(g.arena,Vector3.ZERO,Vector3.ONE,Color.WHITE,false,true)
			ray.visible=false
			ray.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if j==0:
				var mat=ray.mesh.material
				mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
				mat.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
			rays.append(ray)
		dot=g.mesh(g.arena,Vector3.ZERO,Vector3.ONE,Color.WHITE,true,true)
		dot.visible=false
	equip(2 if pulse() else (0 if training else int(g.opt("Weapon"))))
func restart_lab():
	pop.clear()
	items.clear()
	ammo=CAP.duplicate()
	changing=0.
	loading=0.
	menu=false
	training=true
	streak=0.
	best=0.
	lock=false
	for beam in rays:beam.visible=false
	dot.visible=false
	equip(0)
func pose_anchor():
	var node=Node3D.new()
	g.weapon.add_child(node)
	return node

func equip(id):
	inspect_left=0.
	receiver_material=null
	receiver_cap=null
	receiver_section=-1
	stop_scope()
	scope_feed=null
	scope_camera=null
	scope_glass=null
	lamp=null
	park_visuals()
	g.wipe(g.weapon)
	g.active_weapon=id
	g.last_scope=int(g.opt("Laser scope")) if pulse() and not training else 0
	parts=Attachments.selected(g.cfg,id) if not g.online() and g.mode!=3 and not pulse() else Vector3i.ZERO
	g.cam.set_meta("gun_id",id)
	var n=str(2 if id==5 else id)
	var premium=g.ultra.active
	var prefix="u" if premium else ""
	# Acquire the already-instantiated model before creating visual nodes.
	visual_weapon=equip_visual(id) if not pulse() and g.visual("Weapons") else null
	attach_arms()
	var has_arms=is_instance_valid(first_person) and first_person.get_parent()==g.weapon
	if visual_weapon:
		g.rig=pose_anchor()
		g.moving_part=pose_anchor()
		mag=pose_anchor()
		empty=pose_anchor()
	else:
		g.rig=g.art(g.weapon,"pulse",g.weapon_mat) if pulse() else weapon_piece(g.weapon,id,"body",premium,g.weapon_mat)
		if id>0 and not pulse() and g.mode!=3:
			receiver_material=g.weapon_mat.duplicate()
			g.rig.material_override=receiver_material
			if id in [1,2,5]:
				receiver_cap=MeshInstance3D.new()
				receiver_cap.name="ADSReceiverCap"
				receiver_cap.material_override=g.weapon_mat
				receiver_cap.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				g.rig.add_child(receiver_cap)
			pose_receiver(0.,0.)
		g.moving_part=weapon_piece(g.weapon,id,"cycle",premium,g.weapon_mat)
		g.moving_part.visible=not pulse()
		mag=weapon_piece(g.weapon,id,"mag",premium,g.weapon_mat)
		empty=weapon_piece(g.weapon,id,"mag",premium,g.weapon_mat)
	g.hands=pose_anchor() if has_arms else g.art(g.weapon,prefix+"grip"+n,arm_material)
	support=pose_anchor() if has_arms else g.art(g.weapon,prefix+"support"+n,arm_material)
	mag.visible=not pulse() and not visual_weapon
	empty.visible=false
	if embedded_sights():
		g.last_scope=0
	elif pulse():
		g.art(g.weapon,"lens"+str(g.last_scope),g.weapon_mat)
		g.ultra.glass(g.last_scope)
	else:mount_accessories(id)
	g.burst=g.art(g.weapon,"flash")
	g.burst.position.z=-g.MUZZLES[id]-Attachments.MUZZLE_EXTRA[parts.y]
	if visual_weapon:
		g.burst.position=visual_weapon.socket()
		mag.visible=false
	if is_instance_valid(scope_feed):
		for visual in g.weapon.find_children("*","VisualInstance3D",true,false):
			visual.layers=VIEWMODEL_LAYER
	g.burst.visible=false
	g.fx_age=1.0
	g.fire_light=0
	g.weapon_mat.set_shader_parameter("flash_strength",0.)
	arm_material.set_shader_parameter("flash_strength",0.)
	g.ads=0.
	g.zoomed=false
	g.cam.fov=g.hip_fov()
	if is_instance_valid(g.reticle):
		g.reticle.queue_redraw()
func hud():
	g.panel(18,641,485,61,Color(.021,.043,.073,.89)).z_index=2
	title=g.label("",34,649,16,g.INK)
	tipline=g.label("",34,674,14,g.DIM)
	title.z_index=3
	tipline.z_index=3
	g.panel(18,700,485,3,Color("263449")).z_index=2
	bar=g.panel(18,700,1,3,g.accent)
	bar.z_index=3
	if enabled():
		pop.append(g.panel(828,191,398,396,Color("09131efa")))
		pop.append(g.panel(828,191,4,396,g.accent))
		pop.append(g.label("ĐỔI SÚNG",852,207,18,g.accent))
		pop.append(g.label("Lượt tập vẫn tiếp tục",1036,209,14,g.DIM))
		for i in CAP.size():
			var b=g.btn("",851,244+49*i,353,choose.bind(i),false,43)
			b.alignment=HORIZONTAL_ALIGNMENT_LEFT
			items.append(b)
			pop.append(b)
		pop.append(g.label("Phím 1–6 hoặc chọn bằng chuột     •     Esc đóng",852,548,14,g.DIM))
		for n in pop:
			n.visible=false
			n.z_index=12
	refresh()
func refresh():
	var id=g.active_weapon
	var frac=1.0
	var info=""
	var note=""
	if training and g.lab.part==1:
		info="TRACKING     /     Chuẩn bị laser"
		note="Giữ nút bắn và đưa tia laser theo bia."
		frac=1.-g.clock
	elif pulse():
		info=("LASER     /     LOCK" if lock else "LASER     /     TÌM MỤC TIÊU")+"     •     %.1f s liên tục"%streak
		note="Giữ nút bắn và bám tâm     •     Kỷ lục lượt này   %.1f s"%best
		frac=clampf(streak/3.,0.,1.)
	elif training:
		info="FLICK     /     Bắn từng bia"
		note="Không giới hạn đạn     •     Esc tạm dừng"
	else:
		info="%s     %02d / %02d"%[g.GUNS[id],ammo[id],CAP[id]]
		note="%s chọn súng   •   %s nạp đạn   •   %s soi súng"%[g.key_label(g.key(11)),g.key_label(g.key(12)),g.key_label(g.key(g.INSPECT_KEY))]
		frac=float(ammo[id])/CAP[id]
		if loading>0:
			info+="      Nạp đạn  %.1f s"%loading
			frac=1.-loading/SECS[id]
		elif changing>0:
			info="Đang đổi    /    "+g.GUNS[target]
			frac=1.-changing/duration
		elif ammo[id]<=0:
			info+="    Hết đạn"
	if g.blade.active():
		info="DAO    /    1,85 m"
		note="Chuột trái chém   •   %s cất dao"%g.key_label(g.key(15))
	if title.text!=info: title.text=info
	if tipline.text!=note: tipline.text=note
	title.modulate=g.accent if lock else Color.WHITE
	bar.size.x=485.*frac
func show_menu(open):
	if not enabled():return
	menu=open
	g.actions.clear()
	for n in pop:n.visible=menu
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if menu else Input.MOUSE_MODE_CAPTURED
	if menu:
		for j in CAP.size():
			items[j].text="   %d     %-20s     %02d / %02d"%[j+1,g.GUNS[j],ammo[j],CAP[j]]
			items[j].modulate=g.accent if j==g.active_weapon else Color.WHITE
func choose(id):
	if not g.online() and g.training and g.training.drill=="peek":
		if menu:show_menu(false)
		return
	if not g.online():g.blade.drawn=false
	if menu:show_menu(false)
	if g.online():
		g.room.game.action("gun",id)
		return
	if g.combat() and g.course.fight.player.backup:
		g.course.fight.say("Chỉ dùng P9 đến khi băng bó")
		return
	if not enabled() or g.unavailable() or (id==g.active_weapon and changing<=0):return
	loading=0.0
	if changing>0 and not swapped:
		target=id
		return
	g.radio.play("switch",.66)
	duration=CHANGE[id]
	changing=duration
	swapped=false
	target=id
func reload_mag():
	if g.blade.active():return
	if g.online():
		g.room.game.action("reload")
		return
	if not enabled() or g.unavailable() or busy() or ammo[g.active_weapon]>=CAP[g.active_weapon] or g.elapsed<0:return
	loading=SECS[g.active_weapon]
	g.radio.foley(g.cam,"out",.91)
	g.locked[10]=false
func handle(e,code):
	if code==g.key(g.LAMP_KEY):
		if e.pressed and parts.z:lamp_on=not lamp_on
		return true
	if code==g.key(g.INSPECT_KEY):
		if e.pressed and g.elapsed>=0.:inspect_weapon()
		return true
	if not enabled() or (g.unavailable() and not menu):return false
	if e is InputEventMouseButton and e.pressed and e.button_index in [4,5]:
		var id=target if changing>0 else g.active_weapon
		choose(posmod(id+(1 if e.button_index==5 else -1),CAP.size()))
		return true
	if code==g.key(11):
		if e.pressed:
			show_menu(not menu)
			g.get_viewport().set_input_as_handled()
		return true
	if menu:
		if e is InputEventKey and e.pressed:
			if code==KEY_ESCAPE:show_menu(false)
			elif code>=KEY_1 and code<=KEY_6:choose(code-KEY_1)
		return true
	if code==g.key(12):
		if e.pressed:reload_mag()
		return true
	return false
func consume():
	if not enabled():return true
	if g.unavailable() or busy() or menu:return false
	if ammo[g.active_weapon]<=0:
		if g.opt("Auto reload"):reload_mag()
		return false
	ammo[g.active_weapon]-=1
	return true
func step(dt):
	if not enabled():return
	if changing>0:
		changing=maxf(0.,changing-dt)
		if not swapped and changing<=duration*.51:
			swapped=true
			equip(target)
		if changing==0:target=-1
	elif loading>0:
		var old=loading
		loading=maxf(0.,loading-dt)
		var sec=SECS[g.active_weapon]
		if old>.32*sec and loading<=.32*sec:g.radio.foley(g.cam,"seat",.73)
		if old>.155*sec and loading<=.155*sec:g.radio.foley(g.cam,"rack",.81)
		if loading==0:ammo[g.active_weapon]=CAP[g.active_weapon]
	elif ammo[g.active_weapon]<=0 and g.cooldown<=0 and g.opt("Auto reload"):
		reload_mag()
func animate():
	g.hands.visible=true
	support.visible=true
	if pulse():
		g.burst.visible=false
		return
	var id=g.active_weapon
	support.position=g.hands.position
	support.rotation=Vector3.ZERO
	mag.position=Vector3.ZERO
	mag.rotation=Vector3.ZERO
	mag.visible=true
	empty.visible=false
	if changing>0:
		var a=sin(PI*changing/duration)
		g.weapon.position+=Vector3(.012,-.104,.034)*a
		g.weapon.rotation+=Vector3(-.62,.21,-.28)*a
	elif loading>0:
		var f=clampf(1.-loading/SECS[id],0.,1.)
		var pistol=id==0
		var lift=smoothstep(.008,.20,f)*(1.-smoothstep(.78,.995,f))
		var reach=smoothstep(.04,.215,f)
		var pull=smoothstep(.186,.362,f)
		var change=smoothstep(.39,.515,f)
		var align=smoothstep(.498,.652,f)
		var seat=smoothstep(.63,.724,f)
		var slap=sin(PI*clampf((f-.683)/.076,0.,1.))
		var rack=smoothstep(.764,.839,f)*(1.-smoothstep(.84,.891,f))
		var release=smoothstep(.862,.984,f)
		var sweep=[.43,.69,.76,.61,.54,.66][id]
		var yaw=[.24,.315,.33,.27,.224,.31][id]
		var tilt=Vector3(.22 if pistol else .30,yaw,-sweep)*lift
		tilt+=Vector3(.044*slap-.055*rack,-.056*pull*(1.-change),.077*align*(1.-release))
		g.weapon.rotation+=tilt
		g.weapon.position+=Vector3(-.02 if pistol else -.026,.009,-.006)*lift+Vector3(.0006,.0019,.004)*slap
		g.weapon.position.z+=.005*rack
		var stock=Vector3(-.045,-.101,-.017) if pistol else Vector3(-.042,-.17,-.205)
		var palm=Vector3(-.051,-.094,-.066) if pistol else Vector3(-.058,-.045,-GRIP[id])
		var path=Vector3(-.027,-.234,.064 if pistol else -.043)*pull
		var spent_t=maxf(0.,f-.308)*SECS[id]
		empty.visible=f>=.183 and f<.57
		empty.position=path+Vector3(-.33*spent_t,-2.74*spent_t*spent_t,.21*spent_t)
		empty.rotation=Vector3(pull*.115+spent_t*1.8,-.24*pull,-.105*pull-spent_t*2.2)
		mag.visible=f<.183 or f>.397
		var draw=Vector3(-.186,-.516,-.027).lerp(Vector3(-.012,-.191,.041 if pistol else -.037),align)
		if f>=.183 and f<.397:
			mag.position=path
		elif f>=.397:
			mag.position=draw*(1.-seat)+Vector3.UP*.004*slap
			mag.rotation=Vector3(.17,-.29,-.23)*(1.-align)
		var hold=stock+path
		hold=hold.lerp(stock+draw*(1.-seat),change)
		var wrist=palm.lerp(hold,reach)
		var bolt=Vector3(-.056,.006,-.088) if pistol else Vector3(-.094,.016,-.101)
		var grab=smoothstep(.722,.8,f)
		wrist=wrist.lerp(bolt+Vector3(.0,.008,.068*rack),grab)
		wrist=wrist.lerp(palm,release)
		var spin=Vector3(.11*pull*(1.-align),.1*reach,-.39*reach+.44*grab)*(1.-release)
		support.rotation=spin
		support.position=wrist-support.basis*palm
		g.moving_part.position.z+=rack*(.066 if pistol else .082)
	if visual_weapon:
		mag.visible=false
		empty.visible=false
		g.moving_part.visible=false
		visual_weapon.pose(g.fx_age,loading,g.opt("Flash"))

func trace(dt):
	var down=g.held(9)
	var hit=down and g.on_target()
	if hit!=lock:
		lock=hit
		if lock and g.radio.last_lock<=0.:
			g.radio.play("lock",.44)
			g.radio.last_lock=.34
		g.reticle.queue_redraw()
	if lock:
		streak+=dt
		best=maxf(best,streak)
		g.tracked+=dt
	else:
		streak=0
	for ray in rays:ray.visible=down
	dot.visible=down
	if not down:return
	var forward=-g.cam.global_basis.z
	var eye=g.cam.global_position
	var start=g.weapon.to_global(Vector3(0,0,-.756))
	if not g.weapon.visible or g.ads>.75:
		start=g.cam.to_global(Vector3(.007,-.018,-.113))
	var distance=42.
	if lock:
		var rel=g.bot.global_position-eye
		var z=forward.dot(rel)
		var rad=.24*g.bot.scale.x
		distance=z-sqrt(max(0.,rad*rad-(rel-forward*z).length_squared()))-.012
	else:
		for axis in 3:
			var d=forward[axis]
			if abs(d)<.0001:continue
			var boundary=Vector3(21.6,11.,11.) if d>0 else Vector3(-21.6,.02,-44.6)
			distance=minf(distance,(boundary[axis]-eye[axis])/d)
		if not g.free_zone():
			var pt=g.range_wall.intersects_segment(eye,eye+forward*distance)
			if pt!=null:distance=eye.distance_to(pt)-.01
	var end=eye+forward*maxf(.16,distance)
	var line=end-start
	var glow=Color("56ffd3") if lock else Color("ff6759")
	for i in 2:
		var width=.009 if i==0 else .0025
		rays[i].transform=Transform3D(Basis(Quaternion(Vector3.BACK,line.normalized())) * Basis.from_scale(Vector3(width,width,line.length())),(end+start)*.5)
		rays[i].mesh.material.albedo_color=Color(glow,.29) if i==0 else glow.lightened(.33)
	dot.position=end
	dot.scale=Vector3.ONE*clampf(distance*.009,.006,.16)
	dot.mesh.material.albedo_color=glow

var shotgun_meshes={}
var basic_meshes={}

func weapon_piece(parent,id,part,premium,material=null):
	if id==5 and shotgun_meshes.is_empty():build_shotgun_meshes()
	if id!=5 and not basic_meshes.has(id):build_classic_details(id)
	var meshes=shotgun_meshes if id==5 else basic_meshes[id]
	var piece: MeshInstance3D
	if id==5:
		piece=mesh_piece(parent,meshes[part],material)
	else:
		piece=g.art(parent,("u" if premium else "")+part+str(id),material)
	if part==("cycle" if id==0 else "body"):
		var irons=mesh_piece(piece,meshes.irons,material)
		irons.name="IronSights"
	var quality=int(g.opt("Quality")) if material else g.enemy_tier()
	if part=="body" and quality>=2:
		for layer in (["trim","details"] if premium else ["trim"]):
			var detail=mesh_piece(piece,meshes[layer],material)
			detail.name="ReceiverTrim" if layer=="trim" else "ReceiverHardware"
	return piece

func mesh_piece(parent,mesh: ArrayMesh,material) -> MeshInstance3D:
	var piece=MeshInstance3D.new()
	piece.mesh=mesh
	piece.material_override=material
	piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece)
	return piece

func shotgun_shape(surface,at: Vector3,size: Vector3,color: Color,rounded=false):
	var shape: PrimitiveMesh
	var basis=Basis.IDENTITY
	if rounded:
		shape=CylinderMesh.new()
		shape.top_radius=size.x*.5
		shape.bottom_radius=size.x*.5
		shape.height=size.z
		shape.radial_segments=12
		shape.rings=0
		basis=Basis(Vector3.RIGHT,PI*.5)
	else:
		shape=BoxMesh.new()
		shape.size=size
	var arrays=shape.get_mesh_arrays()
	var colors=PackedColorArray()
	for normal in arrays[Mesh.ARRAY_NORMAL]:
		colors.append(color.darkened(.16 if (basis*normal).y<-.2 else 0.))
	arrays[Mesh.ARRAY_COLOR]=colors
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	surface.append_from(mesh,0,Transform3D(basis,at))

func shotgun_bevel(surface,at: Vector3,size: Vector3,color: Color,bevel: float,taper=1.):
	var half=size*.5
	var rings=[]
	for i in range(4):
		var z=[-half.z,-half.z+bevel,half.z-bevel,half.z][i]
		var inset=bevel*.65 if i in [0,3] else 0.
		var x=half.x*(taper if i<2 else 1.)-inset
		var y=half.y-inset
		var corner=bevel*.8
		var profile=[Vector2(x-corner,y),Vector2(-x+corner,y),Vector2(-x,y-corner),Vector2(-x,-y+corner),Vector2(-x+corner,-y),Vector2(x-corner,-y),Vector2(x,-y+corner),Vector2(x,y-corner)]
		var ring=PackedVector3Array()
		for p in profile:ring.append(at+Vector3(p.x,p.y,z))
		rings.append(ring)
	var mesh=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(3):
		for j in range(8):
			var next=(j+1)%8
			mesh.set_color(color.lightened(.08) if j in [0,1,7] or i!=1 else color)
			for point in [rings[i][j],rings[i+1][j],rings[i+1][next],rings[i][j],rings[i+1][next],rings[i][next]]:
				mesh.add_vertex(point)
	for end in [0,3]:
		mesh.set_color(color.darkened(.12))
		for j in range(1,7):
			for point in [rings[end][0],rings[end][j],rings[end][j+1]]:mesh.add_vertex(point)
	mesh.generate_normals()
	mesh.index()
	surface.append_from(mesh.commit(),0,Transform3D.IDENTITY)

func iron_sights(body,front_z: float,base_y: float,rear_floor: float):
	var steel=Color("303840")
	var rise=.092-base_y
	shotgun_bevel(body,Vector3(0,base_y+rise*.5,front_z),Vector3(.013,rise,.026),steel,.003,.8)
	var base_top=.077
	shotgun_bevel(body,Vector3(0,(rear_floor+base_top)*.5,-.042),Vector3(.077,base_top-rear_floor,.042),steel,.003)
	for side in [-1.,1.]:
		shotgun_bevel(body,Vector3(side*.024,.083,-.042),Vector3(.029,.020,.035),steel,.004,.88)

func receiver_trim(surface,width: float,plate: Color):
	for side in [-1.,1.]:
		var x=side*width*.5
		shotgun_bevel(surface,Vector3(x,.024,-.083),Vector3(.013,.038,.13),plate,.004,.85)
		shotgun_shape(surface,Vector3(x+side*.007,.032,-.084),Vector3(.004,.009,.091),plate.lightened(.20))

func store_weapon_parts(body,cycle,mag_mesh,trim,details):
	var parts={}
	for data in [["body",body],["cycle",cycle],["mag",mag_mesh],["trim",trim],["details",details]]:
		var mesh=data[1].commit()
		mesh.surface_set_material(0,g.material_for(g.art_shader))
		parts[data[0]]=mesh
	return parts

func build_classic_details(id: int):
	var steel=Color("a2a8a8")
	var dark=Color("303b43")
	var accent=Color(["c0a566","6e9b9f","5b9e98","a67d5b","929cc7"][id])
	var irons=SurfaceTool.new()
	var trim=SurfaceTool.new()
	var details=SurfaceTool.new()
	for surface in [irons,trim,details]:surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var width=.104 if id==0 else .155
	var sight_z=minf(g.MUZZLES[id]-.028,.25 if id==0 else .35)
	iron_sights(irons,-sight_z,.060 if id==0 else .050,.059 if id==0 else .054)
	var y=-.043 if id==0 else .015
	for side in [-1.,1.]:
		var x=side*width*.48
		shotgun_bevel(trim,Vector3(x,y,-.151),Vector3(.014,.032,.102),dark,.004,.84)
		shotgun_shape(trim,Vector3(x+side*.008,y+.004,-.151),Vector3(.004,.009,.068),accent)
		for z in [-.109,-.193]:
			shotgun_bevel(details,Vector3(x+side*.01,y,z),Vector3(.010,.019,.019),steel,.003)
		for i in range(3):
			shotgun_shape(details,Vector3(x+side*.011,y-.004,-.131-i*.018),Vector3(.005,.012,.006),accent.lightened(.19))
	var meshes={}
	for pair in [["irons",irons],["trim",trim],["details",details]]:
		var mesh=pair[1].commit()
		mesh.surface_set_material(0,g.material_for(g.art_shader))
		meshes[pair[0]]=mesh
	basic_meshes[id]=meshes

func build_shotgun_meshes():
	var steel=Color("46515b")
	var dark=Color("202b34")
	var walnut=Color("734835")
	var bronze=Color("b48a57")
	var body=SurfaceTool.new()
	body.begin(Mesh.PRIMITIVE_TRIANGLES)
	shotgun_bevel(body,Vector3(0,-.003,-.15),Vector3(.145,.135,.34),steel,.024,.78)
	shotgun_bevel(body,Vector3(0,.059,-.17),Vector3(.104,.026,.295),dark,.006)
	shotgun_bevel(body,Vector3(0,.057,-.176),Vector3(.087,.031,.179),steel,.005)
	shotgun_bevel(body,Vector3(0,-.034,.127),Vector3(.093,.072,.249),dark,.015)
	shotgun_bevel(body,Vector3(0,-.071,.227),Vector3(.108,.128,.16),walnut,.021)
	shotgun_bevel(body,Vector3(0,-.075,.304),Vector3(.113,.136,.039),dark,.012)
	shotgun_bevel(body,Vector3(0,-.025,.239),Vector3(.119,.038,.158),steel,.011,.86)
	shotgun_bevel(body,Vector3(0,-.104,-.036),Vector3(.076,.115,.078),dark,.009)
	shotgun_shape(body,Vector3(0,.004,-.55),Vector3(.08,0,.58),steel,true)
	shotgun_shape(body,Vector3(0,-.055,-.52),Vector3(.057,0,.46),dark,true)
	shotgun_shape(body,Vector3(0,.005,-.801),Vector3(.093,0,.076),dark,true)
	shotgun_shape(body,Vector3(0,.005,-.823),Vector3(.097,0,.013),bronze,true)
	var irons=SurfaceTool.new()
	irons.begin(Mesh.PRIMITIVE_TRIANGLES)
	iron_sights(irons,-.745,.047,.057)
	for side in [-1.,1.]:
		shotgun_shape(body,Vector3(side*.073,.014,-.158),Vector3(.009,.035,.154),dark)
		shotgun_shape(body,Vector3(side*.078,.008,-.16),Vector3(.006,.009,.104),bronze)
		shotgun_bevel(body,Vector3(side*.055,-.072,.227),Vector3(.012,.061,.107),dark,.004,.80)
	var details=SurfaceTool.new()
	details.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trim=SurfaceTool.new()
	trim.begin(Mesh.PRIMITIVE_TRIANGLES)
	receiver_trim(trim,.145,dark)
	for i in range(6):
		shotgun_bevel(trim,Vector3(0,.074,-.24+i*.023),Vector3(.092,.013,.011),dark,.003)
	for side in [-1.,1.]:
		for z in [-.265,-.059]:
			shotgun_shape(details,Vector3(side*.075,.023,z),Vector3(.009,.023,.023),bronze)
		for i in range(5):
			shotgun_shape(details,Vector3(side*.075,-.036,-.23+i*.021),Vector3(.009,.016,.01),dark)
		for i in range(4):
			shotgun_shape(details,Vector3(side*.061,-.07,.198+i*.020),Vector3(.005,.033,.009),bronze.darkened(.38))
	for i in range(5):
		shotgun_shape(details,Vector3(0,-.12+i*.02,.323),Vector3(.102,.008,.01),steel)
	var cycle=SurfaceTool.new()
	cycle.begin(Mesh.PRIMITIVE_TRIANGLES)
	shotgun_bevel(cycle,Vector3(0,-.043,-.438),Vector3(.123,.106,.218),walnut,.018)
	for i in range(7):
		shotgun_bevel(cycle,Vector3(0,-.053,-.354-.028*i),Vector3(.125,.093,.011),dark,.003)
	shotgun_bevel(cycle,Vector3(-.077,.014,-.104),Vector3(.035,.029,.074),steel,.007)
	var mag_mesh=SurfaceTool.new()
	mag_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	shotgun_bevel(mag_mesh,Vector3(0,-.122,-.207),Vector3(.105,.12,.132),dark,.011)
	shotgun_bevel(mag_mesh,Vector3(0,-.177,-.207),Vector3(.112,.023,.14),steel,.006)
	shotgun_meshes=store_weapon_parts(body,cycle,mag_mesh,trim,details)
	var iron_mesh=irons.commit()
	iron_mesh.surface_set_material(0,g.material_for(g.art_shader))
	shotgun_meshes.irons=iron_mesh

static func pattern(axis,shot_seed=-1,spread=1.):
	var right=axis.cross(Vector3.UP).normalized()
	var up=right.cross(axis)
	var phase=0.
	if shot_seed<0:phase=randf()*TAU
	else:
		var rng=RandomNumberGenerator.new()
		rng.seed=shot_seed
		phase=rng.randf()*TAU
	var rays=[axis]
	for i in range(1,9):
		var a=phase+i*2.399963
		rays.append((axis+(right*cos(a)+up*sin(a))*.087*sqrt(i/8.)*spread).normalized())
	return rays

static func pellet(zone,distance):
	var scale=1.-.94*smoothstep(3.,16.,distance)
	return maxi(1,roundi([23.,14.,8.,8.,10.,10.][zone]*scale))
