extends RefCounted
const NAMES=["P9","V12","ARC","L40","S7","SG8","R6"]
const TYPES=["LỤC","TIỂU LIÊN","TRƯỜNG","TỈA","TỈA","SHOTGUN","LỤC"]
const A=preload("res://attachments.gd")

static func valid(row):
	if not row is Array or row.size()!=3:return false
	for n in row:
		if not n is int or n<0 or n>6:return false
	if row[0] not in [0,6] or row[1]==row[2]:return false
	for i in [1,2]:
		if row[i] in [0,6] and row[i]!=row[0]:return false
	return true

static func summary(row):
	return "1  %s    /    2  %s    /    3  %s"%[NAMES[row[0]],NAMES[row[1]],NAMES[row[2]]]

static func valid_parts(values):
	if not values is Array or values.size()!=6:return false
	for value in values:
		if not value is int or not legal(value):return false
	return true

static func choose(r,row,parts):
	var g=r.g
	g.shell(7,"")
	g.label("TRANG BỊ    /    Ba vị trí",87,104,30,g.accent)
	g.label("Chọn thêm một khẩu lục cùng mẫu để dùng song súng.",88,157,18,g.DIM)
	for i in 3:
		var x=86+i*373
		g.label("%d    •    %s"%[i+1,"Lục bắt buộc" if not i else "Vũ khí"],x,211,20)
		var y=246
		for n in [0,6,1,2,3,4,5]:
			if not i and n not in [0,6]:continue
			if i and n in [0,6] and row[0]!=n:continue
			var next=row.duplicate()
			if not i:
				for j in [1,2]:
					if next[j]==row[0]:next[j]=n
			elif n==row[3-i]:next[3-i]=row[i]
			next[i]=n
			g.btn(TYPES[n]+"   /   "+NAMES[n]+("   ×2" if i and n==row[0] else ""),x,y,345,choose.bind(r,next,parts),row[i]==n,36)
			y+=43
		g.btn("Phụ kiện  •  "+NAMES[row[i]],x,552,345,choose_parts.bind(r,row,parts,i),false,37)
	g.label(summary(row),89,613,22,g.accent)
	g.btn("Xác nhận",831,604,345,r.accept_kit.bind(row,parts),true)
	g.hint_line.text="Đổi súng bằng 1 / 2 / 3   •   "+g.key_label(g.key(g.MOD_KEY))+" lắp phụ kiện trong trận"

static func choose_parts(r,row,parts,slot):
	var g=r.g
	g.shell(7,"")
	var id=int(row[slot])%6
	var current=decode(parts[id])
	g.label("Phụ kiện  /  "+NAMES[row[slot]],86,103,30,g.accent)
	g.label("Ống ngắm",86,181,19,g.DIM)
	for i in A.OPTICS.size():
		g.btn(A.OPTICS[i],86+i%4*278,218+int(i/4.)*54,257,edit_parts.bind(r,row,parts,slot,0,i),current.x==i)
	g.label("Nòng súng",86,340,19,g.DIM)
	for i in A.BARRELS.size():
		g.btn(A.BARRELS[i],86+i%5*222,374,206,edit_parts.bind(r,row,parts,slot,1,i),current.y==i)
	g.btn("Đèn",86,464,205,edit_parts.bind(r,row,parts,slot,2,current.z^1),bool(current.z&1))
	g.btn("Laser",308,464,205,edit_parts.bind(r,row,parts,slot,2,current.z^2),bool(current.z&2))
	g.btn("← Trang bị",86,604,225,choose.bind(r,row,parts))
	g.btn("Xác nhận",831,604,345,r.accept_kit.bind(row,parts),true)

static func edit_parts(r,row,parts,slot,kind,value):
	var next=parts.duplicate()
	var id=int(row[slot])%6
	var fit=decode(next[id])
	fit[kind]=value
	next[id]=encode(fit)
	choose_parts(r,row,next,slot)

static func encode(v):
	return v.x+8*v.y+64*v.z

static func decode(n):
	return Vector3i(n&7,(n>>3)&7,(n>>6)&3)

static func legal(n):
	var v=decode(n)
	return n>=0 and n<256 and v.x<A.OPTICS.size() and v.y<A.BARRELS.size()

