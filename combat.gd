extends RefCounted
# Shared damage and movement rules, applied after a ray intersects a real hit volume.
const CHEST=[32,22,34,48,72,14]
const DRESS=.66
const FIELD_DRESS=5.4
const DressingView=preload("res://dressing_view.gd")
const TREAT_HOLD=.38
const LEG_DISABLED=48
const HANDOVER=1.13
const LABELS=["Đầu","Thân","Tay phải","Tay trái","Chân phải","Chân trái"]
const REGEN=45
const ARM_LIMIT=32
const LEG_LIMIT=34
const FIELD_DRESS_DELAY=12.
const BOT_CLOTH=[
	Vector3(.62,.91,1.52), # Slate blue
	Vector3(1.43,1.10,.59), # Desert sand
	Vector3(.72,1.33,.68), # Woodland olive
	Vector3(.74,.74,.84), # Charcoal
]
const Travel=preload("res://stealth.gd")
const SPEED=Travel.RUN
static func run_sway(phase):
	return Vector2(.022*sin(phase),.015*sin(phase*2.+.32))
static func run_error(phase):
	return run_sway(phase)+Vector2(randfn(0.,.012),randfn(0.,.012))

class Fighter:
	var buckle=0.
	func fold():
		return smoothstep(0.,.48,buckle)*(1.-smoothstep(.89,1.05,buckle))
	var hp=100
	var skin=0
	var has_helmet=true
	var injury=0
	var severed=0
	var fatal_parts=0
	var version=0
	const LIMP_HP=35
	const DETACH_FORCE=48

	func dress(id):
		skin=clampi(id,0,3)
		has_helmet=skin in [0,2]

	func pack_visual(mantle=false):
		return skin | int(has_helmet)<<2 | severed<<3 | fatal_parts<<9 | injury<<15 | int(mantle)<<17 | version<<18

	func unpack_visual(bits):
		if bits>>18<version:return
		version=bits>>18
		skin=bits&3
		has_helmet=bool(bits&4)
		severed=(bits>>3)&63
		fatal_parts=(bits>>9)&63
		injury=(bits>>15)&3

	func injury_state():
		injury=(1 if damage[5]>damage[4] else 2) if limp() or hp<LIMP_HP else 0

	# Called exactly once per confirmed victim/zone, never by predicted shots.
	func confirm(zone,gun,amount,override_force):
		var force=maxi(amount,override_force)
		if gun==4 and override_force==0:force=maxi(force,72)
		var flags=4 if hp<=0 else 0
		if zone==0 and has_helmet:
			flags|=1
			has_helmet=false
		if zone!=1 and (zone!=0 or hp<=0) and force>=DETACH_FORCE and (gun in [4,5] or force>=115) and not (severed&(1<<zone)):
			flags|=2
			severed|=1<<zone
			if hp<=0:fatal_parts|=1<<zone
		version=mini(63,version+1)
		injury_state()
		return [flags,force]

	var fell=false
	var meds=3
	var damage=[0,0,0,0,0,0]
	var heal=0.
	var drop=0.
	var left=false
	var clutch=0.
	var slow=0.
	var flinch=0.
	var last=1
	var wound=0.
	var brace=false
	var wrapped=1
	var backup=false
	var saved=-1
	var quiet_time=0.
	var field_dressing=false
	var treatment_zone=1
	var treatment_hold=-1.
	var treatment_started=false
	func disabled_legs():
		return (severed&48)!=0 or maxi(damage[4],damage[5])>=LEG_DISABLED

	func press_treatment():
		if treatment_hold<0. and not busy():
			treatment_hold=0.
			treatment_started=false

	func release_treatment():
		var inject=treatment_hold>=0. and treatment_hold<TREAT_HOLD and not treatment_started
		treatment_hold=-1.
		if field_dressing:
			heal=0.
			field_dressing=false
		return inject

	func injured_zone():
		var zone=-1
		var amount=0
		for i in damage.size():
			if damage[i]>amount:
				zone=i
				amount=damage[i]
		return zone

	func dressing_leg():
		return (treatment_zone if field_dressing else injured_zone())>=4

	func waiting_to_seat():
		return treatment_hold>=TREAT_HOLD and not treatment_started and dressing_leg()

	func requests_treatment_seat():
		return dressing_leg() and (field_dressing or waiting_to_seat())

	func update_treatment(dt,available,seated: bool):
		if treatment_hold<0.:return false
		if field_dressing and dressing_leg() and (not seated or not available):
			heal=0.
			field_dressing=false
		treatment_hold+=dt
		if treatment_hold<TREAT_HOLD or treatment_started or not available:return false
		treatment_started=start_treatment(true,seated)
		return treatment_started

	func start_treatment(field: bool,seated: bool=false):
		if busy():return false
		if field:
			var zone=injured_zone()
			if zone<0 or (zone>=4 and not seated):return false
			treatment_zone=zone
		elif not can_heal():return false
		field_dressing=field
		heal=FIELD_DRESS if field else DRESS
		return true

	func treatment_progress():
		return clampf(1.-heal/(FIELD_DRESS if field_dressing else DRESS),0.,1.)
	var drop_pending=false
	var remote_unarmed=false
	func unarmed():
		return remote_unarmed or (arm_disabled(2) and arm_disabled(3))
	func arm_disabled(zone):
		return (severed&(1<<zone))!=0 or damage[zone]>=ARM_LIMIT
	func can_attack():
		return not busy() and not unarmed()
	func mark_combat():
		quiet_time=0.
		if field_dressing:
			heal=0.
			field_dressing=false
	func consider_dressing(safe: bool,seated: bool):
		return safe and quiet_time>=FIELD_DRESS_DELAY and start_treatment(true,seated)
	func speed_scale():
		if hp<=0:return 0.
		var activity=.33 if heal>0 else (.58 if drop>0 else 1.)
		var injury=.68 if disabled_legs() else (.46 if limp() else 1.)
		if slow>0:injury=minf(injury,.64)
		return activity*injury*(1.-.91*fold())
	func limp():
		return disabled_legs() or buckle>0 or maxi(damage[4],damage[5])>=LEG_LIMIT or damage[4]+damage[5]>=52
	func busy():
		return heal>0 or drop>0 or hp<=0
	func can_heal():
		return hp<100 and not busy() and meds>0
	func hurt(zone,id,melee=0):
		if hp<=0:return 0
		var points=100 if zone==0 else roundi(CHEST[id]*(1. if zone==1 else (.57 if zone<=3 else .68)))
		if melee>0:points=melee
		points=mini(hp,points)
		last=zone
		hp-=points
		var prior=damage[zone]
		damage[zone]+=points
		heal=0.
		field_dressing=false
		quiet_time=0.
		flinch=.31
		wound=1.3
		if zone==1:clutch=1.1
		if zone>=2:slow=1.17
		if zone>=4 and prior<LEG_LIMIT and damage[zone]>=LEG_LIMIT:buckle=1.05
		var lost=prior<ARM_LIMIT and damage[zone]>=ARM_LIMIT
		if zone in [2,3] and lost and hp>0 and (zone==2 or backup):
			drop=HANDOVER
			drop_pending=true
		return points
	func step(dt):
		quiet_time+=dt
		var was_buckled=buckle>0
		buckle=maxf(0.,buckle-dt)
		if was_buckled and buckle==0.:injury_state()
		slow=maxf(0.,slow-dt)
		clutch=maxf(0.,clutch-dt)
		flinch=maxf(0.,flinch-dt)
		wound=maxf(0.,wound-dt)
		if drop>0:
			drop=maxf(0.,drop-dt)
			if drop<=0:
				left=arm_disabled(2) and not unarmed()
				backup=left
		if heal>0:
			heal=maxf(0.,heal-dt)
			if heal<=0.:
				if field_dressing:
					hp=mini(100,hp+16)
					damage[treatment_zone]=0
					brace=true
					wrapped=treatment_zone
					slow=0.
				else:
					hp=mini(100,hp+REGEN)
					meds-=1
				field_dressing=false
				quiet_time=0.
				injury_state()
				left=arm_disabled(2) and not unarmed()
				backup=left
				return true
		return false

