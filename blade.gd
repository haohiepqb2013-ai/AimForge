extends RefCounted
const REACH=1.85
const SWING=.44
var drawn=false
var time=0.
var model

func active():
	return drawn or time>0.

func step(dt):
	time=maxf(0.,time-dt)

func attack():
	time=SWING

func arc():
	return sin(PI*pow(1.-time/SWING,.68))

static func power(zone,distance,back):
	if zone==0 or (zone==1 and (back or distance<=1.25)):return 100
	return 55 if zone==1 else 36

func piece(pos,size,color):
	var part=MeshInstance3D.new()
	part.mesh=BoxMesh.new()
	part.mesh.size=size
	var mat=StandardMaterial3D.new()
	mat.albedo_color=Color(color)
	mat.metallic=.7
	mat.roughness=.28
	part.material_override=mat
	model.add_child(part)
	part.position=pos
	return part

func show_on(parent,first_person):
	if not is_instance_valid(model) or model.get_parent()!=parent:
		if is_instance_valid(model):model.queue_free()
		model=Node3D.new()
		parent.add_child(model)
		piece(Vector3.ZERO,Vector3(.04,.046,.17),"252b34")
		for i in 6:piece(Vector3(0,0,i*.022-.06),Vector3(.044,.05,.006),"48515b")
		piece(Vector3(0,0,.084),Vector3(.06,.115,.014),"a58a52")
		piece(Vector3(0,0,.199),Vector3(.012,.052,.216),"98acbf")
		piece(Vector3(0,-.026,.2),Vector3(.006,.006,.216),"effaff")
		for i in 12:
			piece(Vector3(0,i*.002,.31+i*.006),Vector3(.01,.05-i*.004,.0065),"bccfde")
		if first_person:
			piece(Vector3(0,-.025,-.01),Vector3(.084,.093,.108),"303c46")
			piece(Vector3(.036,-.09,-.124),Vector3(.09,.107,.23),"263341").rotation.x=-.46
	model.visible=active()
	if first_person:
		var a=arc()
		model.position=Vector3(.24-.45*a,-.19+.065*a,-.37-.15*a)
		model.rotation=Vector3(-.48+.46*a,PI+.32-.94*a,-.46+.93*a)
