extends RefCounted
# The field renderer uses the same cover volumes as Duel, with a separate
# lighting pass, sky and detailed geometry. It is allocated on first use only.
var g
var sun
var active=false
var area=0
var rng=RandomNumberGenerator.new()
var shaders={}
var terrain
var geometry
var unit
var steel
var scrub
var cached
var inst={}
func _init(game,light):
	g=game
	sun=light
func program(id,source):
	if not shaders.has(id):shaders[id]=g.make_shader(source)
	return shaders[id]
func mat(kind):
	var sh=g.material_for(program("field",FIELD))
	sh.set_shader_parameter("kind",kind)
	sh.set_shader_parameter("sector",area)
	sh.set_shader_parameter("grain",g.grain_map)
	sh.set_shader_parameter("quarry",cached)
	return sh
func configure():
	active=g.opt("Quality")==3
	sun.shadow_enabled=active
	var env=g.cam.environment
	env.fog_enabled=active
	if not active:
		if g.enemy_tier()>=2:
			area=g.current_map
			unit=mat(3)
			unit.set_shader_parameter("quarry",g.grain_map)
		sun.rotation_degrees=Vector3(-52,-28,0)
		sun.light_color=Color.WHITE
		sun.light_energy=1.15
		env.ambient_light_color=Color("ccdff3")
		env.ambient_light_energy=.65
		return
	area=g.current_map
	rng.seed=31275+area*71
	if cached==null:
		var noise=FastNoiseLite.new()
		noise.seed=1202
		noise.frequency=.079
		noise.fractal_octaves=7
		noise.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		var img=noise.get_seamless_image(1024,1024)
		img.generate_mipmaps()
		cached=ImageTexture.create_from_image(img)
	geometry=mat(0)
	terrain=mat(1)
	scrub=mat(2)
	unit=mat(3)
	steel=mat(4)
	var night=area==3
	sun.rotation_degrees=Vector3([-28,-24,-37,-36,-34][area],[141,132,155,124,139][area],0)
	sun.light_color=Color(["ffecd0","ffdbad","fff0d0","a6c2ff","ffefc8"][area])
	sun.light_energy=1.5 if not night else .59
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance=96.
	sun.directional_shadow_blend_splits=true
	sun.shadow_bias=.035
	sun.shadow_normal_bias=.64
	sun.shadow_blur=1.15
	env.ambient_light_color=Color("b8c7dd" if not night else "8296c1")
	env.ambient_light_energy=.55 if not night else .45
	env.fog_density=.0055 if not night else .009
	env.fog_sky_affect=0.
	env.fog_light_color=Color(["b9cbda","d8b189","b4bfc1","34446e","b3bfb4"][area])
	env.fog_light_energy=.97 if not night else .46
	env.fog_sun_scatter=.33
	var s=g.material_for(program("skies",SKY))
	s.set_shader_parameter("noise_field",g.grain_map)
	s.set_shader_parameter("sun_vector",sun.global_basis.z)
	s.set_shader_parameter("night",night)
	s.set_shader_parameter("horizon",Vector3(env.fog_light_color.r,env.fog_light_color.g,env.fog_light_color.b))
	env.sky.sky_material=s
func put_model(id,xyz,yaw=0.,size=Vector3.ONE):
	if not inst.has(id):inst[id]=[]
	inst[id].append(Transform3D(Basis(Vector3.UP,yaw) * Basis.from_scale(size),xyz))
func batch():
	for key in inst:
		var obj=g.art(g.arena,key)
		var count=inst[key].size()
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=obj.mesh
		mm.instance_count=count
		for i in count:mm.set_instance_transform(i,inst[key][i])
		g.arena.remove_child(obj)
		obj.queue_free()
		var field=MultiMeshInstance3D.new()
		field.multimesh=mm
		field.material_override=geometry
		if key in ["oak","grass","weeds","spruce0","spruce1","spruce2"]:field.material_override=scrub
		if key=="ridge":
			field.material_override=mat(5)
			field.material_override.set_shader_parameter("height_scale",inst[key][0].basis.y.length())
			field.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if key in ["wire","pole"]:field.material_override=steel
		if key in ["chips","grass"]:field.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.arena.add_child(field)
	inst.clear()
