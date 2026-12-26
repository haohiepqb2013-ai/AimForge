extends RefCounted

const OPTICS=["Thước ngắm chữ U", "Red dot 1×", "Ống ngắm 2×", "Ống ngắm 4×","Ống ngắm 8×","Nhiệt 4×","Red dot mini"]
const POWER=[1.,1.,2.,4.,8.,4.,1.]
const BARRELS=["Tiêu chuẩn", "Nòng ngắn", "Nòng dài", "Bù giật", "Giảm chớp"]
const ADS_TIME=[1.,.87,1.18,1.10,1.12]
const RECOIL=[1.,1.18,.92,.72,.96]
const SPREAD=[1.,1.14,.80,1.07,1.]
const FLASH=[1.,1.16,1.,1.15,.25]
const MUZZLE_EXTRA=[0.,.055,.156,.087,.173]
const RED_DOT_HEIGHT=.146
const SCOPE_HEIGHT=.149
const EYEPIECE_DIAMETER=.119
const SCOPE_GLASS_OFFSET=.009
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
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform sampler2D scope_view : repeat_disable, filter_linear;
uniform float eye_alignment=0.0;
uniform float power=2.0;
uniform bool thermal=false;
void fragment(){
	vec2 p=UV-.5;
	float r=length(p);
	if(r>.497)discard;
	vec3 image=texture(scope_view,UV).rgb;
	if(thermal){
		float energy=dot(image,vec3(.299,.587,.114));
		float hot=smoothstep(.42,.83,image.r-max(image.g,image.b));
		image=mix(vec3(.055,.09,.15)+energy*vec3(.28,.33,.36),vec3(1.,.89,.51),hot);
	}
	float aa=max(fwidth(p.x),fwidth(p.y));
	float thin=1.0-smoothstep(.0012,.0012+aa,min(abs(p.x),abs(p.y)));
	float thick=thin*smoothstep(.19,.31,r);
	thick=max(thick,(1.0-smoothstep(.005,.005+aa,min(abs(p.x),abs(p.y))))*smoothstep(.28,.4,r));
	float marks=0.0;
	if(power>3.0 && p.y>.032 && p.y<.25){
		float tick=abs(fract(p.y/.044+.5)-.5)*.044;
		marks=(1.0-smoothstep(.001,.001+aa,tick))*(1.0-smoothstep(.016,.016+aa,abs(p.x)));
	}
	float reticle=max(max(thick,thin*.82)*smoothstep(.003,.008,r),marks);
	float aperture=smoothstep(.02,.9,eye_alignment)*.45;
	float pupil=1.0-smoothstep(aperture*.86,aperture+.022,length(p+vec2(0.,(1.0-eye_alignment)*.12)));
	vec3 inside=mix(image*vec3(.94,.98,.96),vec3(.025,.033,.028),reticle*.88);
	vec3 glass=vec3(.029,.064,.069)+vec3(.027,.052,.048)*exp(-pow((p.y+p.x*.48+.19)*9.0,2.0));
	ALBEDO=mix(glass,inside,pupil*smoothstep(.08,.68,eye_alignment));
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
		if parts.x in [1,6]:
			mount_reflex(g,holder,gun,parent==g.weapon)
			if parts.x==6:
				var mini=holder.get_node("ReflexSight")
				mini.scale=Vector3.ONE*.63
				mini.position.y=.024
		else:mount_scope(g,holder,gun,parts.x)
	if parts.z&2:
		tube(holder,Vector3(-.074,.008,-g.MUZZLES[gun]*.61),.039,.14,dark)
		tube(holder,Vector3(-.074,.008,-g.MUZZLES[gun]*.61-.072),.028,.009,Color("ff3131"))
	if parts.z&1:
		tube(holder,Vector3(.092,.006,-g.MUZZLES[gun]*.63),.063,.151,dark)
		tube(holder,Vector3(.092,.006,-g.MUZZLES[gun]*.63-.077),.054,.008,Color("c5d1bd"))
	if parts.y>0:
		var length=[0.,.070,.20,.111,.22][parts.y]
		var width=[0.,.063,.057,.091,.103][parts.y]
		tube(holder,Vector3(0,.008,-g.MUZZLES[gun]-length*.28),width,length,dark)
		if parts.y in [3,4]:tube(holder,Vector3(0,.008,-g.MUZZLES[gun]-length*.67),width*1.05,.027,trim)
	return holder

static func scope_rear_z(gun: int,optic: int) -> float:
	return (-.11 if gun==0 else -.20)+(.115 if optic==2 else .152)

static func mount_scope(g,holder: Node3D,gun: int,optic: int):
	var z=-.11 if gun==0 else -.20
	var rear=scope_rear_z(gun,optic)
	var mount=Node3D.new()
	mount.name="ScopeBody"
	holder.add_child(mount)
	var steel=Color("3b4448")
	var rubber=Color("20262a")
	for offset in [-.052,.049]:
		g.mesh(mount,Vector3(0,.087,z+offset),Vector3(.079,.052,.037),steel)
	tube(mount,Vector3(0,SCOPE_HEIGHT,z),.098,.222 if optic==2 else .292,steel,32)
	tube(mount,Vector3(0,SCOPE_HEIGHT,z-(.098 if optic==2 else .144)),.141 if optic==2 else .163,.067,steel,32)
	tube(mount,Vector3(0,SCOPE_HEIGHT,rear-.038),.142,.037,steel,32)
	var rim=MeshInstance3D.new()
	var rubber_ring=TorusMesh.new()
	rubber_ring.inner_radius=.060
	rubber_ring.outer_radius=.076
	rubber_ring.rings=40
	rubber_ring.ring_segments=10
	var rim_material=StandardMaterial3D.new()
	rim_material.albedo_color=rubber
	rim_material.roughness=.84
	rubber_ring.material=rim_material
	rim.mesh=rubber_ring
	rim.position=Vector3(0,SCOPE_HEIGHT,rear-.003)
	rim.rotation.x=PI*.5
	rim.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mount.add_child(rim)
	for i in range(3):
		tube(mount,Vector3(0,SCOPE_HEIGHT,rear-.021-i*.009),.140,.004,Color("4d5656"),32)
	var dial=tube(mount,Vector3(0,.209,z+.012),.052,.041,rubber)
	dial.rotation=Vector3.ZERO
	var side=tube(mount,Vector3(.058,SCOPE_HEIGHT,z+.014),.041,.033,rubber)
	side.rotation=Vector3(0,0,PI*.5)
	g.mesh(mount,Vector3(0,.23,z+.013),Vector3(.017,.004,.006),Color("d3c4a0"))
	var eye=MeshInstance3D.new()
	eye.name="Eyepiece"
	eye.position=Vector3(0,SCOPE_HEIGHT,rear+SCOPE_GLASS_OFFSET)
	var disc=QuadMesh.new()
	disc.size=Vector2.ONE*EYEPIECE_DIAMETER
	eye.mesh=disc
	eye.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mount.add_child(eye)
	var material=g.material_for(g.make_shader(LENS))
	material.set_shader_parameter("power",POWER[optic])
	material.set_shader_parameter("thermal",optic==5)
	if optic>=4:
		tube(mount,Vector3(0,SCOPE_HEIGHT,z-.112),.174,.026,Color("ce7336" if optic==5 else "48596d"),32)
		if optic==5:g.mesh(mount,Vector3(-.072,.16,z),Vector3(.061,.065,.103),steel)
	eye.material_override=material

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

static func tube(parent: Node3D,pos: Vector3,width: float,length: float,color: Color,segments=16):
	var mesh=CylinderMesh.new()
	mesh.top_radius=width*.5
	mesh.bottom_radius=width*.5
	mesh.height=length
	mesh.radial_segments=segments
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
