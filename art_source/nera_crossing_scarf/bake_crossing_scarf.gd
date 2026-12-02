extends SceneTree

## Make a single cloth surface bound to the prepared Nera skin.
const ASSET := "res://assets/characters/nera_crossing_scarf.res"
const DONOR := "nera|res://assets_external/design_pack_v1/humans/C12_Nera.glb"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		quit(1)
		return
	var pattern: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var actors: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var actor: Node = load(actors[DONOR].path).instantiate()
	var body := actor.find_child("C12_MotionFittedAssembly", true, false) as MeshInstance3D
	if body == null or body.skin == null:
		actor.free()
		quit(1)
		return
	var slots := {}
	for i in body.skin.get_bind_count():
		slots[str(body.skin.get_bind_name(i))] = i
	actor.free()
	var positions := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for v: Array in pattern.vertices:
		positions.append(Vector3(v[0][0],v[0][1],v[0][2]))
		colors.append(Color8(int(v[2][0]),int(v[2][1]),int(v[2][2])))
		uvs.append(Vector2(v[3][0],v[3][1]))
		var influences: Array = v[1]
		for k in 4:
			if k >= influences.size():
				bones.append(0)
				weights.append(0.)
				continue
			var joint: String = pattern.joints[int(influences[k][0])]
			if not slots.has(joint):
				push_error("Nera's scarf needs the prepared bind " + joint)
				quit(1)
				return
			bones.append(slots[joint])
			weights.append(influences[k][1])
	var normals := PackedVector3Array()
	normals.resize(positions.size())
	var indices := PackedInt32Array()
	for tri: Array in pattern.faces:
		var a := int(tri[0])
		var b := int(tri[1])
		var c := int(tri[2])
		var normal := (positions[b]-positions[a]).cross(positions[c]-positions[a])
		normals[a] += normal
		normals[b] += normal
		normals[c] += normal
		indices.append_array(PackedInt32Array([a,c,b]))
	for i in normals.size():
		normals[i] = normals[i].normalized() if normals[i].length_squared() > 0.0 else Vector3.BACK
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = indices
	var cloth := StandardMaterial3D.new()
	cloth.resource_name = "Crossing scarf — russet wool and weathered yarn ends"
	cloth.roughness = 0.94
	cloth.vertex_color_use_as_albedo = true
	cloth.vertex_color_is_srgb = true
	cloth.albedo_texture = _yarn()
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.resource_name = "Nera — gathered crossing scarf"
	mesh.surface_set_name(0,"Turned fold, tucked knot and loose end")
	mesh.surface_set_material(0,cloth)
	var result := ResourceSaver.save(mesh, ASSET, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if result != OK:
		push_error(error_string(result))
	quit(0 if result == OK else 1)


func _yarn() -> PortableCompressedTexture2D:
	var image := Image.create(96,96,false,Image.FORMAT_RGB8)
	for y in 96:
		for x in 96:
			var course := sin(TAU*x/4.0)
			var weft := cos(TAU*y/6.0)
			var raised := posmod(floori(x/4.0)+floori(y/6.0),2) == 0
			var nap := 0.024*sin(TAU*(x+2*y)/48.0)
			var yarn := 0.942 + nap + (course*0.033+weft*0.014 if raised else weft*0.036+course*0.012)
			image.set_pixel(x,y,Color(yarn,yarn,yarn))
	image.generate_mipmaps()
	var baked := PortableCompressedTexture2D.new()
	baked.set_keep_compressed_buffer(true)
	baked.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	baked.resource_name = "Fulled crossing wool"
	return baked