func lamp(at,tone,amp,radius):
	var l=OmniLight3D.new()
	l.position=at
	l.light_color=Color(tone)
	l.light_energy=amp
	l.omni_range=radius
	g.arena.add_child(l)
func plants(x,z,count,factor=1.):
	for i in count:
		var size=rng.randf_range(.29,1.12)*factor
		put_model("grass",Vector3(x+rng.randf_range(-.76,.76),0,z+rng.randf_range(-.71,.71)),rng.randf_range(-PI,PI),Vector3.ONE*size)
func fence(pos,yaw,n):
	var axis=Basis(Vector3.UP,yaw)
	for j in n:put_model("barred",pos+axis*Vector3((j-(n-1)*.5)*4,0,0),yaw)
	var sheet=MeshInstance3D.new()
	var quad=QuadMesh.new()
	quad.size=Vector2(n*4.,1.95)
	sheet.mesh=quad
	sheet.position=pos+Vector3.UP*1.76
	sheet.rotation.y=yaw
	sheet.material_override=g.material_for(program("fence",CHAIN))
	sheet.material_override.set_shader_parameter("span",quad.size)
	sheet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.arena.add_child(sheet)
func build():
	var duel=g.mode==4
	put_model("ridge",Vector3.ZERO,0,Vector3(1.,[1.44,1.11,.56,.7,.86][area],1.))
	for d in [-1,1]:
		fence(Vector3(21.75*d,0,-16),PI*.5,15)
		if not duel:fence(Vector3(0,0,-17+29.5*d),0,11)
		for z in [-44.,-26.,-8.,10.]:
			put_model("pole",Vector3(d*20.8,0,z),0)
			if z!=10:put_model("wire",Vector3(d*20.8,0,z))
			if area==3:lamp(Vector3(d*19.,5.2,z+2.),"ffc77f",2.3,15.)
		for j in 24:plants(d*20.8,-42.+j*2.25,4,1.62)
		for z in [-47.,14.]:put_model("tower",Vector3(17*d,0,z),d*.16,Vector3.ONE*(1.22 if area==2 else .93))
	for j in 164:
		var a=rng.randf_range(0.,TAU)
		var radius=rng.randf_range(32.,86.)
		var p=Vector3(cos(a)*radius,0,sin(a)*radius-16.)
		if abs(p.x)<23 and abs(p.z+16.)<32.:continue
		if area==1 and j%3!=0:continue
		if area in [2,3] and j%2==0:continue
		var scale=rng.randf_range(.7,1.9)
		var name="oak" if area==4 and j%2==0 else "spruce"+str(j%3)
		put_model(name,p,a,Vector3(scale*.86,scale,scale*.86))
	for k in range(-2,3):
		for d in [-1,1]:
			put_model("hangar",Vector3(15*k,0,-16+d*rng.randf_range(36.,43.)),PI*(1 if d>0 else 0),Vector3(1.,1.46 if area in [2,3] else .91,1.))
	for j in 5:
		put_model("vehicle",Vector3(25 if j%2==0 else -25,0,-39+j*10),.12 if j%2==0 else PI)
	if area in [2,3]:
		var city=g.art(g.arena,"map"+str(area),geometry)
		city.scale=Vector3(2.1,1.84,2.57)
		city.position=Vector3(0,-1.1,-3.7)
	if area==3:
		for p in [Vector3(8,4,-4),Vector3(-9,4,-23),Vector3(10,5,-33),Vector3(-12,4,1)]:
			lamp(p,"8fafff" if p.x<0 else "ff9454",2.32,15.)
	for j in 214:
		put_model("chips",Vector3(rng.randf_range(-20.,20.),0,rng.randf_range(-39.,7.)),rng.randf_range(0,TAU),Vector3.ONE*rng.randf_range(.22,.83))
	if duel:
		var layout=JSON.parse_string(FileAccess.get_file_as_string("res://art/routes.json"))[area]
		for b in layout:
			var k=[320,244,383,368,240,283].find(roundi(b[2]*100))
			put_model("shelter"+str(k),Vector3(b[0],0,b[1]))
			for d in [-1,1]:
				plants(b[0]+d*.37*b[2],b[1]+b[4]*.5,4)
				plants(b[0]-d*.33*b[2],b[1]-b[4]*.5,3)
		g.art(g.arena,"bays",geometry)
		if area==3:
			for j in 5:lamp(Vector3((j-2)*7.5,3.04,-36.9),"ffb994",2.,6.)
	if area==4:
		for i in 184:
			var pt=Vector3(rng.randf_range(-19.,19.),0,rng.randf_range(-38.,7.))
			for n in 2:
				var offset=Vector3(rng.randf_range(-.48,.48),0,rng.randf_range(-.48,.48))
				put_model("weeds",pt+offset,rng.randf_range(0.,TAU),Vector3.ONE*rng.randf_range(.38,1.09))
		for i in 209:plants(rng.randf_range(-19.,19.),rng.randf_range(-39.,5.),4,.76)
		for i in 16:plants(rng.randf_range(-4.,4.),rng.randf_range(-2.,4.5),4,.65)
	batch()
