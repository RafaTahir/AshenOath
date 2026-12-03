extends "res://palette.gd"

func _initialize() -> void:
	var cut: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://hand.json"))
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Sella's waiting hand under the wagon"
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	mesh.add_blend_shape(&"PutOutHerHand")
	var box := AABB()
	for fabric: String in cut.base:
		var part: Dictionary = cut.base[fabric]
		var rested := []
		rested.resize(Mesh.ARRAY_MAX)
		var p := _vectors(part.p)
		var n := _vectors(part.n)
		rested[Mesh.ARRAY_VERTEX] = p
		rested[Mesh.ARRAY_NORMAL] = n
		rested[Mesh.ARRAY_INDEX] = PackedInt32Array(part.i)
		var uv := PackedVector2Array()
		for k in range(0,part.uv.size(),2): uv.append(Vector2(part.uv[k],part.uv[k+1]))
		rested[Mesh.ARRAY_TEX_UV] = uv
		var opened := []
		opened.resize(Mesh.ARRAY_MAX)
		var toward := _vectors(cut.open[fabric].p)
		var turned := _vectors(cut.open[fabric].n)
		for i in p.size():
			box = box.expand(p[i]).expand(toward[i])
			toward[i] -= p[i]
			turned[i] -= n[i]
		opened[Mesh.ARRAY_VERTEX] = toward
		opened[Mesh.ARRAY_NORMAL] = turned
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,rested,[opened])
		var surface := mesh.get_surface_count()-1
		mesh.surface_set_name(surface,fabric)
		mesh.surface_set_material(surface,_material(fabric))
	mesh.custom_aabb = box.grow(.001)
	mesh.set_meta(&"offered_palm",Vector3(cut.palm[0],cut.palm[1],cut.palm[2]))
	var out := OS.get_cmdline_user_args()[0]
	var err := ResourceSaver.save(mesh,out,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Sella's open palm, turned cuff and sleeve: ",FileAccess.get_size(out)," bytes, ",error_string(err))
	quit(err)
