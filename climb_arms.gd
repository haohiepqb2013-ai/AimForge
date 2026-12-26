extends Node3D

const Traversal=preload("res://vault.gd")
var game
var chains=[]

func setup(owner):
	game=owner
	name="ClimbArms"
	game.cam.add_child(self)
	for i in 2:
		var upper=game.art(self,"upper",game.gear.arm_material)
		var lower=game.art(self,"lower",game.gear.arm_material)
		for node in [upper,lower]:node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		chains.append([upper,lower])
	hide()

func segment(mesh: MeshInstance3D,a: Vector3,b: Vector3):
	var span=b-a
	if span.length_squared()<.00001:return
	mesh.position=a
	mesh.basis=Basis(Quaternion(Vector3.DOWN,span.normalized())).scaled_local(Vector3(.94,span.length()/.295,.94))

func pose(data,feet: Vector3):
	show()
	var t=Traversal.phase(data)
	var envelope=smoothstep(0.,.23,t)*(1.-smoothstep(.82,1.,t))
	for i in 2:
		var side=-1 if i==0 else 1
		var shoulder=Vector3(side*.279,-.355,-.085)
		var wrist=Vector3(side*.34,-.43,-.415)
		var target=to_local(Traversal.hand_target(data,feet,side))
		target.z=minf(-.21,target.z)
		wrist=wrist.lerp(shoulder+(target-shoulder).limit_length(.575),envelope)
		var bone_axis=(wrist-shoulder).normalized()
		var pole=Vector3(side*.46,-.8,.13).slide(bone_axis).normalized()
		var bend=sqrt(maxf(.001,.29*.29-(wrist-shoulder).length_squared()*.25))
		var elbow=shoulder.lerp(wrist,.5)+pole*bend
		chains[i][0].material_override=game.gear.arm_material
		chains[i][1].material_override=game.gear.arm_material
		segment(chains[i][0],shoulder,elbow)
		segment(chains[i][1],elbow,wrist)
