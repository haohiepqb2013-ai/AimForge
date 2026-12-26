extends SceneTree
const F=preload("res://flight.gd")
const Fight=preload("res://combat.gd")
class Target extends Fight:
	var center=Vector3.ZERO
	func volumes(_c,_human):return [[1,center,center,.07]]
class Course:
	enum Phase {OPEN,DOWN,AIM}
	var phase=Phase.AIM
	var wall=false
	func blocked(a,b):return wall and a.z>=-84 and b.z<=-84
var gear={"CAP":[]}
const P=preload("res://projectiles.gd")
func moving(lead:bool,hz:int,reverse=false):
	var t=F.seconds(4,200.)
	var aim=Vector3(4.*t if lead else 0.,0,-200).normalized()
	var air=Vector3(5,0,0)
	var elapsed=0.
	while elapsed<t+.04:
		var next=elapsed+1./hz
		var start=F.point(Vector3.ZERO,aim,4,F.distance_at(4,elapsed),air)
		var end=F.point(Vector3.ZERO,aim,4,F.distance_at(4,next),air)
		var old=Vector3(4.*elapsed,0,-200)
		var now=Vector3(4.*next,0,-200)
		if reverse and next>t*.5:now.x=4.*(t-next)
		if reverse and elapsed>t*.5:old.x=4.*(t-elapsed)
		if P.segment([[1,now,now,.21]],[[1,old,old,.21]],start,end,0.,1.)[0]==1:return next
		elapsed=next
	return INF

func _initialize():
	for hz in [30,60,144]:
		assert(moving(false,hz)==INF)
		assert(moving(true,hz,true)==INF)
		assert(absf(moving(true,hz)-F.seconds(4,200.))<1./hz+.001)
	var right=F.point(Vector3.ZERO,Vector3.FORWARD,4,200.,Vector3.RIGHT*5.)
	var left=F.point(Vector3.ZERO,Vector3.FORWARD,4,200.,Vector3.LEFT*5.)
	assert(right.x>0. and is_equal_approx(left.x,-right.x))
	print("LEAD_WIND_OK ",F.seconds(4,200.)," s drift ",right.x)

	var c=Course.new()
	var f=Target.new(self)
	f.g=self
	for gun in 7:
		var d=F.ZERO[gun]
		assert(absf(F.point(Vector3.ZERO,Vector3.FORWARD,gun,d).y)<.0001)
		assert(F.point(Vector3.ZERO,Vector3.FORWARD,gun,d*2.).y<0)
		assert(F.seconds(gun,100.)>100./F.SPEED[gun])
	f.center=Vector3(0,0,-200)
	assert(f.bullet(c,false,Vector3.ZERO,Vector3.FORWARD,4)[0]==-1)
	f.center=F.point(Vector3.ZERO,Vector3.FORWARD,4,200)
	assert(f.bullet(c,false,Vector3.ZERO,Vector3.FORWARD,4)[0]==1)
	c.wall=true
	assert(f.bullet(c,false,Vector3.ZERO,Vector3.FORWARD,4)[0]==-1)
	print("FLIGHT_OK S7 200m ",f.center.y)
	quit()
const Flight=F
