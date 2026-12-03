extends RefCounted

# The hollow lies between the two straps on the front of the original M05.
# Keep the straps' footprints still as the clay either side of them moves.
var straps: Array[PackedVector3Array] = []

func sculpt(figure: ArrayMesh) -> ArrayMesh:
	var clay := -1
	for i in figure.get_surface_count():
		var label := str(figure.surface_get_name(i)).to_lower()
		var mat := figure.surface_get_material(i)
		if mat != null: label += " " + str(mat.resource_name).to_lower()
		if "m05_clayskin" in label: clay = i
		if "m05_harness" in label: _front_straps(figure.surface_get_arrays(i))
	if clay < 0 or straps.is_empty(): return null

	var arrays := figure.surface_get_arrays(clay)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var tangents := PackedFloat32Array()
	if arrays[Mesh.ARRAY_TANGENT] != null: tangents = arrays[Mesh.ARRAY_TANGENT]
	var shifts := PackedVector3Array()
	var normal_shifts := PackedVector3Array()
	var tangent_shifts := PackedFloat32Array()
	shifts.resize(points.size())
	normal_shifts.resize(points.size())
	tangent_shifts.resize(tangents.size())
	var changed := 0
	for i in points.size():
		var p := points[i]
		shifts[i] = _open(p)
		if shifts[i].length_squared() < .00000000001: continue
		changed += 1
		# A narrow fold changes the old normal and tangent together. Retain the
		# imported smoothing and source normal map across the skin's UV seams.
		var step := .0015
		var jacobian := Basis.IDENTITY
		for axis in 3:
			var delta := Basis.IDENTITY[axis]*step
			jacobian[axis] += (_open(p+delta)-_open(p-delta))/(2.*step)
		if absf(jacobian.determinant()) < .001: continue
		normal_shifts[i] = (jacobian.inverse().transposed()*normals[i]).normalized() - normals[i]
		if not tangents.is_empty():
			var j := i*4
			var t := Vector3(tangents[j],tangents[j+1],tangents[j+2])
			var moved := (jacobian*t).normalized()-t
			tangent_shifts[j] = moved.x
			tangent_shifts[j+1] = moved.y
			tangent_shifts[j+2] = moved.z
	if changed < 60: return null
	var shape := []
	shape.resize(Mesh.ARRAY_MAX)
	shape[Mesh.ARRAY_VERTEX] = shifts
	shape[Mesh.ARRAY_NORMAL] = normal_shifts
	if not tangents.is_empty(): shape[Mesh.ARRAY_TANGENT] = tangent_shifts
	for c in range(Mesh.ARRAY_CUSTOM0,Mesh.ARRAY_CUSTOM3+1): arrays[c] = null
	var format := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if arrays[Mesh.ARRAY_BONES].size() == points.size()*8 else 0
	var clay_skin := ArrayMesh.new()
	clay_skin.resource_name = "The hollow between the Bell-Eater’s chest straps"
	clay_skin.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	clay_skin.add_blend_shape(&"OpenTheHollow")
	clay_skin.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[shape],{},format)
	clay_skin.surface_set_name(0,"M05_ClaySkin")
	clay_skin.custom_aabb = figure.get_aabb().grow(.09)
	print("M05 clay: ",changed," fitted chest and throat vertices.")
	return clay_skin

func _front_straps(arrays: Array) -> void:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for j in range(0,indices.size(),3):
		var tri := PackedVector3Array([vertices[indices[j]],vertices[indices[j+1]],vertices[indices[j+2]]])
		var center := (tri[0]+tri[1]+tri[2])/3.
		if center.z > .01 and center.z < .45 and center.y > 2.36: straps.append(tri)

func _strap_clearance(p: Vector3) -> float:
	var nearest := .105
	for tri in straps:
		var start := Vector3.INF
		for edge in 3:
			var a := tri[edge]
			var b := tri[(edge+1)%3]
			if (a.y > p.y) == (b.y > p.y): continue
			var cut := a.lerp(b,(p.y-a.y)/(b.y-a.y))
			if start.is_finite():
				var close := Geometry3D.get_closest_point_to_segment(p,start,cut) if not start.is_equal_approx(cut) else cut
				nearest = minf(nearest,p.distance_to(close))
				break
			start = cut
	return smoothstep(.027,.100,nearest)

func _open(p: Vector3) -> Vector3:
	var side := absf(p.x)
	if p.y <= 2.47 or p.y >= 3.49 or side >= .49 or p.z <= -.09: return Vector3.ZERO
	var front := smoothstep(-.085,.15,p.z)
	var ribs := smoothstep(2.47,2.75,p.y)*(1.-smoothstep(3.02,3.25,p.y))*(1.-smoothstep(.35,.49,side))
	var throat := smoothstep(3.13,3.32,p.y)*(1.-smoothstep(3.36,3.49,p.y))*(1.-smoothstep(.11,.24,side))
	var sternum := exp(-pow(side/.129,2.))
	var rib_ridge := exp(-pow((side-.278)/.119,2.))
	var give := front*_strap_clearance(p)
	return Vector3(tanh(p.x/.12)*(.061*ribs+.018*throat),
		ribs*(.019*rib_ridge-.039*sternum)-.015*throat,
		ribs*(.036*rib_ridge-.097*sternum)+throat*(.022-.058*sternum))*give
