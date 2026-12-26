extends RefCounted

var triangles={}

func prepare(mesh: Mesh):
	if not triangles.has(mesh):triangles[mesh]=mesh.generate_triangle_mesh()

func hit(mesh: Mesh,from: Vector3,to: Vector3) -> Dictionary:
	prepare(mesh)
	var surface: TriangleMesh=triangles[mesh]
	return surface.intersect_segment(from,to) if surface else {}

func project(node: MeshInstance3D,point: Vector3,axis: Vector3) -> Dictionary:
	var to_local=node.global_transform.affine_inverse()
	var center=to_local*point
	var direction=(to_local.basis*axis).normalized()
	var hit_point=hit(node.mesh,center-direction*.28,center+direction*.18)
	if not hit_point.is_empty() and center.distance_to(hit_point.position)<.21:return hit_point
	return {}