static func revolver(g,parent):
	var steel=Color("586573")
	var frame=Color("252e37")
	g.mesh(parent,Vector3(0,.07,-.096),Vector3(.065,.025,.218),frame)
	var hammer=g.mesh(parent,Vector3(0,.066,.023),Vector3(.029,.055,.028),steel)
	hammer.rotation.x=.55
	g.mesh(parent,Vector3(0,.005,-.006),Vector3(.083,.102,.046),frame)
	var handle=g.mesh(parent,Vector3(0,-.084,-.027),Vector3(.058,.132,.06),Color("744836"))
	handle.rotation.x=-.16
	g.mesh(parent,Vector3(0,-.145,-.018),Vector3(.063,.013,.063),frame)
	g.mesh(parent,Vector3(0,-.045,-.073),Vector3(.018,.04,.013),steel)
	g.mesh(parent,Vector3(0,-.068,-.077),Vector3(.021,.009,.073),frame)
	var cylinder=A.tube(parent,Vector3(0,.008,-.083),.129,.112,steel,24)
	cylinder.name="Cylinder"
	var drum=Node3D.new()
	parent.add_child(drum)
	drum.name="Drum"
	drum.position=cylinder.position
	cylinder.reparent(drum,false)
	cylinder.position=Vector3.ZERO
	for i in 6:
		var a=TAU*i/6.
		A.tube(drum,Vector3(.06*cos(a),.06*sin(a),0),.018,.082,frame,10)
		A.tube(drum,Vector3(.042*cos(a),.042*sin(a),.059),.022,.008,Color("bb9257"),12)
	A.tube(parent,Vector3(0,.031,-.232),.057,.213,steel)
	A.tube(parent,Vector3(0,.031,-.339),.038,.007,frame)
	g.mesh(parent,Vector3(0,.065,-.224),Vector3(.031,.017,.21),frame)
	g.mesh(parent,Vector3(0,.082,-.313),Vector3(.012,.02,.024),Color("e7aa55"))

var panel
var draft=Vector3i.ZERO
var elapsed=0.
var installing=false
var raised=0.
var second
var laser
var built=-1
var heat=[]
var thermal_clock=0.
const HOT=1<<16

func opened():
	return is_instance_valid(panel) and panel.visible

func close():
	if is_instance_valid(panel):
		panel.hide()
		panel.queue_free()
	panel=null

func open(g):
	draft=g.gear.parts
	g.actions.clear()
	g.locked[10]=false
	g.zoomed=false
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	draw_panel(g)

func draw_panel(g):
	close()
	panel=Control.new()
	g.ui.add_child(panel)
	panel.z_index=40
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var start=g.ui.get_child_count()
	g.panel(812,95,433,516,g.PANEL)
	g.label("XƯỞNG DÃ CHIẾN",837,117,22,g.accent)
	g.label("Ống ngắm",837,166,16,g.DIM)
	for i in A.OPTICS.size():
		g.btn(A.OPTICS[i],836+i%2*193,194+int(i/2)*42,185,change.bind(g,0,i),draft.x==i,36)
	g.label("Nòng súng",837,366,16,g.DIM)
	for i in A.BARRELS.size():
		g.btn(A.BARRELS[i],836+i%3*129,394+int(i/3)*40,124,change.bind(g,1,i),draft.y==i,35)
	g.btn("Đèn   /   "+g.key_label(g.key(g.LAMP_KEY)),836,481,185,change.bind(g,2,draft.z^1),bool(draft.z&1),37)
	g.btn("Laser",1029,481,185,change.bind(g,2,draft.z^2),bool(draft.z&2),37)
	g.btn("Hủy",836,540,145,finish.bind(g,false),false,45)
	g.btn("Lắp phụ kiện",992,540,222,finish.bind(g,true),true,45)
	for i in range(g.ui.get_child_count()-1,start-1,-1):
		g.ui.get_child(i).reparent(panel,false)
	panel.move_child(panel.get_child(-1),0)

func change(g,k,v):
	draft[k]=v
	draw_panel(g)

func finish(g,apply):
	close()
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	g.actions.clear()
	if apply:
		installing=true
		elapsed=0.

func handle(g,e,code):
	if not g.room.game.me:return false
	var u=g.room.game.me
	if opened():
		if code and e.pressed and code in [KEY_ESCAPE,g.key(g.MOD_KEY)]:finish(g,false)
		return true
	if installing:return true
	if code==g.key(g.MOD_KEY):
		if e.pressed and not e.is_echo() and not u.busy() and not g.gear.menu and not g.blade.active() and not u.body.lost_gun(u.gun) and u.body.can_attack():open(g)
		return true
	if code==KEY_V and g.key(15)==KEY_3:
		if e.pressed:g.room.game.action("knife")
		return true
	if g.gear.menu:return false
	if code in [KEY_1,KEY_2,KEY_3,g.key(11)] or (e is InputEventMouseButton and e.button_index in [4,5]):
		if e.pressed and not e.is_echo():
			var index=code-KEY_1 if code in [KEY_1,KEY_2,KEY_3] else posmod(u.slot+( -1 if e is InputEventMouseButton and e.button_index==5 else 1),3)
			g.room.game.action("slot",index)
		return true
	return false


