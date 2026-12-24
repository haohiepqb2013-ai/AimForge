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
var receiver: MeshInstance3D
var hip_mesh: Mesh
var ads_mesh: Mesh
var sketchfab := false
const NEW_SIGHTS = {
	0: [Vector3(0,.053,.075), Vector3(0,.053,-.102), .27],
	2: [Vector3(0,.075,.105), Vector3(0,.106,-.33), .20],
	5: [Vector3(0,.034,.090), Vector3(0,.034,-.49), .19],
}
# Model-space rear/front centers measured from the replacement game meshes.
const REAR=[Vector3(0,.039,-.006),Vector3(0,.065,-.025),Vector3(0,.073,-.034)]
const FRONT=[Vector3(0,.039,-.248),Vector3(0,.074,-.478),Vector3(0,.079,-.527)]
# Rifle stocks extend about 0.27 m behind the receiver in model space.
# Seat them behind the view camera at full ADS so the butt face cannot render.
const REAR_SIGHT_DEPTH=[.32,.19,.19]
func iron_pose(view_scale=Vector3.ONE):
	var sights: Array = NEW_SIGHTS[gun] if sketchfab else [REAR[gun], FRONT[gun], REAR_SIGHT_DEPTH[gun]]
	var aim=(view_scale*(sights[1]-sights[0])).normalized()
	var pitch=atan2(-aim.y,-aim.z)
	var rear=Basis(Vector3.RIGHT,pitch)*(view_scale*sights[0])
	# ARC's solid rear insert reaches above its nominal sight marker.
	# Put the sight picture just above the insert.
	if gun==2 and not sketchfab:rear.y+=.017*view_scale.y
	# Keep rear sight a short distance ahead of the view camera.
	return {"rotation":Vector3(pitch,0,0),"origin":Vector3(-rear.x,-rear.y,-sights[2]-rear.z)/view_scale}

func set_ads_view(enabled: bool) -> void:
	if receiver:
		var mesh=ads_mesh if enabled else hip_mesh
		if receiver.mesh!=mesh:receiver.mesh=mesh

static func without_stock(source: ArrayMesh, to_weapon := Transform3D.IDENTITY, cut := .10) -> ArrayMesh:
	var result=ArrayMesh.new()
	for surface in source.get_surface_count():
		var arrays=source.surface_get_arrays(surface)
		var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		var kept=PackedInt32Array()
		for i in range(0,indices.size(),3):
			var a=indices[i]
			var b=indices[i+1]
			var c=indices[i+2]
			if maxf((to_weapon*vertices[a]).z,maxf((to_weapon*vertices[b]).z,(to_weapon*vertices[c]).z))<=cut:
				kept.append(a)
				kept.append(b)
				kept.append(c)
		if kept.is_empty():continue
		arrays[Mesh.ARRAY_INDEX]=kept
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},source.surface_get_format(surface))
		result.surface_set_material(result.get_surface_count()-1,source.surface_get_material(surface))
	return result

func relative_to_rig(node: Node3D) -> Transform3D:
	var result := Transform3D.IDENTITY
	while node != self:
		result = node.transform * result
		node = node.get_parent() as Node3D
	return result

static func mount(parent,id):
	var key=Assets.active_model_key("weapons/"+str(id))
	var model=Assets.instance(key)
	if not model:return null
	var rig=new()
	rig.gun=id
	rig.sketchfab=key.begins_with("weapons/sketchfab/")
	rig.add_child(model)
	if id in [1,2] or (id==5 and rig.sketchfab):
		var part := "SMG_Fixed" if id==1 else "ARC_Fixed"
		if rig.sketchfab:
			part = "m4a1_001_colt_m4_furniture_0" if id==2 else "m590_receiver_m590_furniture_0"
		rig.receiver=model.find_child(part,true,false) as MeshInstance3D
		if rig.sketchfab and not rig.receiver:
			for mesh in model.find_children("*","MeshInstance3D",true,false):
				if str(mesh.name).ends_with("_furniture_0"):rig.receiver=mesh
		if rig.receiver and rig.receiver.mesh is ArrayMesh:
			rig.hip_mesh=rig.receiver.mesh
			rig.ads_mesh=without_stock(rig.hip_mesh,rig.relative_to_rig(rig.receiver),.16 if rig.sketchfab else .10)
			if rig.ads_mesh.get_surface_count()==0:rig.receiver=null
		else:rig.receiver=null
	rig.muzzle=model.find_child("Muzzle",true,false)
	rig.port=model.find_child("EjectPort",true,false)
	rig.mag_node=model.find_child("Magazine",true,false)
	rig.trigger_node=model.find_child("Trigger",true,false)
	rig.bolt=model.find_child("Bolt",true,false)
	if not rig.bolt:rig.bolt=model.find_child("Slide",true,false)
	if not (rig.muzzle and rig.port and rig.mag_node and rig.bolt):
		rig.free()
		return null
	if rig.sketchfab and id==2:
		for mesh in model.find_children("*","MeshInstance3D",true,false):
			if not str(mesh.name).ends_with("_stanag_mag_0"):continue
			var local: Transform3D = rig.relative_to_rig(rig.mag_node).affine_inverse() * rig.relative_to_rig(mesh)
			mesh.owner=null
			mesh.reparent(rig.mag_node,false)
			mesh.transform=local
			break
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