var g
var player=Fighter.new()
var enemy=Fighter.new()
var rounds=[0,0]
var bot_ammo=[]
var bot_reload=0.
var bot_lockout=0.
var burst_count=0
var recovering=false
var recover_time=0.
var backoff=0.
var hp_panels=[]
var life_text=[]
var small=[]
var tint=[]
var bandages=[]
var last_notice=""
var notify_time=0.
var controller
var primary=-1
var active_id=-1
var active_scope=-1
var bot_parts=Vector3i.ZERO
var gun_holder
var player_kit
var bot_kit
var injured_marker
var last_loss=false
var total_damage=[0,0]
func _init(game):
	g=game
	bot_ammo=g.gear.CAP.duplicate()
func ready_to_fire():
	return controller.get_ref().blade.time<=0. and enemy.can_attack() and bot_reload<=0 and bot_lockout<=0 and (bot_ammo[active_id]>0 or controller.get_ref().knife_range())
func accelerate(current,limit,dt):
	return minf(limit,move_toward(current,limit,dt*28.))
func walk_speed(who,sprint=false):
	return (SPEED if sprint else Travel.WALK)*who.speed_scale()
func init_body(c):
	controller=weakref(c)
	bot_kit=med_kit(c.actor)
	for i in 2:
		var wrap=g.mesh(c.joints[i][2],Vector3(0,-.13,0),Vector3(.184,.082,.189),Color("e3dcba"))
		wrap.visible=false
		bandages.append(wrap)
		var strip=g.mesh(c.limbs[i][0],Vector3(0,-.145,0),Vector3(.179,.077,.175),Color("e3dcba"))
		strip.visible=false
		bandages.append(strip)
	injured_marker=g.mesh(c.actor,Vector3(.065,-.54,.267),Vector3(.204,.076,.042),Color("e6dfc2"))
	injured_marker.rotation.z=-.19
	injured_marker.visible=false
func med_kit(parent):
	var kit=Node3D.new()
	parent.add_child(kit)
	for row in [[0.,.137,.037,"d1d8ce"],[.017,.056,.041,"408f7c"],[.078,.017,.046,"43484c"],[-.076,.024,.033,"334843"]]:
		g.mesh(kit,Vector3(0,row[0],0),Vector3(row[2],row[1],row[2]),Color(row[3]))
	var tool=Node3D.new()
	tool.name="DressingTool"
	kit.add_child(tool)
	for x in [-.006,.006]:g.mesh(tool,Vector3(x,.012,0),Vector3(.005,.094,.009),Color("a6afb1"))
	var fragment=Node3D.new()
	fragment.name="Fragment"
	tool.add_child(fragment)
	fragment.position.y=.06
	kit_profile(fragment,Vector3.ZERO,[Vector2(0.,-.010),Vector2(.007,-.010),Vector2(.007,.005),Vector2(0.,.005)],Color("a87552"))
	kit_profile(fragment,Vector3.ZERO,[Vector2(0.,.002),Vector2(.006,.002),Vector2(.004,.010),Vector2(0.,.013)],Color("66625e"))
	var bandage=kit_profile(kit,Vector3.ZERO,[Vector2(.015,-.018),Vector2(.037,-.018),Vector2(.037,.018),Vector2(.015,.018),Vector2(.015,-.018)],Color("c9c5b6"))
	bandage.name="FieldBandage"
	tool.visible=false
	bandage.visible=false
	kit.visible=false
	return kit

