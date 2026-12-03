extends SceneTree
const KEY := "rootbound_colossus_boss|res://assets_external/design_pack_v1/creatures/M06_Rootbound_Colossus.glb"
const OUT := "res://assets/characters/rootbound_shoulder_axle.res"

func _initialize() -> void:
	var dir := OS.get_cmdline_user_args()[0]
	var fit: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("axle.json")))
	var cast: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var actor := (load(cast[KEY].path) as PackedScene).instantiate()
	var body := actor.find_child("M06_Connected_Anatomy_SkinnedAssembly", true, false) as MeshInstance3D
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	var bone := rig.find_bone(StringName(fit.joint))
	var slot := -1
	for i in body.skin.get_bind_count():
		if body.skin.get_bind_name(i) == StringName(fit.joint) or (bone >= 0 and body.skin.get_bind_bone(i) == bone):
			slot = i
			break
	actor.free()
	if slot < 0:
		push_error("The actual M06 upper shoulder bind is missing")
		quit(1)
		return
	var mesh := ArrayMesh.new()
	mesh.resource_name = "A wagon axle caught in the guardian's shoulder"
	for kind: String in ["wood", "iron", "bark"]:
		var paint := StandardMaterial3D.new()
		paint.vertex_color_use_as_albedo = true
		paint.vertex_color_is_srgb = true
		paint.roughness = 0.88
		paint.metallic_specular = 0.21
		match kind:
			"wood":
				paint.resource_name = "Shaped axle stock, worn hub bearing and cut end grain"
				var grain := Image.load_from_file(dir.path_join("grain.png"))
				grain.generate_mipmaps()
				var atlas := PortableCompressedTexture2D.new()
				atlas.set_keep_compressed_buffer(true)
				atlas.create_from_image(grain, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
				paint.albedo_texture = atlas
				paint.roughness = 0.78
			"iron":
				paint.resource_name = "A retaining hoop"
				paint.metallic = 0.58
				paint.roughness = 0.75
			"bark":
				paint.resource_name = "Weathered root wood closed over the axle"
		var arrays := _arrays(fit[kind], slot)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var i := mesh.get_surface_count()-1
		mesh.surface_set_name(i, kind)
		mesh.surface_set_material(i, paint)
	mesh.set_meta(&"shoulder_bind", slot)
	mesh.set_meta(&"seat", _point(fit.seat))
	var err := ResourceSaver.save(mesh, OUT, ResourceSaver.FLAG_BUNDLE_RESOURCES | ResourceSaver.FLAG_COMPRESS)
	if err == OK: print("Cooked ", OUT, " at native M06 ", mesh.get_meta(&"seat"), ", ", (fit.wood.i.size()+fit.iron.i.size()+fit.bark.i.size())/3, " triangles, ", FileAccess.get_file_as_bytes(OUT).size(), " bytes.")
	else: push_error(error_string(err))
	quit(err)

func _arrays(data: Dictionary, slot: int) -> Array:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for i in data.p.size():
		points.append(_point(data.p[i]))
		normals.append(_point(data.n[i]))
		uv.append(Vector2(data.uv[i][0], data.uv[i][1]))
		colors.append(Color(data.c[i][0], data.c[i][1], data.c[i][2]))
		bones.append_array(PackedInt32Array([slot, 0, 0, 0]))
		weights.append_array(PackedFloat32Array([1.0, 0.0, 0.0, 0.0]))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = points
	a[Mesh.ARRAY_NORMAL] = normals
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_COLOR] = colors
	a[Mesh.ARRAY_BONES] = bones
	a[Mesh.ARRAY_WEIGHTS] = weights
	a[Mesh.ARRAY_INDEX] = PackedInt32Array(data.i)
	return a

func _point(v: Array) -> Vector3:
	return Vector3(v[0], v[1], v[2])
