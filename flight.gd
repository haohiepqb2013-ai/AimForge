extends RefCounted
# Game calibration in metres, seconds. Index 6 is the R6 variant.
const SPEED=[350.,385.,810.,785.,875.,380.,410.]
const ZERO=[15.,25.,50.,75.,100.,20.,20.]
const DRAG=[.0014,.0013,.00078,.00062,.00048,.0035,.0011]
const G=9.80665
const STEP=8.

static func seconds(id:int,d:float)->float:
	var k=DRAG[id]
	return (exp(k*d)-1.)/(k*SPEED[id])

static func drop(id:int,d:float)->float:
	var t=seconds(id,d)
	return .5*G*t*t

static func distance_at(id:int,t:float)->float:
	return log(1.+DRAG[id]*SPEED[id]*t)/DRAG[id]

static func point(o:Vector3,axis:Vector3,id:int,d:float,air=Vector3.ZERO)->Vector3:
	if id<0:return o+axis*d
	var z=ZERO[id]
	var up=Vector3.UP-axis*axis.y
	var crosswind=air-axis*air.dot(axis)
	return o+axis*d+up*(drop(id,z)*d/z-drop(id,d))+crosswind*(seconds(id,d)-d/SPEED[id])

static func hit(o,axis,id,d):
	var p=point(o,axis,id,d)
	return [p,(p-point(o,axis,id,d-.01)).normalized()]

static func clear(c,o,axis,id,d):
	var a=o
	var along=0.
	while along<d:
		along=minf(d,along+STEP)
		var b=point(o,axis,id,along)
		if c.blocked(a,b):return false
		a=b
	return true
