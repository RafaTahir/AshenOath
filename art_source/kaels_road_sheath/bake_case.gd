extends SceneTree

const ACTOR := "player_kael|res://assets_external/design_pack_v1/humans/P01_Kael.glb"
const CASE := "res://assets/characters/kaels_road_sheath.res"
const GRIP := "res://assets/narrative_props/wychwood/kaels_worn_grip.res"

func _initialize() -> void:
	var input: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	var actors: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var original := (load(str(actors[ACTOR].path)) as PackedScene).instantiate()
	var body := original.find_child("P01_MotionFittedAssembly",true,false) as MeshInstance3D
	var slots := PackedInt32Array()
	var weights := PackedFloat32Array(input.weights)
	for id: String in input.bones:
		var slot := -1
		for i in body.skin.get_bind_count():
			if body.skin.get_bind_name(i) == StringName(id):
				slot = i
				break
		if slot < 0:
			push_error("Missing P01 coat bind: "+id)
			original.free()
			quit(ERR_INVALID_DATA)
			return
		slots.append(slot)
	original.free()
	var worn := _mesh(input.worn, "Kael's road sheath", slots, weights)
	var grip := _mesh(input.grip, "The loose rivet in Kael's grip", PackedInt32Array(), PackedFloat32Array())
	var error := ResourceSaver.save(worn, CASE, ResourceSaver.FLAG_COMPRESS)
	if error == OK: error = ResourceSaver.save(grip, GRIP, ResourceSaver.FLAG_COMPRESS)
	print("Kael's travelling sheath and Wychwood grip: ",error_string(error))
	quit(error)

func _vectors(flat: Array) -> PackedVector3Array:
	var vertices := PackedVector3Array()
	for i in range(0,flat.size(),3):
		vertices.append(Vector3(flat[i],flat[i+1],flat[i+2]))
	return vertices

func _mesh(data: Dictionary, title: String, slots: PackedInt32Array, weights: PackedFloat32Array) -> ArrayMesh:
	var fields := []
	fields.resize(Mesh.ARRAY_MAX)
	var vertices := _vectors(data.p)
	fields[Mesh.ARRAY_VERTEX] = vertices
	fields[Mesh.ARRAY_NORMAL] = _vectors(data.n)
	var colors := PackedColorArray()
	for value: Vector3 in _vectors(data.colors): colors.append(Color(value.x,value.y,value.z))
	fields[Mesh.ARRAY_COLOR] = colors
	fields[Mesh.ARRAY_INDEX] = PackedInt32Array(data.i)
	if not slots.is_empty():
		var joints := PackedInt32Array()
		var amounts := PackedFloat32Array()
		for i in vertices.size():
			joints.append_array(slots)
			amounts.append_array(weights)
		fields[Mesh.ARRAY_BONES] = joints
		fields[Mesh.ARRAY_WEIGHTS] = amounts
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = .74
	var mesh := ArrayMesh.new()
	mesh.resource_name = title
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, fields)
	mesh.surface_set_material(0, material)
	return mesh