func kit_profile(parent,at: Vector3,profile: Array,tint: Color):
	var part=g.mesh(parent,at,Vector3.ONE,tint)
	part.material_override=part.mesh.material
	part.mesh=DressingView.revolve(profile,[8,12,18,28][int(g.opt("Quality"))])
	return part

func animate_treatment(kit,phase: float,field_dressing: bool):
	var tool=kit.get_node("DressingTool")
	var bandage=kit.get_node("FieldBandage")
	tool.visible=field_dressing and phase<.52
	tool.get_node("Fragment").visible=field_dressing and phase>=.31 and phase<.52
	tool.rotation.z=.35*sin(phase*TAU)
	bandage.visible=field_dressing and phase>=.52
	bandage.rotation.z=.45*sin((phase-.52)*TAU*3.)
	for piece in kit.get_children():
		if piece!=tool and piece!=bandage:piece.visible=not field_dressing
func mirror_weapon(c,_scope=-1):
	var requested=0 if enemy.backup else primary
	var stage=g.mission.selected if g.mission.active else g.current_map
	var fitted=g.gear.Attachments.bot_preset(g.opt("Bot attachments"),requested,c.slot,stage) if not g.online() else Vector3i.ZERO
	if active_id==requested and active_scope==0 and fitted==bot_parts:return
	bot_parts=fitted
	active_scope=0
	active_id=requested
	bot_reload=0.
	burst_count=0
	if is_instance_valid(gun_holder):
		c.rifle.remove_child(gun_holder)
		gun_holder.queue_free()
	c.accessory=null
	gun_holder=Node3D.new()
	c.rifle.add_child(gun_holder)
	gun_holder.rotation.y=PI
	gun_holder.scale=Vector3.ONE*.9
	for part in ["body","cycle","mag"]:
		g.gear.weapon_piece(gun_holder,active_id,part,g.enemy_tier()==3)
	if bot_parts!=Vector3i.ZERO:g.gear.Attachments.build_visual(g,gun_holder,active_id,bot_parts)
	c.actor.set_meta("gun_id",active_id)
	c.muzzle.position.z=(g.MUZZLES[active_id]+g.gear.Attachments.MUZZLE_EXTRA[bot_parts.y])*.9+.04
	c.aim_dot.position.z=.12
func reset_player():
	if player.saved>=0 and not player.arm_disabled(2):g.gear.equip(player.saved)
	player=Fighter.new()
	g.actions.clear()
	g.locked.clear()
	g.spawn_player()
	g.enter_round(true)
	g.move_speed=0.
	g.jump_y=0
	g.vy=0
	g.crouch=0
	g.lean=Vector2.ZERO
	g.gear.ammo=g.gear.CAP.duplicate()
	g.gear.loading=0.
	g.gear.changing=0.
	g.cooldown=0.

var applied_bot_skin=-1

func apply_bot_uniform(c):
	if applied_bot_skin==enemy.skin:return
	applied_bot_skin=enemy.skin
	var pieces=[c.actor.get_child(0)]
	for leg in c.joints:pieces.append_array([leg[1],leg[2]])
	for arm in c.limbs:pieces.append_array(arm)
	for piece in pieces:
		if not piece.has_meta("base_uniform_material"):
			piece.set_meta("base_uniform_material",piece.get_active_material(0))
		var base: ShaderMaterial=piece.get_meta("base_uniform_material")
		var key="%d/%d"%[base.get_instance_id(),enemy.skin]
		if not g.bot_uniform_cache.has(key):
			var material=base.duplicate()
			material.set_shader_parameter("bot_cloth",BOT_CLOTH[enemy.skin])
			g.bot_uniform_cache[key]=material
		piece.material_override=g.bot_uniform_cache[key]

func dress_bot(c):
	var id=(c.slot+g.current_map)%4
	if g.visual("Bot skins"):
		var rng=RandomNumberGenerator.new()
		rng.randomize()
		id=rng.randi_range(0,3)
	enemy.dress(id)
	apply_bot_uniform(c)

func reset_wave(c):
	if primary<0:primary=g.active_weapon
	if c.wave>1:
		if g.squad.single():reset_player()
		enemy=Fighter.new()
		last_loss=false
		bot_ammo=g.gear.CAP.duplicate()
		bot_reload=0.
		bot_lockout=0.
		burst_count=0
		recovering=false
		backoff=0.
		notify_time=0.
		for part in bandages:part.visible=false
		injured_marker.visible=false
		bot_kit.visible=false
	dress_bot(c)
	mirror_weapon(c)
func say(t,seconds=1.08):
	last_notice=t
	notify_time=seconds
func start_heal(target):
	var c=controller.get_ref()
	var human=target==player
	if not target.can_heal() or (human and (g.gear.busy() or g.gear.menu)) or (not human and bot_reload>0):
		if human:say("Đã đủ máu" if player.hp==100 else ("Hết ống hồi máu" if player.meds==0 else "Đang bận"))
		return false
	if not target.start_treatment(false):return false
	if human:
		g.locked[10]=false
		g.zoomed=false
		g.radio.play("wrap")
	else:
		if g.online() and g.room.coop:c.bot_sound("wrap",.65)
		else:g.radio.play("wrap",.65,c.actor.position)
		c.locked_at=-1
		c.aim_set=false
	return true
