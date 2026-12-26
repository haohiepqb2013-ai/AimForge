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
		var flags=4 if hp<=0 else (8 if hp<=22 else 0)
		if zone==0 and has_helmet:
			flags|=1
			has_helmet=false
		if zone!=1 and (zone!=0 or hp<=0) and force>=DETACH_FORCE and (gun in [4,5] or force>=115) and not (severed&(1<<zone)):
			flags|=2
			severed|=1<<zone
			if hp>0 and drop<=0. and (zone==2 or (zone==3 and backup)):
				drop=HANDOVER
				drop_pending=true
			if hp<=0:fatal_parts|=1<<zone
		version=mini(63,version+1)
		injury_state()
		return [flags,force]

	var fell=false
	var meds=3
	var damage=[0,0,0,0,0,0]
	var chest_contact=Vector3.INF
	var impacts=[]
	func mark_impact(zone,point,parts,right):
		var nearest=INF
		var uv=Vector2.ZERO
		var section=0
		for part in parts:
			if part[0]!=zone:continue
			var axis=part[2]-part[1]
			var t=clampf((point-part[1]).dot(axis)/maxf(.00001,axis.length_squared()),0.,1.)
			var offset=point-part[1]-axis*t
			if offset.length_squared()<nearest:
				nearest=offset.length_squared()
				uv.x=clampf(offset.dot(right)/part[3],-1.,1.)
				uv.y=(section+t)*.5 if zone>=2 else t
				if zone==0:uv.y=clampf(.5-offset.y/(2.*part[3]),0.,1.)
			section+=1
		if nearest==INF:return
		impacts.append(Vector3(zone,uv.x,uv.y))
		if impacts.size()>24:impacts.pop_front()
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
	var missing=0
	var assisting=false
	var rehab_injection=false
	var rehab_fragility=false
	var arm_relapses=[0,0]

	func arm_limit(zone: int) -> int:
		return maxi(14,ARM_LIMIT-8*arm_relapses[zone-2])

	func can_rehab_arm() -> bool:
		for zone in [2,3]:
			if not (severed&(1<<zone)) and arm_disabled(zone):return true
		return false

	func recover_arms(weaken=false):
		if not can_rehab_arm():return
		remote_unarmed=false
		for zone in [2,3]:
			if (severed&(1<<zone)) or not arm_disabled(zone):continue
			if weaken:
				arm_relapses[zone-2]=mini(3,arm_relapses[zone-2]+1)
				damage[zone]=arm_limit(zone)>>1
			else:damage[zone]=0
		left=arm_disabled(2) and not unarmed()
		backup=left

	func lost_gun(id: int):
		return (missing & (1<<id))!=0

	func aid(other):
		if other==self or not can_attack() or meds<=0 or other.hp<=0 or (other.hp>=100 and not other.can_rehab_arm()):return false
		meds-=1
		other.hp=mini(100,other.hp+REGEN)
		other.recover_arms()
		other.injury_state()
		heal=DRESS
		assisting=true
		return true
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
			if not (severed&(1<<i)) and damage[i]>amount:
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

	func start_treatment(field: bool,seated: bool=false,restore_arms: bool=true,weaken_grip: bool=false):
		if busy():return false
		if field:
			var zone=injured_zone()
			if zone<0 or (zone>=4 and not seated):return false
			treatment_zone=zone
		elif not can_heal(restore_arms):return false
		rehab_injection=not field and restore_arms
		rehab_fragility=rehab_injection and weaken_grip
		field_dressing=field
		assisting=false
		heal=FIELD_DRESS if field else DRESS
		return true

	func treatment_progress():
		return clampf(1.-heal/(FIELD_DRESS if field_dressing else DRESS),0.,1.)
	var drop_pending=false
	var remote_unarmed=false
	func unarmed():
		return remote_unarmed or (arm_disabled(2) and arm_disabled(3))
	func arm_disabled(zone):
		return (severed&(1<<zone))!=0 or damage[zone]>=arm_limit(zone)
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
	func can_heal(restore_arms: bool=true):
		return not busy() and meds>0 and (hp<100 or (restore_arms and can_rehab_arm()))
	func hurt(zone,id,melee=0):
		if hp<=0:return 0
		var points=100 if zone==0 else roundi(CHEST[id]*(1. if zone==1 else (.57 if zone<=3 else .68)))
		if melee>0:points=melee
		points=mini(hp,points)
		last=zone
		if zone==1:chest_contact=Vector3.INF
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
		if zone in [2,3] and prior<arm_limit(zone) and damage[zone]>=arm_limit(zone) and hp>0 and (zone==2 or backup):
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
					impacts=impacts.filter(func(hit):return int(hit.x)!=treatment_zone)
					brace=true
					wrapped=treatment_zone
					slow=0.
				elif not assisting:
					hp=mini(100,hp+REGEN)
					meds-=1
					recover_arms(rehab_fragility)
				rehab_injection=false
				assisting=false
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
var treatment_ribbon
var injured_marker
var last_loss=false
var total_damage=[0,0]
func _init(game):
	g=game
	bot_ammo=g.gear.CAP.duplicate()
