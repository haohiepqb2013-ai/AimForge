extends RefCounted

const NECK_Y=-.265

static func split(source: ArrayMesh,height: float=NECK_Y,cap_neck: bool=true) -> Array[ArrayMesh]:
	var head=SurfaceTool.new()
	var torso=SurfaceTool.new()
	head.begin(Mesh.PRIMITIVE_TRIANGLES)
	torso.begin(Mesh.PRIMITIVE_TRIANGLES)
	var arrays=source.surface_get_arrays(0)
	var points: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray=arrays[Mesh.ARRAY_COLOR]
	var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	var neck=PackedVector2Array()
	for offset in range(0,indices.size(),3):
		var triangle=[]
		for i in range(3):
			var index=indices[offset+i]
			triangle.append([points[index],colors[index]])
		clip_triangle(head,triangle,true,neck,height)
		clip_triangle(torso,triangle,false,neck,height)
	var outline=Geometry2D.convex_hull(neck)
	if cap_neck and outline.size()>3:
		outline.remove_at(outline.size()-1)
		var cap=Geometry2D.triangulate_polygon(outline)
		for surface in [head,torso]:
			surface.set_color(Color("39434b"))
			for corner in cap:
				var point=outline[corner]
				surface.add_vertex(Vector3(point.x,height,point.y))
	var output: Array[ArrayMesh]=[head.commit(),torso.commit()]
	for mesh in output:mesh.surface_set_material(0,source.surface_get_material(0))
	return output

static func clip_triangle(surface: SurfaceTool,triangle: Array,above: bool,neck: PackedVector2Array,height: float):
	var polygon=[]
	for i in range(3):
		var a=triangle[i]
		var b=triangle[(i+1)%3]
		var a_in=(a[0].y>=height)==above
		var b_in=(b[0].y>=height)==above
		if a_in:polygon.append(a)
		if a_in!=b_in:
			var t=(height-a[0].y)/(b[0].y-a[0].y)
			var point=a[0].lerp(b[0],t)
			polygon.append([point,a[1].lerp(b[1],t)])
			if above:neck.append(Vector2(point.x,point.z))
	for index in range(1,polygon.size()-1):
		for vertex in [polygon[0],polygon[index],polygon[index+1]]:
			surface.set_color(vertex[1])
			surface.add_vertex(vertex[0])