func retreat(c,reference=null,quick=false):
	var source=c.known if reference==null else reference
	var chosen=-1
	var normal=Vector2.ZERO
	var home=c.anchor()
	var best=INF
	var dest=home
	# Look for a nearby occluded spot using the last observed opponent location.
	for index in c.solids.size():
		var block=c.solids[index]
		if block.size.y<1.75:continue
		var mid=c.pos2(block.get_center())
		var dir=mid-c.pos2(source)
		if dir.length()>0.1:
			var axis=Vector2(sign(dir.x),0) if abs(dir.x/block.size.x)>abs(dir.y/block.size.z) else Vector2(0,sign(dir.y))
			var step=mid+axis*(.96+absf(c.pos2(block.size).dot(axis))*.5)
			var point=Vector2(c.snap(step))*.5
			var cost=point.distance_to(home)
			if cost>=best or cost>13.7 or (not g.free_zone() and point.y> -1.37):continue
			if block.intersects_segment(source,c.eye(point))==null:continue
			best=cost
			dest=point
			normal=-axis
			chosen=index
	if g.custom and not quick:
		for spot in g.custom.cover:
			var cost=home.distance_to(spot)*.74
			if cost<best and (reference==null or home.distance_to(spot)<13.7) and c.blocked(source,c.eye(spot)):
				best=cost
				dest=spot
	if quick and (chosen<0 or best>5.5):return false
	c.plan(dest)
	if quick and (c.route.is_empty() or c.route.size()>16):return false
	if not quick:
		c.locked_at=-1
		c.aim_set=false
		burst_count=0
	c.corner=false
	c.field.quick_cover=quick
	c.field.cover_id=chosen
	if quick:
		c.field.cover_normal=normal
		var side=normal.orthogonal()
		var lateral=home-c.pos2(c.solids[chosen].get_center())
		c.field.cover_side=-side if lateral.dot(side)>0 else side
	if reference!=null and c.route.is_empty():
		var side=(home-c.pos2(source)).normalized().orthogonal()
		for sign_dir in [c.side_turn,-c.side_turn]:
			var goal=home+sign_dir*side*2.5
			if not g.free_zone():goal.y=minf(-1.4,goal.y)
			c.plan(goal)
			if not c.route.is_empty():break
	recovering=true
	recover_time=0.
	if quick:
		c.phase=c.Phase.RUN
		c.age=0.
	else:c.set_phase(c.Phase.RUN)
	return true
func fall_death(c,human,distance):
	if human and g.review and g.review.active:g.review.fall_death(distance)
	finish_down(c,human)

func finish_down(c,human):
	var victim=player if human else enemy
	rounds[1 if human else 0]+=1
	last_loss=human
	if human:g.stop_climb()
	c.set_phase(c.Phase.DOWN,1.68)
	if not human:c.begin_fall()
	c.marker.visible=false
	c.seen_at=-1
	g.squad.down(c,human)
	if human or g.squad.single():
		g.gear.loading=0.
		if g.gear.menu:g.gear.show_menu(false)
		g.actions.clear()
		g.locked.clear()
	victim.drop=0.
	g.radio.play("hurt" if human else "confirm")

func contact_normal(c,zone,point,axis):
	var closest=INF
	var normal=-axis
	for part in volumes(c,false):
		if part[0]!=zone:continue
		var edge=part[2]-part[1]
		var foot=part[1]+edge*clampf((point-part[1]).dot(edge)/maxf(.00001,edge.length_squared()),0.,1.)
		var err=absf(point.distance_to(foot)-part[3])
		if err<closest:
			closest=err
			normal=(point-foot).normalized()
	return normal

func confirmed(c,zone,gun,amount,force,contact):
	var status=enemy.confirm(zone,gun,amount,force)
	var point=contact[0] if contact.size() else c.actor.position
	var axis=contact[1] if contact.size() else Vector3.FORWARD
	var normal=contact_normal(c,zone,point,axis)
	g.show_contact(c,zone,status[1],point,axis,normal,status[0])
	return [zone,gun,status[1],point,axis,normal,status[0],enemy.pack_visual(c.rig_mantle)]

func strike(c,human,zone,melee=0,pellets=false,contact=[]):
	var victim=player if human else enemy
	if victim.hp<=0:return ""
	var dropped=victim.drop>0
	if human and not g.opt("Damage"):
		g.radio.play("hurt",.51)
		return "Bạn quá chậm"
	var amount=victim.hurt(zone,active_id if human else g.active_weapon,melee)
	if not human:confirmed(c,zone,-1 if melee>0 and not pellets else g.active_weapon,amount,melee,contact)
	else:victim.confirm(zone,-1 if melee>0 else active_id,amount,0)
	total_damage[1 if human else 0]+=amount
	if human:g.radio.play("hurt",.77)
	else:g.radio.play("head" if zone==0 else "hit",.92)
	if victim.hp<=0:
		if human and g.review and g.review.active:g.review.death(c,zone,melee>0 and not pellets)
		finish_down(c,human)
		return ("Bạn bị hạ" if human else "Hạ bot")+("  ·  Trúng đầu" if zone==0 else "  ·  "+LABELS[zone])
	if not dropped and victim.drop>0:
		g.radio.play("drop",.93,c.actor.position if not human else null)
		if human:
			g.blade.drawn=false
			if player.saved<0:player.saved=g.active_weapon
			if g.gear.menu:g.gear.show_menu(false)
			g.gear.changing=0.
			g.gear.loading=0.
			g.locked[10]=false
			g.zoomed=false
		else:bot_reload=0.
	if not human:c.field.threat(c)
	if not human and not recovering and (enemy.unarmed() or enemy.drop>0 or (c.skill>0 and enemy.hp<=58 and backoff<=0 and not c.field.incoming)):
		retreat(c)
	return ("Bạn  •  " if human else "Bot  •  ")+LABELS[zone]+"  −%d HP"%amount