const SKY="""
shader_type sky;
uniform sampler2D noise_field : repeat_enable,filter_linear_mipmap;
uniform vec3 sun_vector;
uniform vec3 horizon;
uniform bool night;
float clouds(vec2 p){
	return texture(noise_field,p*.24).r*.63+texture(noise_field,p*.58).r*.22+texture(noise_field,p*1.3).r*.1+texture(noise_field,p*2.7).r*.05;
}
void sky(){
	vec3 d=normalize(EYEDIR);
	float y=max(0.,d.y);
	float disk=clamp(dot(d,normalize(sun_vector)),0.,1.);
	vec3 top=night?vec3(.023,.031,.087):vec3(.143,.32,.554);
	vec3 col=mix(horizon,top,pow(y,.52));
	vec2 p=d.xz/(.11+y);
	float coverage=smoothstep(.43,.63,clouds(p))*smoothstep(.015,.17,y);
	float edge=clouds(p+.075*sun_vector.xz);
	vec3 overcast=mix(vec3(.97,.946,.88),vec3(.584,.667,.73),smoothstep(.44,.76,edge));
	col=mix(col,overcast*(night?.19:1.),coverage*.82);
	if(night){
		col*=vec3(.62,.62,.82);
		col+=vec3(.27,.32,.47)*pow(disk,72.);
	}else{
		col+=vec3(.93,.75,.47)*(.31*pow(disk,8.)+.7*pow(disk,132.));
	}
	COLOR=col+vec3(1.,.985,.92)*smoothstep(.9994,.9997,disk);
}
"""
const CHAIN="""
shader_type spatial;
render_mode unshaded,cull_disabled;
uniform vec2 span;
void fragment(){
	vec2 p=UV*span*6.5;
	vec2 a=vec2(p.x+p.y,p.x-p.y);
	float aa=min(.7,max(fwidth(a.x),fwidth(a.y)));
	vec2 q=abs(fract(a)-.5);
	ALBEDO=vec3(.157,.164,.144);
	ALPHA=(1.-smoothstep(.01,.021+aa,min(q.x,q.y)))*min(1.,.072/max(.08,aa));
}
"""
const FIELD="""
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D grain:repeat_enable,filter_linear_mipmap;
uniform sampler2D quarry:repeat_enable,filter_linear_mipmap;
uniform sampler2D occlusion:repeat_disable,filter_linear;
uniform int kind;
uniform int sector;
uniform vec3 foot;
uniform float height_scale=1.0;
uniform bool depot;
uniform bool divider;
uniform bool cover;
uniform bool polish;
uniform vec3 tint;
uniform vec3 ink;
uniform vec3 bot_cloth=vec3(1.0);
varying vec3 world;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	if(kind==2){
		float sway=sin(TIME*1.7+world.x*.66+world.z*.25);
		VERTEX.x+=sway*.024*clamp(VERTEX.y,0.,2.);
	}
}
float noise_at(vec2 u){return texture(quarry,u).r;}
float seam(vec2 t,float w){
	vec2 uv=abs(fract(t)-.5);
	vec2 a=fwidth(t);
	vec2 borders=1.-smoothstep(vec2(w),vec2(w+.001)+a,uv);
	return max(borders.x,borders.y);
}
void fragment(){
	vec3 n=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	n*=dot(n,VIEW)<0.?-1.:1.;
	vec3 normal=mat3(INV_VIEW_MATRIX)*n;
	if(kind==5){
		normal=normalize((COLOR.rgb*2.-1.)/vec3(1.,height_scale,1.));
		n=mat3(VIEW_MATRIX)*normal;
	}
	vec3 ax=abs(normal);
	vec2 uv=ax.y>max(ax.x,ax.z)?world.xz:(ax.x>ax.z?world.zy:world.xy);
	vec2 p=world.xz;
	float grit=noise_at(uv*1.15);
	float grains=noise_at(uv*.254);
	float alt=texture(grain,uv*.056).r;
	float macro=texture(grain,uv*.022).r;
	float rough=.84;
	float wet=0.;
	float spec=.3;
	float metal=0.;
	vec3 c=COLOR.rgb;
	if(kind==1){
		float sand=texture(grain,p*.162).r;
		float spots=noise_at(p*.11);
		float pebbles=smoothstep(.62,.815,grains*.58+grit*.42);
		float tire=1.-smoothstep(.12,.34,abs(abs(mod(p.x+8.3+.27*sin(p.y*.19),8.3)-4.15)-.87)+grains*.11);
		float tread=.5+.5*sin(p.y*31.+3.*sin(p.x*11.));
		vec3 gravel=sector==1?vec3(.52,.345,.204):(sector==4?vec3(.35,.287,.192):vec3(.366,.337,.293));
		c=gravel*(.22+grains*.46+alt*.48+grit*.61+spots*.27);
		c+=vec3(.115,.078,.035)*(sand-.43)*1.8;
		c*=1.-.24*tire*(.63+tread*.44);
		c*=.70+.55*smoothstep(.31,.67,macro);
		c+=pebbles*.21;
		c*=.78+.39*smoothstep(.24,.72,grains*.47+spots*.53);
		c-=.08*(1.-smoothstep(.18,.41,grit));
		if(sector==0){
			float frost=smoothstep(.395,.64,macro*.39+alt*.42+grains*.19-.095*tire);
			c=mix(c,vec3(.67,.703,.715)*(.75+.42*grit),frost);
		}
		if(sector==4){
			c=mix(c,vec3(.234,.256,.107)*(.47+.92*grit+.32*spots),smoothstep(.47,.628,sand*.36+alt*.44+grains*.2));
		}
		if(sector==2 || sector==3){
			float cut=seam(p/4.2,.0015);
			c=vec3(.295,.295,.28)*(.4+.35*grains+.43*grit+.49*alt)*(1.-.4*cut);
			float paint=(1.-smoothstep(.045,.063+fwidth(p.x),abs(abs(p.x)-15.))) * smoothstep(.28,.62,grains);
			c=mix(c,vec3(.714,.542,.236),paint);
			wet=smoothstep(.505,.606,macro*.45+alt*.4+grains*.15);
			c*=1.-.34*wet;
			spec=.52;
		}
		rough=mix(.88,.185,wet);
		if(depot){
			float ao=texture(occlusion,(p+vec2(24.,46.))/vec2(48.,60.)).r;
			c*=1.-ao*.5;
		}
		c*=1.-.6*(1.-smoothstep(.03,.74,length(p-foot.xz)))*foot.y;
		if(divider)c*=.66+.34*smoothstep(0.,.56,abs(p.y+.34));
	}else if(kind==2){
		if(sector==0)c=mix(c,vec3(.72,.76,.79),smoothstep(.44,.72,alt*.46+grains*.24+ax.y*.3));
		if(sector==1)c*=vec3(1.47,1.17,1.);
		c*=.68+.55*grains;
		c*=.48+.52*smoothstep(.0,.47,world.y);
		spec=.12;
		EMISSION=c*mix(.045,.285,smoothstep(.02,.56,world.y))*(sector==3?.17:1.);
	}else if(kind==5){
		float slope=clamp(normal.y,0.,1.);
		float moss=smoothstep(.53,.85,slope-.28*alt);
		float frost=smoothstep(.23,.79,slope*.93+alt*.3+world.y*.021-.323);
		vec3 cliff=mix(vec3(.285,.273,.269),vec3(.486,.487,.459),macro);
		vec3 dirt=sector==1?vec3(.56,.32,.163):vec3(.222,.278,.119);
		c=mix(cliff,dirt,moss)*(.79+grains*.31+alt*.21);
		if(sector==0)c=mix(c,vec3(.78,.848,.921)*(.995+.13*alt),frost);
		rough=.96;
		spec=.14;
	}else if(kind==3){
		bool lens=c.b>c.r*1.28 && c.r<.26 && c.b<.42 && c.g>c.r*1.14;
		bool steel=abs(c.b-c.r)<.043 && c.b<.51;
		if(c.b>c.r*1.09 && !lens || (c.b>.5 && c.r>.58))c=vec3(.28,.284,.206)*(.72+grains*.46);
		if(c.r>.76 && c.g<.43)c=vec3(.58,.25,.08);
		float textile=.91+.06*sin(uv.x*1300.)*cos(uv.y*1380.);
		c*=lens?1.:((.81+grit*.29)*(steel?1.:textile));
		if(!lens && COLOR.r<=COLOR.g*1.9)c*=bot_cloth;
		rough=lens?.14:(steel?.39+grit*.18:.78+grains*.18);
		metal=lens?.32:(steel?.56:.025);
		spec=lens?.86:(steel?.45:.22);
		AO=clamp(.73+.33*grit,.66,1.);
	}else{
		float runoff=texture(grain,uv*vec2(2.45,.13)).r;
		float age=(grains-.5)*.38+(grit-.5)*.34+(runoff-.5)*.33+(alt-.5)*.45;
		float stain=1.-smoothstep(.03,.42+alt*.79,world.y);
		vec3 original=c;
		c*=.96+age;
		c*=1.-.39*stain;
		float rust=smoothstep(.55,.79,.39*grains+.2*grit+.41*runoff);
		c=mix(c,vec3(.34,.176,.092),rust*.42);
		if(sector==1)c*=vec3(1.16,.96,.78);
		if(sector==0)c=mix(c,vec3(.81,.843,.87),smoothstep(.83,.98,normal.y)*smoothstep(.23,.71,grains+alt*.31));
		if(sector==4)c*=vec3(.94,1.01,.87);
		rough=.48+grains*.32;
		if(kind==4){rough=.4;metal=.44;}
		if(original.r>.9 && original.g>.66 && original.b<.78)EMISSION=original*(sector==3?2.:.38);
	}
	if(kind!=2){
		vec2 eps=vec2(1./1024.,0.);
		vec2 slope=vec2(noise_at(uv*1.15+eps.xy)-grit,noise_at(uv*1.15+eps.yx)-grit);
		vec3 detail=ax.y>max(ax.x,ax.z)?vec3(slope.x,0.,slope.y):(ax.x>ax.z?vec3(0.,slope.y,slope.x):vec3(slope,0.));
		n=normalize(n-mat3(VIEW_MATRIX)*detail*(kind==1?2.8:1.25)*(1.-wet*.9));
	}
	NORMAL=n;
	ALBEDO=max(c,vec3(.018));
	ROUGHNESS=rough;
	METALLIC=metal;
	SPECULAR=spec;
}
"""
func gun_material():
	var s=g.material_for(program("gun",COATING))
	s.set_shader_parameter("source_dir",sun.global_basis.z)
	s.set_shader_parameter("night",area==3)
	s.set_shader_parameter("knurl",cached)
	return s
