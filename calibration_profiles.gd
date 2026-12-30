extends RefCounted

# Stable IDs in profile.cfg. Legacy 1 was CS2 / Apex, with a shared yaw.
const NAMES=["Valorant","CS2","Overwatch 2","Tùy chỉnh","Minecraft Java","Apex Legends"]
const YAW=[.07,.022,.0066,.01,0.,.022]
const BASIS=["Ngang","4:3","16:9","Ngang","Dọc","4:3"]
const MINIMUM=[103,90,80,60,30,70]
const MAXIMUM=[103,90,103,130,110,110]
const LEVELS=[[103],[90],[80,90,100,103],[90,100,110,120],[60,70,90,100],[70,90,100,110]]

static func fixed(id:int)->bool:
	return MINIMUM[id]==MAXIMUM[id]

static func rate(id:int,v:float,custom:float)->float:
	if id==4:return 1.2*pow(.003*v+.2,3)
	return v*(custom if id==3 else YAW[id])

static func inverse(id:int,q:float,custom:float)->float:
	if id==4:return (pow(q/1.2,1./3.)-.2)/.003
	return q/(custom if id==3 else YAW[id])

static func scale_for(id:int,aspect:float)->float:
	match id:
		1,5:return aspect*3./4.
		2:return minf(1.,aspect*9./16.)
		4:return aspect
	return 1.

static func project(angle:float,scale:float)->float:
	return rad_to_deg(2.*atan(tan(deg_to_rad(angle)*.5)*scale))

static func horizontal(id:int,value:float,aspect:float)->float:
	return project(clampf(value,MINIMUM[id],MAXIMUM[id]),scale_for(id,aspect))

static func native_angle(id:int,h:float,aspect:float)->int:
	return clampi(roundi(project(h,1./scale_for(id,aspect))),MINIMUM[id],MAXIMUM[id])

static func snap_view(id:int,h:float,aspect:float)->float:
	return horizontal(id,native_angle(id,h,aspect),aspect)
