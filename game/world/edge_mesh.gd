class_name EdgeMesh
extends RefCounted
## Project a subdivided box onto a rounded core. Cache identical parts by size.
static var _cache := {}

static func make(dim: Vector3) -> Mesh:
	if _cache.has(dim): return _cache[dim]
	var src := BoxMesh.new()
	src.size = dim
	var thin := minf(dim.x,minf(dim.y,dim.z))
	if thin < 0.008: return src
	var r := minf(0.026,thin*0.23)
	var core := dim*0.5-Vector3.ONE*r
	src.subdivide_width = 2
	src.subdivide_height = 2
	src.subdivide_depth = 2
	var arrays := src.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i in points.size():
		var p := points[i]
		var anchor := p.sign()*core
		var n := Vector3.ZERO
		for k in 3:
			if absf(p[k]) > dim[k]*0.4: n[k] = signf(p[k])
		n = n.normalized()
		points[i] = anchor+n*r
		normals[i] = n
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	_cache[dim] = mesh
	return mesh