var warm_material
var prev_rig
var lever
var pistols=[]

func sync(g,u):
	var key=u.gun*1024+encode(u.parts)+256*int(u.twin)
	if built==key and is_instance_valid(prev_rig) and prev_rig==g.rig:return
	built=key
	g.gear.equip(u.gun,u.parts)
	prev_rig=g.rig
	pistols.clear()
	laser=null
	lever=null
	if u.gun==0 and u.wheel:
		revolver(g,g.rig)
		lever=g.rig.get_node("Drum")
		var pin=BoxMesh.new()
		pin.size=Vector3.ONE*.006
		g.rig.mesh=pin
		g.moving_part.mesh=pin
	if u.twin:
		for hand_index in 2:
			var holder=Node3D.new()
			g.weapon.add_child(holder)
			for item in [g.rig,g.moving_part,g.gear.mag,g.hands,g.gear.empty,g.burst]:
				holder.add_child(item.duplicate())
			var optics=g.weapon.get_node_or_null("WeaponAttachments")
			if optics and u.parts.x in [1,6]:holder.add_child(optics.duplicate())
			pistols.append(holder)
		pistols[1].scale.x=-1.
	if u.parts.z&2:
		laser=g.mesh(g.weapon,Vector3.ZERO,Vector3.ONE,Color("ff3737"))
		var mat=StandardMaterial3D.new()
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color=Color("ff3344")
		laser.material_override=mat
		laser.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if u.parts.x==5:
		g.cam.cull_mask &= ~HOT
		g.gear.scope_camera.cull_mask |= HOT
		thermal_clock=0.

func thermal(g,dt):
	thermal_clock-=dt
	if thermal_clock>0:return
	thermal_clock=.35
	if not warm_material:
		warm_material=g.material_for(g.make_shader("shader_type spatial; render_mode unshaded, shadows_disabled, fog_disabled; void vertex(){ VERTEX+=NORMAL*.003; } void fragment(){ ALBEDO=vec3(1.,0.,0.); }"))
	var actors=[]
	for c in g.squad.units:
		if c.fight.enemy.hp>0:actors.append(c.actor)
	for unit in g.room.game.units.values():
		if unit!=g.room.game.me and unit.body.hp>0:actors.append(unit.c.actor)
	for marker in heat:
		if is_instance_valid(marker) and not actors.has(marker.get_meta("actor")):marker.queue_free()
	heat=heat.filter(func(m):return is_instance_valid(m) and not m.is_queued_for_deletion())
	for actor in actors:
		if not is_instance_valid(actor):continue
		for obj in actor.find_children("*","MeshInstance3D",true,false):
			if obj.layers==HOT or not obj.mesh or obj.has_node("HeatSkin") or obj.get_parent().name=="HeatSkin":continue
			if not obj.is_visible_in_tree() or obj.get_aabb().size.length()<.115:continue
			var mark=MeshInstance3D.new()
			mark.mesh=obj.mesh
			mark.name="HeatSkin"
			mark.material_override=warm_material
			mark.layers=HOT
			mark.set_meta("actor",actor)
			mark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			obj.add_child(mark)
			heat.append(mark)