func reload_enemy(c):
	if bot_ammo[active_id]<=0 and c.knife_range():return
	if c.phase!=c.Phase.HOLD_SILENT and bot_reload<=0 and bot_ammo[active_id]==0 and enemy.can_attack() and bot_lockout<=0.:
		bot_reload=g.gear.SECS[active_id]
		c.locked_at=-1
		burst_count=0
		c.bot_sound("out",.89)
func release_treatment():
	if player.release_treatment():start_heal(player)

func player_tick(dt):
	var disarmed=player.drop>0
	if player.drop_pending:
		player.drop_pending=false
		g.drop_weapon_visual(g.active_weapon,g.cam.position,-g.cam.global_basis.z)
	if g.gear.menu and player.treatment_hold>=0.:player.release_treatment()
	var grounded=not g.climb and g.jump_y<=0. and g.vy<=0. and g.travel.remaining<=0.
	var seated=grounded and g.raw_held(5) and not g.held(14) and g.crouch>=.56 and g.prone.weight<=.08
	if player.update_treatment(dt,grounded and not g.gear.menu,seated):
		g.gear.loading=0.
		g.gear.changing=0.
		g.blade.drawn=false
		g.lower_scope()
		g.radio.play("wrap")
	if player.step(dt):
		if player.backup and g.active_weapon!=0:g.gear.equip(0)
		if player.saved>=0 and not player.arm_disabled(2):
			g.gear.equip(player.saved)
			player.saved=-1
		g.radio.play("heal")
	if disarmed and player.drop<=0 and player.backup:
		g.gear.equip(0)
		g.radio.play("switch")
		say("Đổi tay   •   Rút P9")
func tick(c,dt):
	notify_time=maxf(0.,notify_time-dt)
	if c.phase==c.Phase.DOWN:return false
	if enemy.drop_pending:
		enemy.drop_pending=false
		if g.online() and g.room.coop:c.bot_sound("drop",1.)
		else:g.drop_weapon_visual(active_id,c.rifle.global_position,c.actor.global_basis.z)
	var safe=not c.tracking and bot_reload<=0. and c.blocked(c.known,c.actor.position)
	var seat_ready=enemy.dressing_leg() and safe and enemy.quiet_time>=FIELD_DRESS_DELAY
	var seated=c.crouched>=.87 and c.prone_pose.weight<=.08 and c.visual_jump<=0. and c.glide.remaining<=0.
	if enemy.consider_dressing(safe,seated):c.bot_sound("wrap",.65)
	elif safe and enemy.hp<=44 and not enemy.unarmed():start_heal(enemy)
	mirror_weapon(c)
	if enemy.step(dt):
		if g.online() and g.room.coop:c.bot_sound("heal",.82)
		else:g.radio.play("heal",.82,c.actor.position)
		backoff=4.1
		recovering=false
		c.flank()
	mirror_weapon(c)
	bot_lockout=maxf(0.,bot_lockout-dt)
	backoff=maxf(0.,backoff-dt)
	if bot_reload>0 and c.knife_range():bot_reload=0.
	if bot_reload>0:
		var old=bot_reload
		var sec=g.gear.SECS[active_id]
		bot_reload=maxf(0.,bot_reload-dt)
		if old>.32*sec and bot_reload<=.32*sec:c.bot_sound("seat",.91)
		if old>.155*sec and bot_reload<=.155*sec:c.bot_sound("rack",.96)
		if bot_reload<=0:
			bot_ammo[active_id]=g.gear.CAP[active_id]
	reload_enemy(c)
	if c.climb:return true
	if seat_ready and (not seated or enemy.field_dressing):return true
	if enemy.unarmed() and not recovering:retreat(c,c.known)
	if not recovering:return false
	recover_time+=dt
	if enemy.heal>0:
		c.walking=false
		return true
	c.walking=false
	if c.shift.length()>.05 and not enemy.unarmed():return true
	if not c.route.is_empty() and (enemy.unarmed() or recover_time<(1.15 if c.field.quick_cover else (14. if c.skill==4 else 5.))):
		c.follow(dt)
		return true
	if c.field.quick_cover and not c.tracking and enemy.hp<=40 and enemy.can_heal() and c.blocked(c.known,c.actor.position):
		c.field.quick_cover=false
	if c.field.quick_cover:
		recovering=false
		backoff=1.1
		if not c.tracking and c.field.repeek(c):return true
		c.field.quick_cover=false
		if c.tracking:return false
		c.flank()
		return true
	if enemy.drop>0 or bot_reload>0:return true
	if enemy.unarmed():
		if c.tracking and c.route.is_empty() and backoff<=0.:
			retreat(c,c.known)
			backoff=.8
		return true
	if (enemy.hp<=67 or enemy.backup) and enemy.can_heal() and backoff<=0. and c.blocked(c.known,c.actor.position):
		c.set_phase(c.Phase.HIDE,DRESS)
		start_heal(enemy)
		return true
	recovering=false
	backoff=2.1
	c.flank()
	return true
# A ray is tested against the head sphere, torso and articulated limb capsules.
# Return the nearest surface, clipped by cover, for either actor.
static func sphere(o,d,point,r):
	var delta=point-o
	var t=d.dot(delta)
	var discr=r*r-delta.length_squared()+t*t
	if discr<0. or t<=0.:return INF
	return maxf(0.,t-sqrt(discr))