func ready_to_fire():
	if enemy.lost_gun(active_id):return false
	return controller.get_ref().blade.time<=0. and enemy.can_attack() and bot_reload<=0 and bot_lockout<=0 and (bot_ammo[active_id]>0 or controller.get_ref().knife_range())
func accelerate(current,limit,dt):
	return minf(limit,move_toward(current,limit,dt*28.))
func walk_speed(who,sprint=false):
	return (SPEED if sprint else Travel.WALK)*who.speed_scale()
func init_body(c):
	controller=weakref(c)
	bot_kit=med_kit(c.actor)
	treatment_ribbon=g.mesh(c.actor,Vector3.ZERO,Vector3(.047,.09,.007),Color("c9c5b6"))
	treatment_ribbon.visible=false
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
var twin_holder: Node3D
var twin_magazines=[]
var model_variant=0
func mirror_weapon(c,_scope=-1,attachments=Vector3i.ZERO,wheel=false,twin=false):
	var requested=0 if enemy.backup or enemy.lost_gun(primary) else primary
	var stage=g.mission.selected if g.mission.active else g.current_map
	var fitted=g.gear.Attachments.bot_preset(g.opt("Bot attachments"),requested,c.slot,stage) if not g.online() else attachments
	var variant=int(wheel)+int(twin)*2
	if model_variant==variant and active_id==requested and active_scope==0 and fitted==bot_parts:return
	model_variant=variant
	bot_parts=fitted
	active_scope=0
	active_id=requested
	bot_reload=0.
	burst_count=0
	if is_instance_valid(gun_holder):
		c.rifle.remove_child(gun_holder)
		gun_holder.queue_free()
	if is_instance_valid(twin_holder):
		twin_holder.get_parent().remove_child(twin_holder)
		twin_holder.queue_free()
	twin_holder=null
	twin_magazines.clear()
	c.accessory=null
	gun_holder=Node3D.new()
	c.rifle.add_child(gun_holder)
	gun_holder.rotation.y=PI
	gun_holder.scale=Vector3.ONE*.9
	for part in ["body","cycle","mag"]:
		g.gear.weapon_piece(gun_holder,active_id,part,g.enemy_tier()==3)
	if bot_parts!=Vector3i.ZERO:g.gear.Attachments.build_visual(g,gun_holder,active_id,bot_parts)
	if wheel:
		for piece in gun_holder.get_children():
			if piece is MeshInstance3D:piece.visible=false
		g.room.ARM.revolver(g,gun_holder)
	if twin:
		twin_holder=gun_holder.duplicate()
		c.rifle.add_child(twin_holder)
		twin_magazines=[gun_holder.get_child(2),twin_holder.get_child(2)]
		pose_twin_reload(0.,0.,wheel)
	c.actor.set_meta("gun_id",active_id)
	c.muzzle.position.z=(g.MUZZLES[active_id]+g.gear.Attachments.MUZZLE_EXTRA[bot_parts.y])*.9+.04
	c.aim_dot.position.z=.12
