extends RefCounted
# Width, height, depth, contact surface. Authored Y is always the top.
const TYPES={
	"carport":[7,3.5,5,"metal"],"watchtower":[4,7,4,"metal"],
	"container20":[6.06,2.59,2.44,"metal"],"container40":[12.19,2.59,2.44,"metal"],
	"container_open":[6.06,2.59,2.44,"metal"],"catwalk":[2,3.2,6,"metal"],
	"bunker":[5,2.6,4,"concrete"],"loading_dock":[5,1.1,3,"concrete"],
	"curb_step":[3,.09,.42,"concrete"],"wall_broken":[4,2.25,.33,"concrete"],
	"fence_b40":[5,2.1,.09,"metal"],"wire":[5,2.1,.09,"metal"],
	"rolling_gate":[4,3,.25,"metal"],"boom_barrier":[4,1,.2,"metal"],
	"sandbag_line":[3.2,.96,.56,"dirt"],"sandbag_L":[3.2,.96,2.5,"dirt"],
	"jersey":[3,.94,.64,"concrete"],"lowwall":[4,.8,.4,"concrete"],
	"barrel_cluster":[1.9,1.12,1.3,"metal"],"crate_stack":[2.4,2.05,1.3,"wood"],
	"pickup":[2.2,1.9,5,"metal"],"truck":[2.9,3,6.8,"metal"],
	"generator":[2,1.45,1.2,"metal"],"tank":[2.6,3,2.6,"metal"],
	"pipe_culvert":[3,3,4,"concrete"],"rock":[2.4,1.6,1.9,"stone"],
	"lamp_post":[1.8,6,1.2,"metal"],"wall_pipe":[.16,3,.16,"metal"],
	"duct":[.6,3,.5,"metal"],"sign_zone":[1.5,.75,.08,"metal"],
	"paint_line":[.12,.012,4,"asphalt"],"speaker_pole":[.7,4.8,.52,"metal"],
	"oak":[5,7,5,"grass"],"spruce":[3.5,8,3.5,"grass"],
	"grass":[1,.45,1,"grass"],"weeds":[1,.5,1,"grass"],"scrap_pile":[2,.24,1.6,"stone"]
}
const ART={"lamp_post":"pole","oak":"oak","spruce":"spruce1","grass":"grass","weeds":"weeds","scrap_pile":"chips"}
const DECOR=["lamp_post","wall_pipe","duct","sign_zone","paint_line","speaker_pole","oak","spruce","grass","weeds","scrap_pile"]
const STEEL=Color("435564")
const YELLOW=Color("edaf41")
const PALE=Color("e2dcc9")
const DARK=Color("293541")
var geo
var frame
var w
var h
var d
var tag
var flags
var tint

func add(x,y,z,sx,sy,sz,ink,mode=-1):
	geo.box(frame,Vector3(x*w,y*h,z*d),Vector3(sx*w,sy*h,sz*d),ink,tag,flags if mode<0 else mode)

func add_forest_camp_prop(kind):
	var asset="forest_sandbag" if kind=="sandbag_line" else "forest_watchtower"
	geo.assets.append([asset,frame,Vector3(w,h,d)])
	var solid=geo.WALK|geo.SHOT
	if kind=="sandbag_line":
		add(0,.5,0,1,1,1,tint,solid)
		return
	const DECK := 4.69
	for x in [-1.78,1.78]:
		for z in [-1.78,1.78]:
			geo.box(frame,Vector3(x,DECK*.5,z),Vector3(.24,DECK,.24),tint,tag,solid)
			geo.box(frame,Vector3(x,5.78,z),Vector3(.18,2.18,.18),tint,tag,solid)
	geo.box(frame,Vector3(0,DECK-.12,0),Vector3(3.94,.24,3.94),tint,tag,solid)
	geo.box(frame,Vector3(0,6.88,0),Vector3(4.,.24,4.),tint,tag,solid)
	for side in [-1.,1.]:
		geo.box(frame,Vector3(0,DECK+.48,side*1.83),Vector3(3.76,.96,.17),tint,tag,solid)
		geo.box(frame,Vector3(side*1.83,DECK+.48,0),Vector3(.17,.96,3.49),tint,tag,solid)
		var cross=frame*Transform3D(Basis(Vector3.BACK,-side*.62),Vector3(0,2.22,-side*1.78))
		geo.box(cross,Vector3.ZERO,Vector3(4.30,.13,.13),tint,tag,solid,false)
		var brace=frame*Transform3D(Basis(Vector3.RIGHT,-side*.62),Vector3(side*1.78,2.22,0))
		geo.box(brace,Vector3.ZERO,Vector3(.13,.13,4.30),tint,tag,solid,false)