static func capsule(o,d,a,b,r):
	var axis=b-a
	var n=axis.length_squared()
	var best=minf(sphere(o,d,a,r),sphere(o,d,b,r))
	if n<.000001:return best
	var start=o-a
	var v=d-axis*d.dot(axis)/n
	var p=start-axis*start.dot(axis)/n
	var q=v.length_squared()
	if q<.000001:return best
	var t=-v.dot(p)
	var discr=t*t-q*(p.length_squared()-r*r)
	if discr>=0.:
		var dist=(t-sqrt(discr))/q
		var extent=(start+dist*d).dot(axis)/n
		if dist>0. and extent>=0. and extent<=1.:best=minf(best,dist)
	return best
static func rig_point(sk: Skeleton3D, bone: String) -> Vector3:
	if sk.has_meta("original_skin_pose"):
		var appearance = sk.get_meta("original_skin_pose")
		if is_instance_valid(appearance):return appearance.bone_point(bone)
	return sk.to_global(sk.get_bone_global_pose(sk.find_bone(bone)).origin)

static func rig_volumes(sk: Skeleton3D) -> Array:
	var parts=[]
	var scale_factor=absf(sk.global_basis.get_scale().x)
	var head=rig_point(sk,"Head")
	var neck=rig_point(sk,"Neck")
	var chest=rig_point(sk,"Chest")
	var hips=rig_point(sk,"Hips")
	var head_center=head+(head-neck).normalized()*.09*scale_factor
	parts.append([0,head,head_center,.115*scale_factor])
	parts.append([1,hips,chest.lerp(neck,.68),.185*scale_factor])
	for j in 2:
		var side="Right" if j==0 else "Left"
		var shoulder=rig_point(sk,side+"UpperArm")
		var elbow=rig_point(sk,side+"LowerArm")
		var palm=rig_point(sk,side+"Hand")
		var hip=rig_point(sk,side+"UpperLeg")
		var knee=rig_point(sk,side+"LowerLeg")
		var ankle=rig_point(sk,side+"Foot")
		var toe=rig_point(sk,side+"ToeBase")
		parts.append([2+j,shoulder,elbow,.086*scale_factor])
		parts.append([2+j,elbow,palm,.073*scale_factor])
		parts.append([4+j,hip,knee,.105*scale_factor])
		parts.append([4+j,knee,ankle,.086*scale_factor])
		parts.append([4+j,ankle,toe,.072*scale_factor])
	return parts

func volumes(c,human):
	if human and c.opponent:return c.opponent.c.fight.volumes(c.opponent.c,false)
	if not human and not g.online() and c.visual_rig and c.visual_rig.skinned:
		return rig_volumes(c.visual_rig.skeleton)
	var parts=[]
	var head=g.cam.position if human else c.actor.position
	var spine=c.torso()+Vector3.UP*.036 if human else c.actor.to_global(Vector3(0,-.382,0))
	var feet=g.base_pos+Vector3.UP*g.jump_y
	var hips=feet+Vector3.UP*(.76-g.crouch*.55) if human else c.actor.to_global(Vector3(0,-.78,0))
	var prone_weight=g.prone.weight if human else 0.
	var prone_back=Vector3.BACK.rotated(Vector3.UP,g.cam.rotation.y)
	if prone_weight>0.:
		spine=spine.lerp(feet+Vector3.UP*.27+prone_back*.29,prone_weight)
		hips=hips.lerp(feet+Vector3.UP*.24+prone_back*.79,prone_weight)
	parts.append([0,head,head,.158])
	parts.append([1,spine,hips,.194])
	for j in 2:
		var s=1. if j==0 else -1.
		var shoulder
		var elbow
		var palm
		var hip
		var knee
		var ankle
		if human:
			var right=Vector3.RIGHT.rotated(Vector3.UP,g.cam.rotation.y)*s
			var forward=Vector3.FORWARD.rotated(Vector3.UP,g.cam.rotation.y)
			shoulder=spine+right*.308
			elbow=shoulder-Vector3.UP*.19+forward*.191
			palm=spine+right*.127+forward*.42
			hip=hips+right*.135
			ankle=feet+right*.175+Vector3.UP*.074
			if g.terrain and g.jump_y<=0.:
				ankle.y=g.ground_y(ankle+Vector3.UP*.08)+.074
			knee=hip.lerp(ankle,.5)+forward*(.042+g.crouch*.31)
			if prone_weight>0.:
				knee=knee.lerp(feet+right*.19+Vector3.UP*.16+prone_back*1.09,prone_weight)
				ankle=ankle.lerp(feet+right*.20+Vector3.UP*.09+prone_back*1.43,prone_weight)
		else:
			var chain=c.joints[j]
			shoulder=c.limbs[j][0].global_position
			elbow=c.limbs[j][1].global_position
			palm=c.limbs[j][1].to_global(Vector3.DOWN*.295)
			hip=chain[1].global_position
			knee=chain[2].global_position
			ankle=chain[2].to_global(Vector3(0,-.335,.028))
		parts.append([2+j,shoulder,elbow,.086])
		parts.append([2+j,elbow,palm,.072])
		parts.append([4+j,hip,knee,.111])
		parts.append([4+j,knee,ankle,.093])
	return parts
func ray(c,human,o,dir):
	if c.phase==c.Phase.DOWN or (c.phase==c.Phase.OPEN and c.door_progress<=.62):return [-1,INF]
	var closest=INF
	var zone=-1
	for part in volumes(c,human):
		var t=capsule(o,dir,part[1],part[2],part[3])
		if t<closest:
			closest=t
			zone=part[0]
	if zone<0 or c.blocked(o,o+dir*closest):return [-1,INF]
	return [zone,closest]