func pose_twin_reload(right: float,left: float,wheel: bool):
	if not is_instance_valid(twin_holder):return
	for i in 2:
		var holder=gun_holder if i==0 else twin_holder
		var phase=right if i==0 else left
		var tilt=sin(PI*phase)
		var side=1. if i==0 else -1.
		holder.position=Vector3(.26 if i==1 else 0.,-.03*tilt,.024*tilt)
		holder.rotation=Vector3(tilt*.20,PI+side*tilt*.14,-side*tilt*.39)
		var magazine=twin_magazines[i]
		if wheel:
			holder.get_node("Drum").position.x=-.067*tilt
		else:
			magazine.visible=phase<.24 or phase>.48
			magazine.position=Vector3(.014,-.204,.02)*(1.-smoothstep(.48,.8,phase)) if phase>.48 else Vector3.ZERO

func reset_player():
	g.death_view.stop(g)
	if player.saved>=0:g.gear.equip(player.saved)
	for slot in g.GUNS.size():g.remove_loose_weapon(0,slot)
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
	tint_uniform(pieces,enemy.skin)

func tint_uniform(pieces: Array,skin: int):
	for piece in pieces:
		if not piece.has_meta("base_uniform_material"):
			piece.set_meta("base_uniform_material",piece.get_active_material(0))
		var base: ShaderMaterial=piece.get_meta("base_uniform_material")
		var key="%d/%d"%[base.get_instance_id(),skin]
		if not g.bot_uniform_cache.has(key):
			var material=base.duplicate()
			material.set_shader_parameter("bot_cloth",BOT_CLOTH[skin])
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
	sheltered_time=0.
	if primary<0:primary=g.active_weapon
	if c.wave>1:
		if g.squad.single():reset_player()
		for slot in g.GUNS.size():g.remove_loose_weapon(-c.slot-1,slot)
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
	if not target.can_heal(true) or (human and (g.gear.busy() or g.gear.menu)) or (not human and bot_reload>0):
		if human:say("Đã đủ máu" if player.hp==100 else ("Hết ống hồi máu" if player.meds==0 else "Đang bận"))
		return false
	if not target.start_treatment(false,false,true,not human):return false
	if human:
		g.locked[10]=false
		g.zoomed=false
		g.radio.play("wrap")
	else:
		if g.online() and g.room.coop:c.bot_sound("wrap",.65)
		else:g.radio.play("wrap",.65,c.actor.position)
		g.squad.banter.enqueue(c,"injecting",.10)
		c.locked_at=-1
		c.aim_set=false
	return true
var sheltered_time=0.

func needs_shelter() -> bool:
	return enemy.hp<=58 or enemy.backup or enemy.can_rehab_arm() or enemy.dressing_leg()

func has_treatment_cover(c,spot: Vector2,threat: Vector3) -> bool:
	var side=(spot-c.pos2(threat)).normalized().orthogonal()*.28
	for sample in [spot,spot+side,spot-side]:
		var foot=Vector3(sample.x,c.floor_y,sample.y)
		if g.terrain:foot.y=g.ground_y(foot+Vector3.UP*.08)
		if not c.blocked(threat,foot+Vector3.UP*1.47) or not c.blocked(threat,foot+Vector3.UP*.92):return false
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
			if not quick and not has_treatment_cover(c,point,source):continue
			best=cost
			dest=point
			normal=-axis
			chosen=index
	if g.custom and not quick:
		for spot in g.custom.cover:
			var cost=home.distance_to(spot)*.74
			if cost<best and (reference==null or home.distance_to(spot)<13.7) and has_treatment_cover(c,spot,source):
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
	sheltered_time=0.
	if quick:
		c.phase=c.Phase.RUN
		c.age=0.
	else:c.set_phase(c.Phase.RUN)
	return true
