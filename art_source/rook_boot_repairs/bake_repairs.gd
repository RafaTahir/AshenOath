extends SceneTree

const SOURCE := "rook|res://assets_external/design_pack_v1/humans/C02_Rook.glb"
const OUTPUT := "res://assets/characters/rook_boot_repairs.res"


func _initialize() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	var pattern: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("uppers.json")))
	var actors: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var actor: Node = load(str(actors[SOURCE].path)).instantiate()
	var body := actor.find_child("C02_MotionFittedAssembly", true, false) as MeshInstance3D
	var slots := {}
	for i in body.skin.get_bind_count():
		slots[str(body.skin.get_bind_name(i))] = i
	actor.free()

	var grain := _texture(folder.path_join("grain.png"), false)
	var nap := _texture(folder.path_join("nap.png"), true)
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Rook's mismatched old boot repairs"
	for key: String in pattern.surfaces:
		var part: Dictionary = pattern.surfaces[key]
		var dye := StandardMaterial3D.new()
		dye.vertex_color_use_as_albedo = true
		dye.vertex_color_is_srgb = true
		var leather := key != "Seams"
		if leather:
			dye.albedo_texture = grain
			dye.normal_enabled = true
			dye.normal_texture = nap
			dye.normal_scale = 0.51 if key == "Cap" else 0.79
		match key:
			"Cap":
				dye.resource_name = "Warm toe leather, buffed by hand"
				dye.roughness = .53
				dye.metallic_specular = .31
			"Quarter":
				dye.resource_name = "Weathered brown quarter offcut"
				dye.roughness = .85
			"WornHeel":
				dye.resource_name = "Rolled and worn leather heel edge"
				dye.roughness = .72
			"Seams":
				dye.resource_name = "Waxed shoe thread and dark repair cord"
				dye.roughness = .88
				dye.metallic_specular = .21
		if not _add_surface(mesh, key, part, pattern.joints, slots, dye, leather):
			quit(1)
			return
	for label: String in pattern.targets:
		var target: Dictionary = pattern.targets[label]
		if not slots.has(target.joint):
			push_error("Unbound foot socket: " + str(target.joint))
			quit(1)
			return
		var p: Array = target.point
		var n: Array = target.normal
		var binds := PackedInt32Array()
		var weights := PackedFloat32Array()
		for influence: Array in target.influences:
			var name_on_skin := str(influence[0])
			if not slots.has(name_on_skin):
				push_error("Missing marker bind " + name_on_skin)
				quit(1)
				return
			binds.append(slots[name_on_skin])
			weights.append(float(influence[1]))
		mesh.set_meta(label, {"binds": binds, "weights": weights, "point": Vector3(p[0],p[1],p[2]), "normal": Vector3(n[0],n[1],n[2]),
			"bind": int(slots[target.joint]), "bone": str(target.joint)})
		print(label, " ", mesh.get_meta(label), " ", target.influences)
	var result := ResourceSaver.save(mesh, OUTPUT, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if result != OK:
		push_error(error_string(result))
	else:
		print("Baked ", OUTPUT)
	quit(result)


func _texture(path: String, normal_map: bool) -> PortableCompressedTexture2D:
	var image := Image.load_from_file(path)
	image.generate_mipmaps(normal_map)
	var texture := PortableCompressedTexture2D.new()
	texture.set_keep_compressed_buffer(true)
	texture.create_from_image(image, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS, normal_map)
	return texture


func _add_surface(mesh: ArrayMesh, title: String, part: Dictionary, names: Array, slots: Dictionary,
		material: Material, generate_tangents: bool) -> bool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	for ix: int in part.tri:
		var i := ix*3
		var v := Vector3(part.p[i], part.p[i+1], part.p[i+2])
		var n := Vector3(part.n[i], part.n[i+1], part.n[i+2])
		var bones := PackedInt32Array([0,0,0,0])
		var weights := PackedFloat32Array([0.,0.,0.,0.])
		for k in 4:
			var j := ix*4+k
			var weight := float(part.w[j])
			if weight <= .000001:
				continue
			var joint: String = names[int(part.j[j])]
			if not slots.has(joint):
				push_error("Missing C02 shoe bind " + joint)
				return false
			bones[k] = slots[joint]
			weights[k] = weight
		surface.set_bones(bones)
		surface.set_weights(weights)
		surface.set_normal(n.normalized())
		surface.set_color(Color(part.col[i],part.col[i+1],part.col[i+2]))
		if generate_tangents:
			surface.set_uv(Vector2(part.uv[ix*2], part.uv[ix*2+1]))
		surface.add_vertex(v)
	surface.index()
	if generate_tangents:
		surface.generate_tangents()
	surface.commit(mesh)
	mesh.surface_set_name(mesh.get_surface_count()-1, title)
	return true