func hud():
	primary=g.active_weapon
	if g.training and g.training.bot_gun>=0:primary=g.training.bot_gun
	mirror_weapon(g.course)
	for j in 2:
		var x=18 if j==0 else 945
		var y=551 if j==0 else 635
		var bg=g.panel(x,y,317,75,Color(.027,.055,.084,.93))
		bg.z_index=2
		var name=g.label("",x+14,y+8,16)
		name.z_index=3
		life_text.append(name)
		g.panel(x+14,y+36,288,5,Color("324055")).z_index=2
		var hp=g.panel(x+14,y+36,288,5,g.accent)
		hp.z_index=3
		hp_panels.append(hp)
		var hint=g.label("",x+14,y+47,14,g.DIM)
		hint.z_index=3
		small.append(hint)
	for rect in [Rect2(0,0,1280,8),Rect2(0,712,1280,8),Rect2(0,8,8,704),Rect2(1272,8,8,704)]:
		var light=g.panel(rect.position.x,rect.position.y,rect.size.x,rect.size.y,Color("ee634f"))
		light.z_index=5
		light.modulate.a=0
		tint.append(light)
	render(g.course)
func render(c):
	if life_text.is_empty():return
	for j in 2:
		var who=player if j==0 else enemy
		var title=("BẠN" if not j else "BOT")+"   %03d HP    •    %d ống"%[who.hp,who.meds]
		title+=("   /   Tay trái" if who.left else "   /   Tay phải")
		var note="[%s] Tiêm   •   Giữ để băng bó"%g.key_label(g.key(13)) if j==0 else "Đạn   %d / %d"%[bot_ammo[active_id],g.gear.CAP[active_id]]
		if who.disabled_legs():note+="   •   Chỉ có thể bò"
		elif who.limp():note+="   •   Khập khiễng"
		elif who.slow>0:note+="   •   Chậm"
		elif who.clutch>0:note+="   •   Trúng thân"
		elif who.brace:note+="   •   Đã băng bó"
		if j:note=g.GUNS[active_id].get_slice(" • ",1)+"   •   "+note
		if j and bot_reload>0:note="Nạp đạn   %.1f s"%bot_reload
		if who.drop>0:note="Rơi súng   %.1f s"%who.drop
		if who.unarmed():note="Hai tay bị thương   •   Cần chữa trị"
		if who.heal>0:note=("Xử lý "+LABELS[who.treatment_zone] if who.field_dressing else "Tiêm nhanh")+"   %.1f s"%who.heal
		elif not j and who.waiting_to_seat():note="[%s] Ngồi xuống để băng chân"%g.key_label(g.key(5))
		if not j and notify_time>0 and not who.busy():note=last_notice
		if who.hp<=0:note="Đã bị hạ"
		if j==0 and not g.opt("Damage"):
			title="BẠN    •    Miễn sát thương"
			note=last_notice if notify_time>0 and last_notice.begins_with("Rơi -") else "Bot bắn trúng   %d lần"%g.late
		if j==1 and g.fair() and not c.visible_to_player():
			title="ĐỐI THỦ   /   Khuất tầm nhìn"
			note="Lắng nghe tiếng động"
			hp_panels[j].visible=false
		else:hp_panels[j].visible=true
		life_text[j].text=title
		small[j].text=note
		hp_panels[j].size.x=2.88*who.hp
		hp_panels[j].color=Color("ff725e") if who.hp<=35 else (g.accent if j==0 else Color("ffb371"))
	for edge in tint:edge.modulate.a=0.
	if c.phase==c.Phase.DOWN:
		var victim=player if last_loss else enemy
		var cause="   •   Trúng đầu" if victim.last==0 else ""
		if victim.fell:cause="   •   Rơi từ độ cao"
		g.cue.text=("Bạn bị hạ" if last_loss else "Hạ bot")+cause+"   /   %.1f s"%maxf(.0,c.limit-c.age)
func pose_player(who=null,dt: float=0.):
	if who==null:who=player
	var gun=g.weapon
	if who.hp>0 and who.field_dressing and who.heal>0.:
		if is_instance_valid(player_kit):player_kit.hide()
		g.show_dressing_view(who)
		return
	g.stop_dressing_view(dt)
	g.gear.support.visible=true
	if not is_instance_valid(player_kit) or player_kit.get_parent()!=gun:
		player_kit=gun.get_node_or_null("Dressing")
		if not player_kit:
			player_kit=med_kit(gun)
			player_kit.name="Dressing"
	player_kit.visible=false
	if who.hp<=0:
		gun.visible=false
		return
	if who.drop>0. or who.unarmed():
		if who.heal>0. and g.opt("Gun"):
			gun.visible=true
			g.rig.visible=false
			g.moving_part.visible=false
			g.gear.mag.visible=false
			g.gear.empty.visible=false
			var attachments=gun.get_node_or_null("WeaponAttachments")
			if attachments:attachments.visible=false
		else:gun.visible=false
	else:
		g.rig.visible=true
		g.moving_part.visible=true
		var attachments=gun.get_node_or_null("WeaponAttachments")
		if attachments:attachments.visible=true
	if who.left:
		if not g.gear.busy() and who.heal<=0:g.gear.support.visible=false
		gun.position.x*=-1.
		gun.rotation.y*=-1.
		gun.rotation.z*=-1.
		gun.scale.x*=-1.
	if who.heal>0:
		var f=who.treatment_progress()
		var u=smoothstep(0.,.15,f)*(1.-smoothstep(.84,1.,f))
		gun.position+=Vector3(.009,-.025,.001)*u
		gun.rotation.x-=.31*u
		gun.rotation.z+=.41*u
		var reach=Vector3(-.30,.12+.05*cos(f*TAU*3),-.22)
		g.gear.support.position=g.gear.support.position.lerp(reach-Vector3(-.058,-.045,-g.gear.GRIP[g.active_weapon]),u)
		player_kit.position=reach+Vector3(.009,.081,.0)
		player_kit.rotation.z=-.46+.22*sin(f*TAU)
		player_kit.visible=u>.75
		animate_treatment(player_kit,f,who.field_dressing)
	elif who.clutch>0 and not g.gear.busy() and who.drop<=0:
		var u=sin(PI*who.clutch/1.1)
		g.gear.support.position+=Vector3(-.18,-.18,.32)*u
		gun.rotation.z-=u*.109