func fall_death(c,human,distance):
	g.radio.combat_audio.hurt(g.cam if human else c.actor,100,true)
	if human and g.review and g.review.active:g.review.fall_death(distance)
	if not human:c.set_death_impulse(Vector3.DOWN,clampf(distance/9.,.2,.8))
	finish_down(c,human)

func finish_down(c,human):
	var victim=player if human else enemy
	rounds[1 if human else 0]+=1
	last_loss=human
	if human:g.stop_climb()
	if not human or not g.death_view.waiting(g):c.set_phase(c.Phase.DOWN,1.68)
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
	c.psyche.hurt(amount)
	var point=contact[0] if contact.size() else c.actor.position
	var axis=contact[1] if contact.size() else Vector3.FORWARD
	if not contact.is_empty():enemy.mark_impact(zone,point,volumes(c,false),-c.actor.global_basis.x)
	var normal=contact_normal(c,zone,point,axis)
	g.show_contact(c,zone,status[1],point,axis,normal,status[0])
	return [zone,gun,status[1],point,axis,normal,status[0],enemy.pack_visual(c.rig_mantle)]

func strike(c,human,zone,melee=0,pellets=false,contact=[],fired=-1):
	var weapon_id=fired if fired>=0 else (active_id if human else g.active_weapon)
	var victim=player if human else enemy
	if victim.hp<=0:return ""
	var dropped=victim.drop>0
	if human and not g.opt("Damage"):
		g.radio.play("hurt",.51)
		return "Bạn quá chậm"
	var amount=victim.hurt(zone,weapon_id,melee)
	if not human:confirmed(c,zone,-1 if melee>0 and not pellets else weapon_id,amount,melee,contact)
	else:
		if not contact.is_empty():victim.mark_impact(zone,contact[0],volumes(c,true),g.cam.global_basis.x)
		if c.tracking:c.psyche.success(amount)
		var status=victim.confirm(zone,-1 if melee>0 and not pellets else weapon_id,amount,0)
		if status[0]&2 and (g.visual("Parts")==2 or (victim.hp<=0 and g.visual("Parts")==1)):
			var axis=(g.cam.global_position-c.actor.global_position).normalized()
			g.ensure_effects().throw_local(zone,axis)
		if zone==1 and not contact.is_empty():
			var facing=Basis(Vector3.UP,g.cam.rotation.y+PI)
			victim.chest_contact=facing.inverse()*(contact[0]-g.cam.global_position)
	total_damage[1 if human else 0]+=amount
	if amount>0:g.radio.combat_audio.hurt(g.cam if human else c.actor,amount,victim.hp<=0,victim.hp<=22)

	if victim.hp<=0:
		var impact_axis: Vector3=contact[1] if contact.size()>1 else (g.cam.position-c.actor.position).normalized()
		var impulse=clampf(float(amount)/90.,.18,1.)
		if human:g.death_view.begin(g,c,c.actor.position,g.cam.position,impact_axis,impulse,true,zone,contact[0] if contact.size() else g.cam.position)
		else:c.set_death_impulse(impact_axis,impulse,zone,contact[0] if contact.size() else c.actor.position)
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
	if not human:
		c.field.threat(c)
		g.squad.banter.struck(c)
	elif victim.hp>0:g.squad.banter.victim(c,victim.hp)
	if not human and not recovering and (enemy.unarmed() or enemy.drop>0 or (c.skill>0 and enemy.hp<=58 and backoff<=0 and not c.field.incoming)):
		retreat(c)
	return ("Bạn  •  " if human else "Bot  •  ")+LABELS[zone]+"  −%d HP"%amount
