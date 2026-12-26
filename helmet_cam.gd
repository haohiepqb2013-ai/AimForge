extends ColorRect
# One local feed per Co-op HUD. Layer 20 stays visible to the main camera.
const MAIN_ONLY=1<<19
const FEED_ONLY=1<<18
const PERIOD=1./20.
var target=0
var lost=0.
var next_frame=0.
var feed:SubViewport
var lens:Camera3D
var treatment_view
var picture:TextureRect
var title:Label
var live:Label
var signal_loss:Label
var hidden_parts=[]
var models=[]
var local_actor
var main_camera
var main_mask=0

class Scanlines extends Control:
	func _draw():
		for y in range(1,180,3):
			draw_rect(Rect2(0,y,320,1),Color(0,0,0,.085))
		for x in [7,313]:
			for y in [7,173]:
				var corner=Vector2(x,y)
				draw_line(corner,corner+Vector2(10 if x==7 else -10,0),Color(1,1,1,.65))
				draw_line(corner,corner+Vector2(0,10 if y==7 else -10),Color(1,1,1,.65))

func caption(at,width,font_size,tint):
	var item=Label.new()
	item.position=at
	item.size=Vector2(width,22)
	item.clip_text=true
	item.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	item.add_theme_font_size_override("font_size",font_size)
	item.add_theme_color_override("font_color",tint)
	item.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(item)
	return item

func setup(g):
	name="HelmetCam"
	visible=false
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	position=Vector2(920,74)
	size=Vector2(326,235)
	color=Color("09121c")
	z_index=4
	g.ui.add_child(self)
	feed=SubViewport.new()
	feed.size=Vector2i(320,180)
	feed.render_target_update_mode=SubViewport.UPDATE_DISABLED
	feed.audio_listener_enable_3d=false
	feed.audio_listener_enable_2d=false
	feed.gui_disable_input=true
	feed.world_3d=g.cam.get_world_3d()
	add_child(feed)
	lens=Camera3D.new()
	lens.environment=g.cam.environment
	lens.keep_aspect=Camera3D.KEEP_WIDTH
	lens.fov=90.
	lens.near=.025
	lens.far=g.cam.far
	main_camera=g.cam
	main_mask=g.cam.cull_mask
	lens.cull_mask=(main_mask & ~(1<<16) & ~MAIN_ONLY & ~g.gear.VIEWMODEL_LAYER) | FEED_ONLY
	feed.add_child(lens)
	lens.current=true
	picture=TextureRect.new()
	picture.position=Vector2(3,29)
	picture.size=Vector2(320,180)
	picture.mouse_filter=Control.MOUSE_FILTER_IGNORE
	picture.texture=feed.get_texture()
	add_child(picture)
	var lines=Scanlines.new()
	lines.mouse_filter=Control.MOUSE_FILTER_IGNORE
	lines.size=picture.size
	picture.add_child(lines)
	title=caption(Vector2(11,3),244,15,Color("e2f0f4"))
	live=caption(Vector2(263,3),60,13,Color("ff6964"))
	live.text="● LIVE"
	var hint=caption(Vector2(10,211),306,13,Color("a2bac8"))
	hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	hint.text="[%s]  Đổi/Tắt"%g.key_label(g.key(g.HELMET_KEY))
	signal_loss=caption(Vector2(3,108),320,17,Color("ffb483"))
	signal_loss.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	signal_loss.text="MẤT TÍN HIỆU"

func candidates(game):
	var ids=game.living()
	ids.erase(game.me.id)
	ids.sort()
	return ids

func cycle(game):
	var ids=candidates(game)
	var index=ids.find(target)+1
	select_target(ids[index] if index<ids.size() else 0)

func select_target(id):
	restore_layers()
	target=id
	next_frame=0.
	lost=0.
	visible=id!=0
	feed.render_target_update_mode=SubViewport.UPDATE_DISABLED
	live.visible=visible
	picture.visible=visible
	signal_loss.visible=false

func mask_model(model,layer):
	for part in model.find_children("*","VisualInstance3D",true,false):
		hidden_parts.append([part,part.layers])
		part.layers=layer

func restore_layers():
	if is_instance_valid(treatment_view):treatment_view.finish(0.)
	for pair in hidden_parts:
		if is_instance_valid(pair[0]):pair[0].layers=pair[1]
	hidden_parts.clear()
	models.clear()
	if is_instance_valid(local_actor):local_actor.visible=false
	if is_instance_valid(main_camera):main_camera.cull_mask=main_mask

func _exit_tree():
	restore_layers()

func tick(game,dt):
	if not target:return
	if game.watching or game.ended!="" or not game.me or game.me.body.hp<=0:
		select_target(0)
		return
	var g=game.g
	if not game.units.has(target) or game.units[target].body.hp<=0:
		if lost<=0:
			restore_layers()
			lost=1.
			picture.visible=false
			live.visible=false
			signal_loss.visible=true
			title.text="CAM  ·  —"
			feed.render_target_update_mode=SubViewport.UPDATE_DISABLED
		lost-=dt
		if lost>0:return
		var ids=candidates(game)
		select_target(ids.front() if not ids.is_empty() else 0)
		if not target:return
	next_frame-=dt
	if next_frame>0:return
	next_frame=PERIOD
	var pawn=game.units[target]
	# Refresh only when a weapon or knife is built. The viewer's own
	# third-person body must appear if the teammate looks back at them.
	var own=game.me.c
	var parts=[g.rig,g.blade.model,own.fight.gun_holder,own.blade.model,
		pawn.c.fight.gun_holder,pawn.c.blade.model,
		own.visual_rig.model if own.visual_rig else null,pawn.c.visual_rig.model if pawn.c.visual_rig else null,
		g.dressing_view.model if is_instance_valid(g.dressing_view) else null]
	if models!=parts:
		restore_layers()
		main_camera.cull_mask=main_mask & ~FEED_ONLY
		if is_instance_valid(g.dressing_view):g.dressing_view.view.cull_mask=main_camera.cull_mask
		local_actor=own.actor
		mask_model(local_actor,FEED_ONLY)
		mask_model(g.cam,MAIN_ONLY)
		mask_model(pawn.c.actor,MAIN_ONLY)
		models=parts
	local_actor.visible=true
	var eye=pawn.eye()
	var offset=Vector3(.055,.045,0).rotated(Vector3.UP,pawn.yaw)
	var mount=eye+offset
	if g.terrain:mount=g.terrain.lean(eye,mount)
	elif pawn.c.blocked(eye,mount):mount=eye
	lens.global_position=mount
	lens.rotation=pawn.view()
	if pawn.body.field_dressing and pawn.body.heal>0.:
		if not is_instance_valid(treatment_view):
			treatment_view=preload("res://dressing_view.gd").new()
			treatment_view.setup(g,lens,FEED_ONLY)
		treatment_view.pose(pawn.body.treatment_zone,pawn.body.treatment_progress(),g.Prone.from_depth(pawn.crouch)>.75,pawn.body.skin,pawn.body.severed,pawn.body.chest_contact)
	elif is_instance_valid(treatment_view):treatment_view.finish(PERIOD)
	title.text="CAM · %s · %d HP"%[game.scores[target][0].left(14),pawn.body.hp]
	feed.render_target_update_mode=SubViewport.UPDATE_ONCE