func put(row,terrain,map):
	var kind=row.kind
	if not TYPES.has(kind):return "Loại props chưa hỗ trợ."
	for key in row:
		if key not in ["kind","x","z","y","yaw","w","h","d","surface","color","railing"]:return "Trường props chưa hỗ trợ."
	var defaults=TYPES[kind]
	w=row.get("w",defaults[0])
	h=row.get("h",defaults[1])
	d=row.get("d",defaults[2])
	tag=row.get("surface",defaults[3])
	if not map.MATERIALS.has(tag):return "surface không hợp lệ."
	if not map.vector([w,h,d],3) or minf(w,minf(h,d))<.01 or maxf(w,maxf(h,d))>80.:return "Kích thước props không hợp lệ."
	if row.has("color") and not map.color(row.color):return "Màu props cần #RRGGBB."
	if row.has("railing") and kind not in ["catwalk","watchtower","loading_dock"]:return "Vật thể này không có lan can."
	var center=Vector3(row.x,0,row.z)
	var floor_y=terrain.ground_y(Vector3(row.x,terrain.soil(center)+.095,row.z))
	if row.has("y"):
		if not terrain.number(row.y) or absf(row.y)>120.:return "Cao độ props không hợp lệ."
		floor_y=row.y-h
	center.y=floor_y
	frame=Transform3D(Basis(Vector3.UP,deg_to_rad(row.get("yaw",0.))),center)
	if not terrain.fits(map.bounds,frame,w,d):return "Vật thể vượt biên."
	geo=terrain.geo
	flags=geo.DRAW if kind in DECOR else geo.SOLID
	tint=Color(row.get("color",{"metal":"#466475","wood":"#98683e","dirt":"#9a895f","stone":"#65685e"}.get(tag,"#889096")))
	if map.get_meta("west_container",false) and kind in ["sandbag_line","watchtower"]:
		add_forest_camp_prop(kind)
		return ""
	if ART.has(kind):
		geo.assets.append([ART[kind],frame,Vector3(w,h,d)])
		return ""
	match kind:
		"carport","watchtower","catwalk":
			var level=.67 if kind=="watchtower" else 1.
			var thick=minf(.15,.2/h)
			for side in [-1,1]:
				for end in [-1,1]:
					add(side*.45,level*.5,end*.45,.06,level,.06,STEEL)
			add(0,level-thick*.5,0,1,thick,1,tint)
			if kind=="watchtower":add(0,.978,0,1,.044,1,STEEL)
			if kind!="carport":side_rails(level,row.get("railing","bars"))
		"container20","container40","container_open":
			if kind=="container20" and map.get_meta("west_container",false):
				geo.assets.append(["forest_container20",frame,Vector3(w,h,d)])
				add(0,.5,0,1,1,1,tint,geo.WALK|geo.SHOT)
				return ""
			var ink=Color(row.get("color","#a64f37"))
			if kind=="container_open":
				for side in [-1,1]:
					add(0,.5,side*.48,1,1,.04,ink)
					add(0,.5+side*.485,0,1,.03,1,ink)
				add(-.49,.5,0,.02,1,1,ink)
			else:add(0,.5,0,1,1,1,ink)
			var ribs=clampi(roundi(w/.42),4,40)
			for side in [-1,1]:
				for i in ribs:
					add((i+.5)/ribs-.5,.5,side*.5,.08/ribs,.91,.023,ink.lightened(.15),geo.DRAW)
				add(0,.5+side*.472,0,1.008,.055,1.02,DARK,geo.DRAW)
		"bunker":
			add(0,.95,0,1,.1,1,tint)
			for side in [-1,1]:add(.46*side,.45,0,.08,.9,1,tint)
			add(0,.19,-.45,.85,.38,.1,tint)
			add(0,.805,-.45,.85,.21,.1,tint)
		"loading_dock","curb_step":
			add(0,.5,0,1,1,1,tint)
			add(0,.96,.501,1,.08,.012,YELLOW,geo.DRAW)
			if kind=="loading_dock":side_rails(1.,row.get("railing","none"))
		"wall_broken":
			for i in 5:
				var k=[1.,.75,.31,.49,.83][i]
				add((i-2)*.2,k*.5,0,.2,k,1,tint)
		"fence_b40","wire":geo.rail(frame,w,h,"bars",true)
		"rolling_gate","lowwall":
			geo.assets.append(["shutter" if kind=="rolling_gate" else "lowwall",frame,Vector3(w,h,d)])
			add(0,.5,0,1,1,1,tint,geo.WALK|geo.SHOT)
		"boom_barrier":
			add(-.46,.5,0,.08,1,1,STEEL)
			add(0,.84,0,1,.14,.54,PALE)
			for i in 6:add(i*.15-.37,.84,0,.07,.141,.55,Color("cb4538"),geo.DRAW)
		"sandbag_line","sandbag_L":
			for i in 4:
				var y=(i+.5)*.25
				var depth=.2 if kind=="sandbag_L" else 1.
				for j in 5:add((j-2)*.198,y,(depth-1.)*.5,.196,.249,depth,tint.lightened(.06*((j+i)%2)))
				if kind=="sandbag_L":add(-.42,y,.1,.16,.249,.8,tint)
		"jersey":
			# A single footprint for feet. Keep the stepped profile for bullets.
			add(0,.5,0,1,1,1,tint,geo.WALK)
			add(0,.14,0,1,.28,1,tint,geo.DRAW|geo.SHOT)
			add(0,.41,0,1,.26,.66,tint,geo.DRAW|geo.SHOT)
			add(0,.77,0,1,.46,.39,tint,geo.DRAW|geo.SHOT)
			for side in [-1,1]:add(.38*side,.84,0,.09,.16,.41,YELLOW,geo.DRAW)
		"barrel_cluster":
			for i in 3:
				var x=(i-1)*.33
				var z=-.22 if i==1 else .22
				for angle in [0.,PI/4.]:
					var basis=frame.basis*Basis(Vector3.UP,angle)
					geo.box(Transform3D(basis,frame*Vector3(x*w,0,z*d)),Vector3(0,h*.5,0),Vector3(w*.29,h,d*.32),tint,tag)
				for y in [.2,.8]:add(x,y,z,.3,.048,.33,DARK,geo.DRAW)
		"crate_stack":
			# One continuous base and a separate upper load. Keep the right ledge.
			geo.cargo(frame,Vector3(0,h*.25,0),Vector3(w,h*.5,d),tint,tag,true)
			geo.cargo(frame,Vector3(-w*.19,h*.75,0),Vector3(w*.49,h*.5,d),tint,tag,true)
		"truck","pickup":
			geo.assets.append(["vehicle",frame,Vector3(w,h,d)])
			add(0,.28,0,.96,.56,1,tint,geo.WALK|geo.SHOT)
			add(0,.78,-.09,.89,.44,.49,tint,geo.WALK|geo.SHOT)
		"generator","tank":
			add(0,.5,0,.91,1,.92,tint)
			for y in [.1,.9]:add(0,y,0,1,.08,1,DARK)
			for i in 6:add(0,.31+i*.065,.47,.52,.031,.02,STEEL,geo.DRAW)
		"pipe_culvert":
			for side in [-1,1]:
				add(side*.46,.5,0,.08,.86,1,tint)
				add(0,.5+.46*side,0,1,.08,1,tint)
		"rock":
			if map.get_meta("forest_rocks",false):flags=geo.WALK|geo.SHOT
			add(0,.27,0,.98,.54,.98,tint)
			add(-.04,.67,0,.76,.26,.75,tint.lightened(.06))
			add(-.1,.9,.03,.51,.2,.53,tint.lightened(.12))
		"speaker_pole":
			add(0,.43,0,.1,.86,.14,STEEL)
			add(0,.875,0,1,.25,1,DARK)
		"paint_line":add(0,.5,0,1,1,1,PALE)
		"sign_zone":
			add(0,.5,0,1,1,1,YELLOW)
			for i in 3:add((i-1)*.25,.5,0,.14,.63,1.1,DARK)
		"wall_pipe","duct":add(0,.5,0,1,1,1,tint)
	return geo.error

func side_rails(level,style):
	for side in [-1,1]:
		var t=Transform3D(frame.basis*Basis(Vector3.UP,PI*.5),frame*Vector3(w*.48*side,h*level,0))
		geo.rail(t,d,1.05,style)