func pose_bot(c):
	var lift=0.
	bot_kit.visible=false
	if enemy.heal>0:lift=sin(PI*enemy.treatment_progress())
	if bot_reload>0:lift=sin(PI*bot_reload/g.gear.SECS[active_id])
	if enemy.drop>0:
		var f=1.-enemy.drop/HANDOVER
		var slide=smoothstep(0.,.39,f)*(1.-smoothstep(.61,1.,f))
		c.rifle.position=c.rifle.position.lerp(c.actor.to_local(c.eye(c.anchor())+Vector3(0,-1.49,0)+c.actor.global_basis.z*.33),slide)
		c.rifle.rotation.z+=1.53*slide
		c.rifle.rotation.x=lerpf(c.rifle.rotation.x,0.,slide)
	elif enemy.left:
		c.rifle.position.x=abs(c.rifle.position.x)
	c.rifle.position.y-=.20*lift
	c.rifle.rotation.z+=.77*lift
	if enemy.brace:
		if enemy.wrapped>=2:
			var i=(enemy.wrapped%2)*2+int(enemy.wrapped<4)
			bandages[i].visible=true
		elif enemy.wrapped==1:injured_marker.visible=true
func palm_pos(c,j,grip,shoulder):
	var support=j==(0 if enemy.left else 1)
	if enemy.drop>0:
		var r=1.-enemy.drop/HANDOVER
		return grip.lerp(shoulder+Vector3(.0,-.39,.16),smoothstep(.05,.23,r)*(1.-smoothstep(.65,.96,r)))
	if enemy.heal>0:
		var t=enemy.treatment_progress()
		var target=Vector3(.075 if support else -.028,-.56+.069*sin(t*TAU*3),.282)
		if enemy.field_dressing:
			var sites=[Vector3(0,-.08,.09),Vector3(0,-.46,.16),Vector3(-.29,-.56,.18),Vector3(.29,-.56,.18),Vector3(-.16,-1.05,.18),Vector3(.16,-1.05,.18)]
			var site=sites[enemy.treatment_zone]
			if enemy.treatment_zone>=4:
				var knee=c.joints[enemy.treatment_zone-4][1]
				site=c.actor.to_local(knee.global_position)+Vector3(0.,.03,.057)
			target=site+Vector3(.045 if support else -.045,.03*cos(t*TAU*3),0)
		if support:
			bot_kit.position=target+Vector3.UP*.06
			bot_kit.rotation.z=-.63
			bot_kit.visible=true
			animate_treatment(bot_kit,t,enemy.field_dressing)
		return grip.lerp(target,smoothstep(0.,.13,t)*(1.-smoothstep(.8,1.,t)))
	if support and enemy.backup and bot_reload<=0:return shoulder+Vector3(-.065,-.32,.15)
	if support and enemy.clutch>0:return grip.lerp(Vector3(.045,-.50,.275),smoothstep(0.,.16,enemy.clutch))
	if support and bot_reload>0:return c.rifle.transform*Vector3(0,-.21,.155)
	return grip

func shell(owner,ground=null):
	if owner==g.cam:g.radio.note_noise("shot")
	if g.casings:
		var p=owner.global_position
		if ground!=null:p.y=ground
		elif owner==g.cam and g.terrain:p=g.base_pos
		g.casings.drop(p)

# Collect hits first so a kill cannot let later pellets pass through the same body.
static func record_hit(groups,unit,zone,amount):
	if not groups.has(unit):groups[unit]=[0,0,0,0,0,0]
	groups[unit][zone]+=amount

func volley(c,human,origin,axis):
	var groups={}
	var contacts={}
	var first_unit=null
	var nearest=INF
	var first=-1
	var barrel=bot_parts.y if human else g.gear.parts.y
	for dir in g.gear.pattern(axis,-1,g.gear.Attachments.SPREAD[barrel]):
		var victim=null
		var zone=-1
		var dist=INF
		if human:
			var entry=ray(c,true,origin,dir)
			zone=entry[0]
			dist=entry[1]
			victim=c
		for other in g.squad.units:
			if human and other==c:continue
			var contact=other.fight.ray(other,false,origin,dir)
			if contact[1]<dist:
				dist=contact[1]
				zone=contact[0]
				victim=other
		if zone<0 or (human and victim!=c):continue
		if dist<nearest:
			first=zone
			first_unit=victim
			nearest=dist
		if not contacts.has(victim):contacts[victim]={}
		contacts[victim][zone]=[origin+dir*dist,dir]
		record_hit(groups,victim,zone,g.gear.pellet(zone,dist))
	var message=""
	for unit in groups:
		for z in [4,5,2,3,1,0]:
			if groups[unit][z]<=0:continue
			message=unit.fight.strike(unit,human,z,groups[unit][z],true,contacts[unit][z])
			if (unit.fight.player if human else unit.fight.enemy).hp<=0:break
	return [first,nearest,message,first_unit]
