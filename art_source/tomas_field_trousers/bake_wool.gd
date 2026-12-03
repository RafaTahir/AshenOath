extends SceneTree

const DONOR := "farmer_toma|res://assets_external/design_pack_v1/humans/C06_Farmer_Toma.glb"
const OUT := "res://assets/characters/tomas_field_trousers.res"

func _initialize() -> void:
	var dir := OS.get_cmdline_user_args()[0]
	var cut: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("cut.json")))
	var cast: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var actor := (load(cast[DONOR].path) as PackedScene).instantiate()
	var garment := actor.find_child("C06_MotionFittedAssembly", true, false) as MeshInstance3D
	var lookup := {}
	for i in garment.skin.get_bind_count(): lookup[str(garment.skin.get_bind_name(i))] = i
	var slots := PackedInt32Array()
	for joint: String in cut.names: slots.append(int(lookup.get(joint,-1)))
	actor.free()
	var wool := _surface(cut.cloth, slots)
	if wool == null:
		quit(1)
		return
	var image := Image.load_from_file(dir.path_join("grain.png"))
	image.generate_mipmaps()
	var texture := PortableCompressedTexture2D.new()
	texture.set_keep_compressed_buffer(true)
	texture.create_from_image(image, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	var paint := StandardMaterial3D.new()
	paint.resource_name = "Worn field wool and overcast flax"
	paint.albedo_texture = texture
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 0.94
	paint.metallic_specular = 0.22
	wool.surface_set_material(0, paint)
	wool.surface_set_name(0, "Toma's trouser mends")
	wool.resource_name = "Two working knees"
	var err := ResourceSaver.save(wool, OUT, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if err == OK:
		print("Cooked ", OUT, ", ", cut.cloth.i.size() / 3, " fitted triangles, ", FileAccess.get_file_as_bytes(OUT).size(), " bytes")
	else: push_error(error_string(err))
	quit(err)

func _surface(cut: Dictionary, slots: PackedInt32Array) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var uv := PackedVector2Array()
	var joints := PackedInt32Array()
	for i in range(0, cut.p.size(), 3):
		vertices.append(Vector3(cut.p[i], cut.p[i+1], cut.p[i+2]))
		normals.append(Vector3(cut.n[i], cut.n[i+1], cut.n[i+2]))
		colours.append(Color(cut.col[i], cut.col[i+1], cut.col[i+2]))
	for i in range(0, cut.uv.size(), 2):
		uv.append(Vector2(cut.uv[i], cut.uv[i+1]))
	for i in cut.j.size():
		var slot := slots[int(cut.j[i])]
		if slot < 0 and float(cut.w[i]) > 0.0:
			push_error("Missing live C06 bind on trousers")
			return null
		joints.append(maxi(0, slot))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = vertices
	a[Mesh.ARRAY_NORMAL] = normals
	a[Mesh.ARRAY_COLOR] = colours
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_BONES] = joints
	a[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array(cut.w)
	a[Mesh.ARRAY_INDEX] = PackedInt32Array(cut.i)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return mesh