func reload_enemy(c):
	if enemy.lost_gun(active_id):return
	if bot_ammo[active_id]<=0 and c.knife_range():return
	if c.phase!=c.Phase.HOLD_SILENT and bot_reload<=0 and bot_ammo[active_id]==0 and enemy.can_attack() and bot_lockout<=0.:
		bot_reload=g.gear.SECS[active_id]
		c.locked_at=-1
		burst_count=0
		c.bot_sound("out",.89)
		if randf()<.38:g.squad.banter.enqueue(c,"own_reload",.23)
func release_treatment():
	if player.release_treatment():start_heal(player)

func player_tick(dt):
	var disarmed=player.drop>0
	if player.drop_pending:
		player.drop_pending=false
		player.missing|=1<<g.active_weapon
		g.add_loose_weapon(0,g.active_weapon,g.cam.position,-g.cam.global_basis.z,g.gear.ammo[g.active_weapon])
	if g.gear.menu and player.treatment_hold>=0.:player.release_treatment()
	var grounded=not g.climb and g.jump_y<=0. and g.vy<=0. and g.travel.remaining<=0.
	var seated=grounded and not g.held(14) and ((g.raw_held(5) and g.crouch>=.56 and g.prone.weight<=.08) or (g.prone.weight>=.80 and not g.raw_held(5)))
	if player.update_treatment(dt,grounded and not g.gear.menu,seated):
		g.gear.loading=0.
		g.gear.changing=0.
		g.blade.drawn=false
		g.lower_scope()
		g.radio.play("wrap")
	var right_disabled=player.arm_disabled(2)
	if player.step(dt):
		if right_disabled and not player.arm_disabled(2):say("Tay phải đã cầm được súng",1.8)
		if player.backup and g.active_weapon!=0 and not player.lost_gun(0):g.gear.equip(0)
		g.radio.play("heal")
	if disarmed and player.drop<=0 and player.backup and not player.lost_gun(0):
		g.gear.equip(0)
		g.radio.play("switch")
		say("Đổi tay   •   Rút P9")
