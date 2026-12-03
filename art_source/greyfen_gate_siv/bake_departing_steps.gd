extends SceneTree
## Dress the native steps with the same material slots, indexed geometry and
## already shared portrait textures as Siv's one-pail figure.
const PORTRAIT := "res://assets/narrative_props/greyfen/siv_through_the_gate.res"
const REST := "BothSoles"

func _initialize() -> void:
	PortableCompressedTexture2D.set_keep_all_compressed_buffers(true)
	var folder := OS.get_cmdline_user_args()[0]
	var materials := load("res://assets/narrative_props/greyfen/siv_water_pails.res") as ArrayMesh
	var marks: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("marks.json")))
	var poses: Array = marks["keys"]
	var steps := {}
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Siv taking two loaded steps and waiting with the fuller pail"
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	var track := []
	for title: String in poses:
		steps[title] = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join(title+".json")))
		if title != REST: mesh.add_blend_shape(title)
		var row: Dictionary = marks.poses[title]
		track.append({"pose":title,"time":float(row.seconds),"travel":float(row.travel),
				"eyes":_vec(row.eyes),"grip":_vec(row.grip)})
	var rest: Dictionary = marks.poses[REST]
	var bounds := AABB()
	var private_textures := {}
	for key: String in steps[REST]:
		var part: Dictionary = steps[REST][key]
		var base := _vectors(part.p)
		var normals := _vectors(part.n)
		var uv := PackedVector2Array()
		for j in range(0,part.uv.size(),2):
			uv.append(Vector2(part.uv[j],part.uv[j+1]))
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = base
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(part.i)
		var targets: Array[Array] = []
		for title: String in poses:
			if title == REST: continue
			var posed: Dictionary = steps[title][key]
			var p := _vectors(posed.p)
			var n := _vectors(posed.n)
			if p.size()!=base.size() or n.size()!=normals.size():
				push_error("Pose geometry mismatch on "+key+" in "+title)
				quit(ERR_INVALID_DATA)
				return
			for j in p.size():
				# A quarter-millimetre grid is enough on a walking boot. Round
				# the displacement only: the original skin and eyes retain their cut.
				bounds = bounds.expand(p[j])
				p[j] = (p[j]-base[j]).snappedf(.00025)
				n[j] = (n[j]-normals[j]).snappedf(.002)
			var delta := []
			delta.resize(Mesh.ARRAY_MAX)
			delta[Mesh.ARRAY_VERTEX] = p
			delta[Mesh.ARRAY_NORMAL] = n
			targets.append(delta)
		arrays[Mesh.ARRAY_VERTEX] = base
		arrays[Mesh.ARRAY_NORMAL] = normals
		var i := mesh.get_surface_count()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,targets)
		var slot := materials.surface_find_by_name(key)
		if mesh.get_surface_count() != i+1 or slot<0:
			push_error("Failed to dress or build Siv's "+key)
			quit(ERR_INVALID_DATA)
			return
		mesh.surface_set_name(i,key)
		var mat := materials.surface_get_material(slot).duplicate(false) as BaseMaterial3D
		for field: Dictionary in mat.get_property_list():
			if int(field.type) != TYPE_OBJECT or not (int(field.usage) & PROPERTY_USAGE_STORAGE): continue
			var tex := mat.get(field.name) as PortableCompressedTexture2D
			if tex != null and tex.resource_path.contains("::"):
				if not private_textures.has(tex): private_textures[tex] = tex.duplicate()
				mat.set(field.name,private_textures[tex])
		mesh.surface_set_material(i,mat)
	mesh.custom_aabb = bounds.merge(mesh.get_aabb()).grow(.006)
	mesh.set_meta("road_forward",Vector3.BACK)
	mesh.set_meta("face_mark",_vec(rest.eyes))
	mesh.set_meta("face_forward",_vec(rest.forward))
	mesh.set_meta("free_hand",_vec(rest.right_hand))
	mesh.set_meta("left_grip",_vec(rest.grip))
	mesh.set_meta("sole_l",_vec(rest.sole_l))
	mesh.set_meta("sole_r",_vec(rest.sole_r))
	mesh.set_meta("departure_steps",track)
	quit(ResourceSaver.save(mesh,folder.path_join(PORTRAIT.get_file()),ResourceSaver.FLAG_COMPRESS))

func _vec(v: Array) -> Vector3:
	return Vector3(v[0],v[1],v[2])

func _vectors(a: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(a.size()/3)
	for i in out.size(): out[i] = Vector3(a[i*3],a[i*3+1],a[i*3+2])
	return out
