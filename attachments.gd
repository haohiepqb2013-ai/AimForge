extends RefCounted

const OPTICS=["Thước ngắm chữ U", "Red dot 1×", "Ống ngắm 2×", "Ống ngắm 4×"]
const BARRELS=["Tiêu chuẩn", "Nòng ngắn", "Nòng dài", "Bù giật", "Giảm chớp"]
const ADS_TIME=[1.,.87,1.18,1.10,1.12]
const RECOIL=[1.,1.18,.92,.72,.96]
const SPREAD=[1.,1.14,.80,1.07,1.]
const FLASH=[1.,1.16,1.,1.15,.25]
const MUZZLE_EXTRA=[0.,.055,.156,.087,.173]
const RED_DOT_HEIGHT=.146
const REFLEX_GLASS="""
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
void fragment(){
	vec2 p=UV*2.0-1.0;
	float edge=smoothstep(.50,1.0,max(abs(p.x),abs(p.y)));
	float angle=1.0-abs(dot(normalize(VIEW),NORMAL));
	float streak=exp(-pow((p.y+p.x*.46+.61)*7.0,2.0))*angle;
	ALBEDO=mix(vec3(.08,.25,.29),vec3(.53,.77,.80),streak+.27*edge);
	ALPHA=clamp(.035+.15*edge+.13*angle+.13*streak,.035,.39);
}
"""
const LENS="""
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float zoom=2.0;
void fragment(){
	vec2 p=UV-.5;
	float r=length(p);
	vec3 image=texture(screen,vec2(.5)+(SCREEN_UV-vec2(.5))/zoom).rgb;
	float reticle=max(1.0-smoothstep(.001,.004,abs(p.x)),1.0-smoothstep(.001,.004,abs(p.y)));
	reticle*=smoothstep(.009,.025,r);
	vec3 inside=mix(image,image*vec3(.85,.92,.88),smoothstep(.12,.47,r));
	inside=mix(inside,vec3(.045,.055,.048),reticle*.90);
	COLOR=vec4(mix(inside,vec3(.025,.032,.035),smoothstep(.45,.466,r)),1.0-smoothstep(.488,.498,r));
}
"""

static func selected(profile: ConfigFile,gun: int) -> Vector3i:
	var row=profile.get_value("attachments",str(gun),Vector3i.ZERO)
	if not row is Vector3i:return Vector3i.ZERO
	return Vector3i(clampi(row.x,0,OPTICS.size()-1),clampi(row.y,0,BARRELS.size()-1),clampi(row.z,0,1))

static func bot_preset(mode: int,gun: int,slot: int,stage: int) -> Vector3i:
	if mode==0:return Vector3i.ZERO
	var optic=2 if gun in [3,4] else 1
	var barrel=[1,3,2,4][posmod(slot+stage+gun,4)]
	return Vector3i(optic,barrel,int(posmod(slot+stage,3)==0))

static func build_visual(g,parent: Node3D,gun: int,parts: Vector3i) -> Node3D:
	var holder=Node3D.new()
	holder.name="WeaponAttachments"
	parent.add_child(holder)
	var dark=Color("26313a")
	var trim=Color("687681")
	if parts.x>0:
		var z=-.11 if gun==0 else -.20
		if parts.x==1:
			mount_reflex(g,holder,gun,parent==g.weapon)
		else:
			g.mesh(holder,Vector3(0,.083,z),Vector3(.092,.037,.15),dark)
			tube(holder,Vector3(0,.142,z),.124,.23 if parts.x==2 else .33,dark)
			tube(holder,Vector3(0,.142,z+.09),.136,.037,trim)
	if parts.z:
		tube(holder,Vector3(.092,.006,-g.MUZZLES[gun]*.63),.063,.151,dark)
		tube(holder,Vector3(.092,.006,-g.MUZZLES[gun]*.63-.077),.054,.008,Color("c5d1bd"))
	if parts.y>0:
		var length=[0.,.070,.20,.111,.22][parts.y]
		var width=[0.,.063,.057,.091,.103][parts.y]
		tube(holder,Vector3(0,.008,-g.MUZZLES[gun]-length*.28),width,length,dark)
		if parts.y in [3,4]:tube(holder,Vector3(0,.008,-g.MUZZLES[gun]-length*.67),width*1.05,.027,trim)
	return holder

static func mount_reflex(g,holder: Node3D,gun: int,viewmodel: bool):
	var mount=Node3D.new()
	mount.name="ReflexSight"
	mount.position.z=-.045 if gun==0 else -.085
	holder.add_child(mount)
	g.art(mount,"lens1",g.weapon_mat if viewmodel else null)
	var base=Color("20282b")
	var brass=Color("a38d66")
	g.mesh(mount,Vector3(0,.065,-.051),Vector3(.143,.014,.130),base)
	var cap=tube(mount,Vector3(.072,.097,-.076),.036,.023,base)
	cap.rotation=Vector3(0,0,PI*.5)
	var collar=tube(mount,Vector3(.084,.097,-.076),.030,.006,brass)
	collar.rotation=Vector3(0,0,PI*.5)
	var quality=int(g.opt("Quality")) if viewmodel else g.enemy_tier()
	if quality>=2:
		# A witness mark on the dial and shallow serrations on its grip.
		g.mesh(mount,Vector3(.088,.099,-.076),Vector3(.004,.005,.021),base)
		if quality==3:
			for i in range(8):
				var a=i*TAU/8.
				var grip=g.mesh(mount,Vector3(.073,.097+cos(a)*.018,-.076+sin(a)*.018),Vector3(.019,.003,.004),brass)
				grip.rotation.x=a
	var glass=MeshInstance3D.new()
	glass.name="ReflexGlass"
	var panel=QuadMesh.new()
	panel.size=Vector2(.096,.086)
	glass.position=Vector3(0,RED_DOT_HEIGHT,-.076)
	glass.mesh=panel
	glass.material_override=g.gear.reflex_glass_material()
	glass.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mount.add_child(glass)

static func tube(parent: Node3D,pos: Vector3,width: float,length: float,color: Color):
	var mesh=CylinderMesh.new()
	mesh.top_radius=width*.5
	mesh.bottom_radius=width*.5
	mesh.height=length
	mesh.radial_segments=16
	mesh.rings=0
	var material=StandardMaterial3D.new()
	material.albedo_color=color
	material.roughness=.62
	mesh.material=material
	var node=MeshInstance3D.new()
	node.mesh=mesh
	node.position=pos
	node.rotation.x=PI*.5
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node
