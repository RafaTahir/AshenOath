extends SceneTree

## Author one unique pose stream. The fixture binds her original textured
## tailboard materials by surface name; these colors also work in isolation.
const Palette = preload("res://palette.gd")

func _initialize() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://sella.json"))
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Sella draws Oren into the crook of her right arm"
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	mesh.add_blend_shape(&"AroundHisBack")
	mesh.add_blend_shape(&"HoldClose")
	var bounds := AABB()
	for label: String in data.rest:
		var s: Dictionary = data.rest[label]
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = vectors(s.p)
		a[Mesh.ARRAY_NORMAL] = vectors(s.n)
		a[Mesh.ARRAY_INDEX] = PackedInt32Array(s.i)
		var uv := PackedVector2Array()
		for i in range(0,s.uv.size(),2): uv.append(Vector2(s.uv[i],s.uv[i+1]))
		a[Mesh.ARRAY_TEX_UV] = uv
		var shapes: Array[Array] = []
		for p: Vector3 in a[Mesh.ARRAY_VERTEX]: bounds = bounds.expand(p)
		for key: String in ["AroundHisBack","HoldClose"]:
			var target: Dictionary = data.shapes[key][label]
			var delta := []
			delta.resize(Mesh.ARRAY_MAX)
			delta[Mesh.ARRAY_VERTEX] = vectors(target.p)
			delta[Mesh.ARRAY_NORMAL] = vectors(target.n)
			for i in (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
				bounds = bounds.expand(a[Mesh.ARRAY_VERTEX][i] + delta[Mesh.ARRAY_VERTEX][i])
			shapes.append(delta)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,shapes)
		var slot := mesh.get_surface_count()-1
		var mat := StandardMaterial3D.new()
		var fabric: Array = Palette.FABRICS[label]
		mat.resource_name = "Sella " + label
		mat.albedo_color = Color(fabric[0])
		mat.roughness = fabric[2]
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mesh.surface_set_name(slot,label)
		mesh.surface_set_material(slot,mat)
	mesh.custom_aabb = bounds.grow(.001)
	for key: String in data.marks:
		var v: Array = data.marks[key]
		mesh.set_meta(key,Vector3(v[0],v[1],v[2]))
	var file: String = OS.get_cmdline_user_args()[0]
	var result := ResourceSaver.save(mesh,file,ResourceSaver.FLAG_COMPRESS)
	if result == OK: print("Cooked Sella's embrace ",FileAccess.get_file_as_bytes(file).size()," bytes; ",data.marks)
	else: push_error(error_string(result))
	quit(result)


func vectors(source: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(0,source.size(),3): out.append(Vector3(source[i],source[i+1],source[i+2]))
	return out
