extends RefCounted

const OPTICS=["Thước ngắm chữ U", "Red dot 1×", "Ống ngắm 2×", "Ống ngắm 4×"]
const BARRELS=["Tiêu chuẩn", "Nòng ngắn", "Nòng dài", "Bù giật", "Giảm chớp"]
const ADS_TIME=[1.,.87,1.18,1.10,1.12]
const RECOIL=[1.,1.18,.92,.72,.96]
const SPREAD=[1.,1.14,.80,1.07,1.]
const FLASH=[1.,1.16,1.,1.15,.25]
const MUZZLE_EXTRA=[0.,.055,.156,.087,.173]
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
		g.mesh(holder,Vector3(0,.083,z),Vector3(.092,.037,.15),dark)
		if parts.x==1:
			for side in [-1.,1.]:
				g.mesh(holder,Vector3(side*.042,.133,z),Vector3(.018,.076,.064),dark)
			g.mesh(holder,Vector3(0,.172,z),Vector3(.102,.015,.064),dark)
		else:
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