func tick(c,dt):
	notify_time=maxf(0.,notify_time-dt)
	if c.phase==c.Phase.DOWN:return false
	if enemy.drop_pending:
		enemy.drop_pending=false
		enemy.missing|=1<<active_id
		if g.online() and g.room.coop:
			g.room.game.record_drop(-c.slot-1,active_id,c.rifle.global_position,c.actor.global_basis.z,bot_ammo[active_id])
			c.bot_sound("drop",1.)
		else:g.add_loose_weapon(-c.slot-1,active_id,c.rifle.global_position,c.actor.global_basis.z,bot_ammo[active_id])
		g.squad.banter.enqueue(c,"dropped",.25)
	var needs_arm=enemy.can_rehab_arm()
	var stationary=c.route.is_empty() and c.shift.length_squared()<.009 and c.glide.remaining<=0. and c.visual_jump<=0. and not c.climb
	var settled=stationary and not c.tracking and not c.field.incoming and not c.being_dragged
	var verify_cover=settled and (needs_shelter() or enemy.heal>0. or enemy.wound>0.)
	var protected=verify_cover and has_treatment_cover(c,c.anchor(),c.known) and not c.can_see(true)
	sheltered_time=sheltered_time+dt if protected else 0.
	var safe=sheltered_time>=.42 and bot_reload<=0.
	var seat_ready=enemy.dressing_leg() and safe and enemy.quiet_time>=FIELD_DRESS_DELAY
	var seated=(c.prone_pose.weight>=.78 or (c.crouched>=.87 and c.prone_pose.weight<=.08)) and c.visual_jump<=0. and c.glide.remaining<=0.
	c.medical_exposure=c.medical_exposure+dt if enemy.heal>0. and not protected and not enemy.assisting else 0.
	if c.medical_exposure>.12:
		enemy.heal=0.
		enemy.field_dressing=false
		enemy.assisting=false
		enemy.quiet_time=0.
		c.medical_exposure=0.
	if needs_arm and safe and enemy.quiet_time>=.30 and enemy.can_heal(true):
		bot_reload=0.
		start_heal(enemy)
	elif enemy.consider_dressing(safe,seated):
		c.bot_sound("wrap",.65)
		g.squad.banter.enqueue(c,"bandaging",.14)
	elif safe and (enemy.hp<=44 or enemy.backup):start_heal(enemy)
	mirror_weapon(c)
	var was_assisting=enemy.assisting
	var healed=enemy.step(dt)
	if healed:
		if not was_assisting:g.squad.banter.enqueue(c,"recovered",.25)
		if g.online() and g.room.coop:c.bot_sound("heal",.82)
		else:g.radio.play("heal",.82,c.actor.position)
		backoff=4.1
		recovering=false
		c.medical_exposure=0.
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
			if g.squad.banter.rng.randf()<.32:g.squad.banter.enqueue(c,"ready",.18)
	reload_enemy(c)
	if c.climb:return true
	if enemy.heal>0.:
		c.walking=false
		c.momentum=0.
		return true
	if enemy.missing and not enemy.busy() and not enemy.arm_disabled(2) and not (enemy.severed&12):
		var point=Vector3(c.anchor().x,c.floor_y,c.anchor().y)
		var slot=g.pickup_slot(-c.slot-1,point,c.actor.position,enemy,c)
		if slot>=0:
			bot_ammo[slot]=g.loose_weapons[Vector2i(-c.slot-1,slot)].rounds
			enemy.missing&=~(1<<slot)
			if g.online() and g.room.coop:g.room.game.collect_drop(-c.slot-1,slot)
			else:g.remove_loose_weapon(-c.slot-1,slot)
			mirror_weapon(c)
			c.bot_sound("switch",.7)
			g.squad.banter.enqueue(c,"pickup",.20)
		elif not c.tracking and enemy.hp>=45 and enemy.lost_gun(primary) and not seat_ready and not c.being_dragged and not c.rescue_target:
			var row=g.loose_weapons.get(Vector2i(-c.slot-1,primary))
			if row and row.point.distance_to(point)<5. and absf(row.point.y-point.y)<.45 and c.blocked(c.known,row.point+Vector3.UP*.65):
				var goal=c.pos2(row.point)
				if c.route.is_empty() or c.route[-1].distance_to(goal)>.55:c.plan(goal,c.floor_y)
				if not c.route.is_empty():
					c.follow(dt)
					return true
	if seat_ready and (not seated or enemy.field_dressing):return true
	if enemy.unarmed() and not recovering:retreat(c,c.known)
	if not recovering:return false
	recover_time+=dt
	c.walking=false
	if c.shift.length()>.05 and not enemy.unarmed():return true
	if not c.route.is_empty() and (enemy.unarmed() or recover_time<(1.15 if c.field.quick_cover else (14. if c.skill==4 else 5.))):
		c.follow(dt)
		return true
	if c.field.quick_cover and not c.tracking and enemy.hp<=40 and enemy.can_heal() and safe:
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
	if protected and sheltered_time<.42 and needs_shelter():return true
	if (enemy.hp<=67 or enemy.backup) and enemy.can_heal() and backoff<=0. and safe:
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
func bullet(c,human,o,dir,gun):
	if c.phase==c.Phase.DOWN or (c.phase==c.Phase.OPEN and c.door_progress<=.62):return [-1,INF]
	var closest=INF
	var zone=-1
	# Test the section spanning each capsule, then the entire arc against cover.
	for part in volumes(c,human):
		var a=(part[1]-o).dot(dir)
		var b=(part[2]-o).dot(dir)
		var lo=maxf(0.,minf(a,b)-part[3]-.02)
		var hi=maxf(a,b)+part[3]+.02
		if hi<=lo or lo>=closest:continue
		var start=g.Flight.point(o,dir,gun,lo)
		var segment=g.Flight.point(o,dir,gun,hi)-start
		var t=capsule(start,segment.normalized(),part[1],part[2],part[3])
		if t>segment.length():continue
		var depth=lo+t*(hi-lo)/segment.length()
		if depth<closest:
			closest=depth
			zone=part[0]
	if zone<0 or not g.Flight.clear(c,o,dir,gun,closest):return [-1,INF]
	return [zone,closest]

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
		var x=14 if j==0 else 996
		var y=594 if j==0 else 648
		g.hud_card(x,y,270,57)
		var name=g.label("",x+10,y+5,13)
		name.size.x=250
		name.clip_text=true
		name.z_index=3
		life_text.append(name)
		g.panel(x+10,y+27,250,3,Color("324055")).z_index=2
		var hp=g.panel(x+10,y+27,250,3,g.accent)
		hp.z_index=3
		hp_panels.append(hp)
		var hint=g.label("",x+10,y+34,12,g.DIM)
		hint.size.x=250
		hint.clip_text=true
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
		if not j and who.missing and not who.busy() and g.pickup_slot(0,g.base_pos,g.cam.position,who,c)>=0:
			note="[%s] Nhặt súng đã rơi"%g.key_label(g.key(g.PICKUP_KEY))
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
		hp_panels[j].size.x=2.50*who.hp
		hp_panels[j].color=Color("ff725e") if who.hp<=35 else (g.accent if j==0 else Color("ffb371"))
	for edge in tint:edge.modulate.a=0.
	if c.phase==c.Phase.DOWN:
		var victim=player if last_loss else enemy
		var cause="   •   Trúng đầu" if victim.last==0 else ""
		if victim.fell:cause="   •   Rơi từ độ cao"
		g.cue.text=("Bạn bị hạ" if last_loss else "Hạ bot")+cause+"   /   %.1f s"%maxf(.0,c.limit-c.age)
