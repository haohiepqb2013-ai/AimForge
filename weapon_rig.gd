extends Node3D
const Assets=preload("res://visual_assets.gd")
var bolt
var mag_node
var port
var muzzle
var trigger_node
var rest={}
var eject
var gun
# Model-space rear/front centers measured from the replacement game meshes.
const REAR=[Vector3(0,.039,-.006),Vector3(0,.065,-.025),Vector3(0,.073,-.034)]
const FRONT=[Vector3(0,.039,-.248),Vector3(0,.074,-.478),Vector3(0,.079,-.527)]
func iron_pose():
	var aim=(FRONT[gun]-REAR[gun]).normalized()
	var pitch=atan2(-aim.y,-aim.z)
	var rear=Basis(Vector3.RIGHT,pitch)*REAR[gun]
	# Keep rear sight a short distance ahead of the view camera.
	return {"rotation":Vector3(pitch,0,0),"origin":Vector3(-rear.x,-rear.y,-.39-rear.z)}


static func mount(parent,id):
	var model=Assets.instance("weapons/"+str(id))
	if not model:return null
	var rig=new()
	rig.gun=id
	rig.add_child(model)
	rig.muzzle=model.find_child("Muzzle",true,false)
	rig.port=model.find_child("EjectPort",true,false)
	rig.mag_node=model.find_child("Magazine",true,false)
	rig.trigger_node=model.find_child("Trigger",true,false)
	rig.bolt=model.find_child("Bolt",true,false)
	if not rig.bolt:rig.bolt=model.find_child("Slide",true,false)
	if not (rig.muzzle and rig.port and rig.mag_node and rig.bolt):
		rig.free()
		return null
	for n in [rig.bolt,rig.mag_node,rig.trigger_node]:
		if n:rig.rest[n]=n.position
	parent.add_child(rig)
	rig.prepare_eject()
	return rig

func socket():
	return to_local(muzzle.global_position)

func pose(age,remaining,flash):
	bolt.position=rest[bolt]+Vector3.BACK*.048*sin(PI*clampf(age/.087,0.,1.))
	if trigger_node:trigger_node.position=rest[trigger_node]+Vector3.BACK*.008*float(age<.052)
	var progress=clampf(1.-remaining/[1.14,1.42,1.56,1.75,2.08,2.35][gun],0.,1.)
	var pull=smoothstep(.17,.39,progress)*(1.-smoothstep(.45,.74,progress))
	mag_node.position=rest[mag_node]+Vector3(.04,-.28,.06)*pull
	if not flash or age>.12:
		if eject:eject.visible=false
		return
	if not eject:prepare_eject()
	eject.visible=true
	eject.position=to_local(port.global_position)+Vector3(age*2.,age-7.*age*age,age*.72)
	eject.rotation=Vector3(age*17.,age*35.,0.)

func prepare_eject():
	if not eject:
		eject=MeshInstance3D.new()
		var shell=BoxMesh.new()
		shell.size=Vector3(.012,.012,.034)
		var mat=StandardMaterial3D.new()
		mat.albedo_color=Color("d6a752")
		shell.material=mat
		eject.mesh=shell
		add_child(eject)
		eject.visible=false