func pose(g,u,dt):
	var gear=g.gear
	if u.body.busy() or u.body.hp<=0 or u.body.lost_gun(u.gun):
		if opened():finish(g,false)
		installing=false
		raised=0.
	if not u.twin and u.parts.x==5 and g.ads>.35:thermal(g,dt)
	if u.parts.x>=2 and u.parts.x<=5 and g.ads>.85:
		gear.tipline.text="Tâm chuẩn   %d m   •   %d×"%[g.Flight.ZERO[6 if u.wheel and u.gun==0 else u.gun],A.POWER[u.parts.x]]
	if is_instance_valid(laser):
		var origin=Vector3(-.074,.008,-g.MUZZLES[u.gun]*.61-.077)
		var end=g.weapon.to_local(g.cam.global_position-g.cam.global_basis.z*1.7)
		laser.position=(origin+end)*.5
		laser.basis=Basis.looking_at(end-origin).scaled_local(Vector3(.002,.002,origin.distance_to(end)))
		laser.visible=g.ads<.85 and not opened() and not installing and g.rig.visible
	if u.gun==0:
		var phase=1.-u.reload_time/gear.SECS[0]
		var arch=sin(PI*phase)
		if u.wheel:
			gear.mag.visible=false
			gear.empty.visible=false
			lever.rotation.z=TAU*(float(u.clip[0])/6.+phase)
			lever.position.x=-arch*.065
		if u.twin and not pistols.is_empty():
			pose_pistols(g,u,dt)
		else:
			gear.title.text=("%s   %02d / %02d" % ["R6" if u.wheel else "P9",u.clip[0],u.capacity(0)])+("    Nạp đạn" if u.reload_time>0 else "")
		gear.bar.size.x=gear.bar.get_meta("full_width")*float(u.clip[0]+(u.off_clip if u.twin else 0))/(u.capacity(0)*(2 if u.twin else 1))
	if u.twin:
		gear.tipline.text="%s  Tay trái   •   %s  Tay phải   •   %s  Nạp"%[g.key_label(g.key(9)),g.key_label(g.key(10)),g.key_label(g.key(12))]
	elif g.ads<.85 or u.parts.x not in [2,3,4,5]:
		gear.tipline.text="1–3  Súng   •   %s  Lắp   •   %s  Dao"%[g.key_label(g.key(g.MOD_KEY)),"V" if g.key(15)==KEY_3 else g.key_label(g.key(15))]
	if installing:
		elapsed+=dt
		if elapsed>=.65:
			g.room.game.action("fit",(u.gun<<8)|encode(draft))
			installing=false
	raised=move_toward(raised,1. if opened() or installing else 0.,dt*3.5)
	if raised>0:
		var f=smoothstep(0.,1.,raised)
		var reach=sin(PI*elapsed/.65) if installing else 0.
		g.weapon.position+=Vector3(-.043,.009,-.015)*f
		g.weapon.rotation+=Vector3(.18,-.79,-.39)*f
		gear.support.position+=Vector3(.05,.115,.16)*reach
		gear.support.rotation.z+=.62*reach
		var holder=g.weapon.get_node_or_null("WeaponAttachments")
		if holder:holder.position.y=.05*reach


var pistol_kick=Vector2.ZERO

func pistol_flash(hand_index: int):
	pistol_kick[hand_index]=1.

func pose_pistols(g,u,dt):
	var gear=g.gear
	var shown=g.rig.visible and u.body.heal<=0
	for node in [g.rig,g.moving_part,gear.mag,gear.empty,g.hands,gear.support,g.burst]:
		node.hide()
	var optic=g.weapon.get_node_or_null("WeaponAttachments")
	if optic:optic.hide()
	for side in 2:
		var holder=pistols[side]
		holder.visible=shown
		var sign_x=1. if side==0 else -1.
		var phase=u.pistol_reload_phase(side)
		var arch=sin(PI*phase)
		var kick=pistol_kick[side]
		var recoil=kick*kick
		holder.position=Vector3(-.34 if side else 0.,arch*.135,-arch*.024+recoil*.036)
		holder.rotation=Vector3(recoil*.095+arch*.21,sign_x*arch*.17,-sign_x*arch*.67)
		holder.get_child(5).visible=g.opt("Flash") and kick>.66
		var magazine=holder.get_child(2)
		var empty=holder.get_child(4)
		magazine.visible=not u.wheel and (phase<.20 or phase>.47)
		empty.visible=not u.wheel and phase>=.20 and phase<.49
		if u.wheel:
			var drum=holder.get_child(0).get_node("Drum")
			drum.rotation.z=TAU*(float(u.pistol_rounds(side))/6.+phase)
			drum.position.x=-arch*.074
		else:
			var eject=clampf((phase-.20)/.29,0.,1.)
			empty.position=Vector3(-.026*eject,-.32*eject,.036*eject)
			empty.rotation=Vector3(eject*.58,eject*.19,-eject*.26)
			var seat=smoothstep(.49,.79,phase)
			magazine.position=Vector3(.025,-.28,.038)*(1.-seat) if phase>.47 else Vector3.ZERO
		pistol_kick[side]=move_toward(kick,0.,dt*8.)
	gear.title.text="%s   Trái %02d/%02d   •   Phải %02d/%02d"%["R6" if u.wheel else "P9",u.off_clip,u.capacity(0),u.clip[0],u.capacity(0)]