func pose_player(who=null,dt: float=0.):
	if who==null:who=player
	g.update_body_status(who)
	var gun=g.weapon
	if who.hp>0 and who.field_dressing and who.heal>0.:
		if is_instance_valid(player_kit):player_kit.hide()
		g.show_dressing_view(who)
		return
	g.stop_dressing_view(dt)
	g.gear.support.visible=not bool(who.severed&12)
	if not is_instance_valid(player_kit) or player_kit.get_parent()!=gun:
		player_kit=gun.get_node_or_null("Dressing")
		if not player_kit:
			player_kit=med_kit(gun)
			player_kit.name="Dressing"
	player_kit.visible=false
	if who.hp<=0:
		gun.visible=false
		return
	if who.drop>0. or who.unarmed() or who.lost_gun(g.active_weapon):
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
func treatment_blend():
	if not enemy.field_dressing or enemy.heal<=0.:return 0.
	var phase=enemy.treatment_progress()
	return smoothstep(0.,.085,phase)*(1.-smoothstep(.93,1.,phase))

func pose_bot(c):
	var lift=0.
	bot_kit.visible=false
	treatment_ribbon.visible=false
	var treating=treatment_blend()
	if treating>0.:
		c.rifle.position=c.rifle.position.lerp(Vector3(.21,-.93,.19),treating)
		c.rifle.rotation.x=lerpf(c.rifle.rotation.x,1.16,treating)
		c.classic_body.rotation.x=treating*(.28 if enemy.treatment_zone>=4 else .19)
	else:c.classic_body.rotation.x=0.
	if enemy.heal>0 and not enemy.field_dressing:lift=sin(PI*enemy.treatment_progress())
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
		elif enemy.wrapped==1:
			injured_marker.visible=true
			if g.shared_combat_path() and enemy.chest_contact.is_finite():
				injured_marker.position=chest_treatment_site(c)
			else:
				injured_marker.position=Vector3(.065,-.54,.267)