func glass(id):
	if id==0:return
	var node=MeshInstance3D.new()
	var panel=QuadMesh.new()
	var r=[0.,.047,.052,.059,.062,.068][id]
	panel.size=Vector2(2*r,2*r if id not in [1,4] else .082)
	node.position=Vector3(0,g.AIM_HEIGHT[id], [0.,-.074,.02,.05,-.074,.07][id])
	node.mesh=panel
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.weapon.add_child(node)
	node.material_override=g.material_for(program("lens",GLASS))
	node.material_override.set_shader_parameter("rect",id in [1,4])
const GLASS="""
shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform bool rect;
void fragment(){
	vec2 p=UV*2.-1.;
	float rad=rect?max(abs(p.x),abs(p.y)):length(p);
	if(rad>1.)discard;
	float tilt=1.-abs(dot(normalize(VIEW),NORMAL));
	float flare=smoothstep(.3,1.,p.x*.34-p.y-.1+tilt);
	ALBEDO=mix(vec3(.054,.145,.181),vec3(.53,.69,.78),flare);
	ALPHA=clamp(.048+.21*pow(rad,4.)+tilt*.75+flare*.22,.03,.51);
}
"""
const COATING="""
shader_type spatial;
render_mode unshaded,cull_disabled,shadows_disabled;
uniform sampler2D texture_field:repeat_enable,filter_linear_mipmap;
uniform sampler2D knurl:repeat_enable,filter_linear_mipmap;
uniform float flash_strength;
uniform vec2 ads_stock_offset=vec2(0.0);
uniform vec3 source_dir;
uniform vec3 bounce;
uniform bool night;
uniform bool fabric;
varying vec3 coord;
void vertex(){
	coord=VERTEX;
	float stock=smoothstep(-.045,.245,VERTEX.z);
	VERTEX.yz-=ads_stock_offset*stock;
}
void fragment(){
	vec3 n=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	vec3 v=normalize(-VERTEX);
	n*=sign(dot(v,n));
	vec2 uv=vec2(coord.z+coord.x*.76,coord.y+coord.x*.27);
	float scuff=texture(texture_field,uv*14.).r;
	float micro=texture(knurl,uv*7.).r;
	float brushed=texture(texture_field,uv*vec2(5.,60.)).r;
	float marks=smoothstep(.68,.91,brushed)*smoothstep(.35,.62,scuff);
	vec3 light=mat3(VIEW_MATRIX)*source_dir;
	float rim=pow(1.-max(0.,dot(n,v)),3.4);
	float d=max(dot(n,light),0.);
	float top=n.y*.5+.5;
	vec3 c=COLOR.rgb;
	float weave=.5+.5*sin(uv.x*1960.)*cos(uv.y*1430.);
	float rough=clamp(.19+micro*.24+scuff*.19,.23,.65);
	vec3 spec=reflect(-v,n);
	float shine=pow(max(0.,dot(spec,light)),mix(65.,12.,rough));
	float soft=pow(max(0.,dot(spec,normalize(vec3(-.7,.52,.27)))),7.);
	float edge=smoothstep(.3,.92,length(fwidth(n)));
	vec3 lum=mix(vec3(.36,.38,.42),vec3(.91,.936,.97),top);
	lum+=vec3(1.,.9,.76)*d*.74;
	c*=lum*(.73+.32*micro+.19*scuff);
	if(fabric){
		c*=.85+.24*weave+.083*brushed;
		c+=vec3(.09,.076,.052)*(rim+.25*soft);
	}else{
		c+=vec3(.64,.66,.67)*(rim*.115+soft*.135+marks*.07+edge*.098);
		c+=vec3(.98,.885,.76)*shine*(.11+.31*micro);
		c+=mix(vec3(.06,.048,.035),vec3(.144,.167,.18),spec.y*.5+.5)*(.26+.18*scuff);
	}
	c*=night?vec3(.61,.72,.91):vec3(.94,.94,.93);
	c+=vec3(1.,.41,.08)*flash_strength*.53*smoothstep(.09,.62,-coord.z);
	ALBEDO=c;
}
"""
