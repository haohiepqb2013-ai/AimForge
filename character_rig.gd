extends Node3D
const Assets=preload("res://visual_assets.gd")
const Gun=preload("res://weapon_rig.gd")
const WeaponIK=preload("res://character_weapon_ik.gd")
const SKINS=["operator","militia","armored","gang"]
const TINT=["475547","8d6846","3b5064","683a38"]
const STATES=["idle","walk","run","crouch","low","jump","fall","land","slide","vault","mantle","limp_left","limp_right","down","death"]
const ZONES=["Head","","RightUpperArm","LeftUpperArm","RightUpperLeg","LeftUpperLeg"]
var game
var model
var skeleton
var tree
var player
var hand
var gun
var previous=""
var current_skin=-1
var detail=false
var full=false
var helmet
var parts={}
var jump_height=0.
var landing=0.
var previous_flash=0.
var flinch=""
var active_mask=-1
var last_time=0
var muzzle_fx
var legacy_nodes=[]
var skinned=false
var previous_feet=Vector3.ZERO
var rhythm=1.
var weapon_ik

func setup(c):
	game=c.g
	detail=game.visual("Models")==2
	full=game.visual("Animation")>0
	position.y=-1.60
	var b=c.fight.enemy
	if not apply_skin(b.skin,b.has_helmet):return false
	# Keep the legacy joints and visibility flags for mathematical rays and seating.
	legacy_nodes=[c.actor.get_child(0),c.joints[0][0],c.joints[1][0],c.joints[0][1],c.joints[1][1],c.joints[0][2],c.joints[1][2],c.limbs[0][0],c.limbs[0][1],c.limbs[1][0],c.limbs[1][1]]
	for source in legacy_nodes:
		source.visible=false
		source.set_meta("legacy_joint",true)
	return true

func apply_skin(skin_id,has_helmet):
	skin_id=clampi(skin_id,0,3)
	if current_skin==skin_id or (skinned and is_instance_valid(model)):
		current_skin=skin_id
		if helmet:helmet.visible=has_helmet
		return true
	var next=Assets.character(game.visual("GLB skin"))
	if not next:return false
	var nodes=next.find_children("*","Skeleton3D",true,false)
	if nodes.is_empty():
		next.free()
		return false
	var sk=nodes[0]
	for bone in ["Hips","Chest","Head","RightHand","LeftHand","RightUpperArm","LeftUpperArm","RightUpperLeg","LeftUpperLeg"]:
		if sk.find_bone(bone)<0:
			next.free()
			return false
	var lib=Assets.clips(next.get_path_to(sk))
	if not lib.has_animation("idle") or not lib.has_animation("walk0"):
		next.free()
		return false
	if model:model.free()
	model=next
	add_child(model)
	skeleton=sk
	parts.clear()
	current_skin=skin_id
	previous=""
	active_mask=-1
	gun=null
	muzzle_fx=null
	skinned=model.find_child("SWAT_Body",true,false)!=null
	helmet=model.find_child("Helmet",true,false)
	if helmet:helmet.visible=has_helmet
	var fabric=StandardMaterial3D.new()
	fabric.albedo_color=Color(TINT[skin_id])
	fabric.roughness=.82
	for m in model.find_children("*","MeshInstance3D",true,false):
		if str(m.name).begins_with("Detail"):m.visible=detail or skin_id==2
		if m.name in ["Jacket","Helmet","RightUpperArmMesh","LeftUpperArmMesh","RightUpperLegMesh","LeftUpperLegMesh"]:m.material_override=fabric
		if m.name=="Vest" and skin_id in [1,3]:m.material_override=fabric
		if not detail:m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var p=m.get_parent()
		if p is BoneAttachment3D:
			for zone in [0,2,3,4,5]:
				var side="Right" if zone%2==0 else "Left"
				var suffix=["Head"] if zone==0 else ([side+"UpperArm",side+"LowerArm",side+"Hand"] if zone<4 else [side+"UpperLeg",side+"LowerLeg",side+"Foot"])
				if p.bone_name in suffix:
					if not parts.has(zone):parts[zone]=[]
					if m!=helmet and m.visible:parts[zone].append(m)
	hand=BoneAttachment3D.new()
	skeleton.add_child(hand)
	hand.bone_name="RightHand"
	for bone_name in ["Head","LeftHand"]:
		var socket=BoneAttachment3D.new()
		socket.name="HeadSocket" if bone_name=="Head" else "LeftPalm"
		skeleton.add_child(socket)
		socket.bone_name=bone_name
	for old in model.find_children("*","AnimationPlayer",true,false):old.active=false
	player=AnimationPlayer.new()
	model.add_child(player)
	player.add_animation_library("",lib)
	weapon_ik=WeaponIK.new()
	weapon_ik.character=self
	weapon_ik.align_wrist=true
	weapon_ik.active=false
	skeleton.add_child(weapon_ik)
	if model.has_meta("original_skin_pose"):
		skeleton.move_child(model.get_meta("original_skin_pose"),-1)
	tree=null
	if full:build_tree()
	else:
		for side in ["Right","Left"]:
			for limb in ["UpperArm","LowerArm"]:
				var bone=sk.find_bone(side+limb)
				if bone>=0:sk.set_bone_pose_rotation(bone,Quaternion(Vector3.RIGHT,-.87))
	return true