func chest_treatment_site(c) -> Vector3:
	var point=c.actor.to_local(c.classic_body.to_global(enemy.chest_contact))
	var outward=Vector3(point.x,0.,point.z).normalized()
	return point+(outward if not outward.is_zero_approx() else Vector3.BACK)*.014

func treat_palm(c,j,grip):
	var phase=enemy.treatment_progress()
	var zone=enemy.treatment_zone
	var injured=-1
	if zone in [2,3]:injured=zone-2
	var worker=1-injured if injured>=0 else (0 if enemy.left else 1)
	var side=-1. if worker==0 else 1.
	var site=Vector3(.015,-.54,.20)
	if zone==1 and g.shared_combat_path() and enemy.chest_contact.is_finite():
		site=chest_treatment_site(c)
	var steady=site+Vector3(-side*.11,-.023,.13)
	if injured>=0:
		var arm_side=-side
		var wrist=Vector3(-arm_side*.015,-.49,.37)
		var elbow=Vector3(.304*arm_side,-.365,0.).lerp(wrist,.5)+Vector3(arm_side*.085,-.16+.05*c.load_pose,-.034)
		site=elbow.lerp(wrist,.55)+Vector3(0.,.039,.018)
		steady=wrist
	elif zone>=4:
		site=c.actor.to_local(c.joints[zone-4][1].global_position)+Vector3(0.,.035,.057)
		steady=site+Vector3(-side*.099,.02,.12)
	if j!=worker:return grip.lerp(steady,treatment_blend())
	var pull=smoothstep(.27,.47,phase)
	var approach=smoothstep(.085,.24,phase)
	var reach=site+Vector3(side*.076,.041,.105)*(1.-approach)+Vector3(side*.136,.084,.072)*pull
	if phase>=.53:
		var turn=clampf((phase-.54)/.365,0.,1.)*TAU*1.35
		reach=site+Vector3(side*.12*cos(turn),.086*sin(turn),.089)
	bot_kit.position=reach
	bot_kit.rotation.z=-.51*side+.31*sin(TAU*phase)
	bot_kit.visible=phase>.063 and phase<.959
	animate_treatment(bot_kit,phase,true)
	if phase>=.58 and phase<.915:
		var end=reach+Vector3.UP*.021
		var ribbon=end-site
		treatment_ribbon.position=site+ribbon*.5
		treatment_ribbon.basis=Basis(Quaternion(Vector3.UP,ribbon.normalized()))*Basis.from_scale(Vector3(.047,ribbon.length(),.007))
		treatment_ribbon.visible=true
	return grip.lerp(reach-Vector3.UP*.039,treatment_blend())

func palm_pos(c,j,grip,shoulder):
	var support=j==(0 if enemy.left else 1)
	if enemy.drop>0:
		var r=1.-enemy.drop/HANDOVER
		return grip.lerp(shoulder+Vector3(.0,-.39,.16),smoothstep(.05,.23,r)*(1.-smoothstep(.65,.96,r)))
	if enemy.heal>0:
		if enemy.field_dressing:return treat_palm(c,j,grip)
		var t=enemy.treatment_progress()
		var target=Vector3(.075 if support else -.028,-.56+.069*sin(t*TAU*3),.282)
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
			var entry=bullet(c,true,origin,dir,5)
			zone=entry[0]
			dist=entry[1]
			victim=c
		for other in g.squad.units:
			if human and other==c:continue
			var contact=other.fight.bullet(other,false,origin,dir,5)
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
		contacts[victim][zone]=g.Flight.hit(origin,dir,5,dist)
		record_hit(groups,victim,zone,g.gear.pellet(zone,dist))
	var message=""
	for unit in groups:
		for z in [4,5,2,3,1,0]:
			if groups[unit][z]<=0:continue
			message=unit.fight.strike(unit,human,z,groups[unit][z],true,contacts[unit][z])
			if (unit.fight.player if human else unit.fight.enemy).hp<=0:break
	return [first,nearest,message,first_unit]
