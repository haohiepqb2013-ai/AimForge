extends RefCounted

const Vault=preload("res://vault.gd")
const OUT=.69
const ON_DECK=.92
const MAX_REACH=1.35

var frame: Transform3D
var height: float

class Climb extends Vault.Arc:
	var low: Vector3
	var high: Vector3
	var ascending: bool

	func point(time):
		var t=time if ascending else 1.-time
		var bottom=start if ascending else finish
		var top=finish if ascending else start
		if t<.13:return bottom.lerp(low,smoothstep(0.,.13,t))
		if t<.82:return low.lerp(high,smoothstep(.13,.82,t))
		return high.lerp(top,smoothstep(.82,1.,t))

	func weight():
		var t=progress()
		var settle=smoothstep(0.,.12,t)*(1.-smoothstep(.84,1.,t))
		return settle*(.82+.12*sin(t*TAU*4.))

static func add_to(world,map,at,row) -> String:
	for key in row:
		if key not in ["kind","x","z","w","h","y","yaw","color"]:return "Trường thang đứng chưa hỗ trợ."
	var w=row.get("w",.84)
	var h=row.get("h")
	var y=row.get("y",h)
	if not map.vector([w,h,y],3) or w<.65 or w>1.2 or h<1.3 or h>7. or y<h or y>40.:
		return "Thang đứng cần bề rộng .65–1,2 m và cao 1,3–7 m."
	if not map.color(row.get("color","#dda646")):return "Sai màu thang đứng."
	var ladder=new()
	at.origin.y=y-h
	ladder.frame=at
	ladder.height=h
	for z in [-ON_DECK,OUT]:
		var p=at*Vector3(0.,0.,z)
		if not map.bounds.grow(-.5).has_point(Vector2(p.x,p.z)):return "Thang đứng thiếu chỗ tiếp cận."
	var geo=world.geo
	var ink=Color(row.get("color","#dda646"))
	for x in [-w*.5,w*.5]:
		geo.box(at,Vector3(x,h*.5+.16,0.),Vector3(.073,h+.32,.095),ink,"metal",geo.DRAW|geo.SHOT,false)
	var count=ceili(h/.27)
	for i in count:
		var step=(i+.72)*h/count
		geo.box(at,Vector3(0.,step,0.),Vector3(w,.043,.073),ink.darkened(.24),"metal",geo.DRAW|geo.SHOT,false)
	world.ladders.append(ladder)
	return ""

func approach(feet: Vector3,look: Vector3) -> int:
	var p=frame.affine_inverse()*feet
	var direction=Vector3(look.x,0.,look.z).normalized().dot(frame.basis.z)
	if absf(p.x)>.57:return 0
	if absf(p.y)<.07 and p.z>=OUT-.18 and p.z<=MAX_REACH and direction<-.48:return 1
	if absf(p.y-height)<.07 and p.z<=-.34 and p.z>=-MAX_REACH and direction>.48:return -1
	return 0

func start(world,bounds: Rect2,feet: Vector3,side: int):
	var arc=Climb.new()
	var lower=frame*Vector3(0.,0.,OUT)
	var upper=frame*Vector3(0.,height,-ON_DECK)
	if absf(world.ground_y(lower,.02)-lower.y)>.03 or absf(world.ground_y(upper,.02)-upper.y)>.03:return null
	arc.ascending=side>0
	arc.start=feet
	arc.finish=upper if arc.ascending else lower
	arc.low=lower
	arc.high=frame*Vector3(0.,height+.045,OUT)
	arc.grip=frame*Vector3(0.,height,0.)
	arc.mantle=true
	arc.duration=.67+height/1.36
	if not Vault.clear_arc(world,bounds.grow(-.47),arc):return null
	return arc