func clip(key):
	var node=AnimationNodeAnimation.new()
	node.animation=key if player.has_animation(key) else "idle"
	return node

func point(space,key,pos):
	# 4.4 has only three arguments. Newer engines support stable named points.
	if space.get_method_argument_count("add_blend_point")>=4:
		space.call("add_blend_point",clip(key),pos,-1,StringName(key))
	else:space.add_blend_point(clip(key),pos)

func locomotion(key):
	var space=AnimationNodeBlendSpace2D.new()
	point(space,"idle" if key=="walk" else "crouch",Vector2.ZERO)
	for i in 8:point(space,key+str(i),Vector2.UP.rotated(PI*i/4.))
	return space

func filtered(node):
	node.filter_enabled=true
	for bone in ["Chest","Neck","Head","RightUpperArm","LeftUpperArm","RightLowerArm","LeftLowerArm","RightHand","LeftHand"]:
		node.set_filter_path(NodePath(str(model.get_path_to(skeleton))+":"+bone),true)

func build_tree():
	var graph=AnimationNodeBlendTree.new()
	var machine=AnimationNodeStateMachine.new()
	for key in STATES:
		machine.add_node(key,locomotion(key) if key in ["walk","low"] else clip(key))
	for key in STATES:
		if key=="idle":continue
		for pair in [["idle",key],[key,"idle"]]:
			var t=AnimationNodeStateMachineTransition.new()
			t.xfade_time=.09
			machine.add_transition(pair[0],pair[1],t)
	graph.add_node("Motion",machine)
	var aim=AnimationNodeBlendSpace1D.new()
	for i in 3:point(aim,["lower","hold","raise"][i],float(i-1))
	graph.add_node("Aim",aim)
	var layer=AnimationNodeBlend2.new()
	filtered(layer)
	graph.add_node("Upper",layer)
	graph.add_node("Cadence",AnimationNodeTimeScale.new())
	graph.connect_node("Cadence",0,"Motion")
	graph.connect_node("Upper",0,"Cadence")
	graph.connect_node("Upper",1,"Aim")
	var last="Upper"
	for key in ["reload","swing","grip","kick","hit_l","hit_r","hit_f","hit_b"]:
		var action=AnimationNodeBlend2.new() if key in ["reload","swing","grip"] else AnimationNodeOneShot.new()
		filtered(action)
		if action is AnimationNodeOneShot:
			action.fadein_time=.02
			action.fadeout_time=.06
			action.mix_mode=AnimationNodeOneShot.MIX_MODE_ADD
		graph.add_node(key,action)
		graph.add_node(key+"Clip",clip(key))
		graph.connect_node(key,0,last)
		graph.connect_node(key,1,key+"Clip")
		last=key
	graph.connect_node("output",0,last)
	tree=AnimationTree.new()
	model.add_child(tree)
	tree.anim_player=tree.get_path_to(player)
	tree.tree_root=graph
	tree.active=true

func react(axis):
	if not full:return
	var d=global_basis.inverse()*axis
	flinch=("hit_l" if d.x<0 else "hit_r") if absf(d.x)>absf(d.z) else ("hit_f" if d.z<0 else "hit_b")

func mask(body):
	var bits=body.severed if game.visual("Parts")==2 else (body.fatal_parts if game.visual("Parts")==1 else 0)
	if active_mask==bits:return
	active_mask=bits
	# SWAT has one weighted body mesh and combined headgear; do not distort it
	# by applying the old rigid-part scaling effect.
	if skinned:return
	for zone in [0,2,3,4,5]:
		var show_part=(bits&(1<<zone))==0
		for m in parts.get(zone,[]):m.visible=show_part
		var bone=skeleton.find_bone(ZONES[zone])
		skeleton.set_bone_pose_scale(bone,Vector3.ONE*(1. if show_part else .001))

func drive(c):
	var now=Time.get_ticks_usec()
	var dt=clampf((now-last_time)*.000001,0.,.1)
	last_time=now
	var b=c.fight.enemy
	apply_skin(b.skin,b.has_helmet)
	for legacy in legacy_nodes:
		if is_instance_valid(legacy):legacy.visible=false
	mask(b)
	var local=c.actor.basis.inverse()*Vector3(c.last_step.x,0,c.last_step.y)
	var direction=Vector2(-local.x,-local.z).normalized()
	var key="idle"
	var walking=c.moving_weight>.12
	if jump_height>.005 and c.visual_jump<=.005:landing=.13
	landing=maxf(0.,landing-dt)
	if b.hp<=0:key="death"
	elif c.climb_weight>.01:key="mantle" if c.rig_mantle else "vault"
	elif b.fold()>.1:key="down"
	elif c.glide.remaining>0:key="slide"
	elif c.visual_jump>.005:key="jump" if c.visual_jump>=jump_height else "fall"
	elif landing>0:key="land"
	elif c.crouched>.38:key="low" if walking else "crouch"
	elif walking:
		if full and b.injury:key="limp_left" if b.injury==1 else "limp_right"
		else:key="run" if c.sprinting else "walk"
	if model.has_meta("original_skin_pose"):
		model.get_meta("original_skin_pose").update_crouch(dt,key=="crouch" or key=="low",key=="low")
	if skinned:
		var step=c.actor.position-previous_feet
		previous_feet=c.actor.position
		var speed=clampf(Vector2(step.x,step.z).length()/maxf(dt,.001),0.,8.)
		var desired_rate=clampf(speed/(4.9 if c.sprinting else 2.3),.78,1.28) if walking and speed>.2 and key in ["walk","run","low"] else 1.
		rhythm=move_toward(rhythm,desired_rate,dt*2.4)
		if tree:tree.set("parameters/Cadence/scale",rhythm)
		else:player.speed_scale=rhythm
		rotation.z=lerp_angle(rotation.z,-c.actor.rotation.z*.16,1.-exp(-dt*9.))
	jump_height=c.visual_jump
	if key!=previous:
		if tree:tree.active=true
		else:player.active=true
		if full:
			var playback=tree.get("parameters/Motion/playback")
			if previous=="" or key in ["death","vault","mantle"] or previous=="death":playback.start(key)
			else:playback.travel(key)
		else:player.play("walk0" if key=="walk" else ("low0" if key=="low" else key),.09)
		previous=key
	if full:
		if key in ["walk","low"]:tree.set("parameters/Motion/"+key+"/blend_position",direction)
		tree.set("parameters/Upper/blend_amount",float(key!="death"))
		tree.set("parameters/Aim/blend_position",clampf(-c.rifle.rotation.x/.72,-1.,1.))
		tree.set("parameters/reload/blend_amount",float(c.fight.bot_reload>0 and b.hp>0))
		tree.set("parameters/swing/blend_amount",c.blade.arc() if c.blade.time>0 else 0.)
		tree.set("parameters/grip/blend_amount",c.climb_weight)
		if c.actor_flash>previous_flash:tree.set("parameters/kick/request",AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
		if flinch!="":
			tree.set("parameters/"+flinch+"/request",AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
			flinch=""
	if key=="death" and c.settled:
		if tree:tree.active=false
		else:player.active=false
	previous_flash=c.actor_flash
	if game.visual("Weapons") and c.fight.active_id>=0:
		if gun and gun.gun!=c.fight.active_id:
			gun.free()
			gun=null
			muzzle_fx=null
		if not gun and Assets.scene("weapons/"+str(c.fight.active_id)):
			gun=Gun.mount(hand,c.fight.active_id)
		if gun:
			gun.top_level=true
			c.fight.gun_holder.visible=false
			gun.visible=c.rifle.visible and not c.blade.active() and not (active_mask&4)
			gun.global_transform=c.fight.gun_holder.global_transform
			weapon_ik.is_left=b.left
			weapon_ik.use_support=not b.left and not b.backup and c.fight.bot_reload<=0.
			weapon_ik.active=gun.visible and b.hp>0 and b.drop<=0 and b.heal<=0 and c.climb_weight<=0.
			if model.has_meta("original_skin_pose"):
				var source_pose=model.get_meta("original_skin_pose")
				source_pose.gun=gun if weapon_ik.active else null
				source_pose.primary_left=b.left
				source_pose.support_hand=weapon_ik.use_support
			gun.pose(.065-c.actor_flash if c.actor_flash>0 else 1.,c.fight.bot_reload,game.opt("Flash"))
			if not muzzle_fx:muzzle_fx=game.art(gun,"flash")
			muzzle_fx.position=gun.socket()
			muzzle_fx.visible=c.muzzle.visible
			c.muzzle.visible=false
