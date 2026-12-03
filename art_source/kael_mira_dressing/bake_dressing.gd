extends SceneTree

const KAEL := "kael|res://assets_external/design_pack_v1/humans/P01_Kael.glb"
const OUTPUT := "res://assets/characters/kael_mira_dressing.res"


func _initialize() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	var pattern: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("pattern.json")))
	var actors: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var actor: Node = load(str(actors[pattern.get("actor", KAEL)].path)).instantiate()
	var body := actor.find_child(str(pattern.get("body", "P01_MotionFittedAssembly")), true, false) as MeshInstance3D
	var slots := {}
	for i in body.skin.get_bind_count():
		slots[str(body.skin.get_bind_name(i))] = i
	actor.free()

	var mesh := ArrayMesh.new()
	mesh.resource_name = str(pattern.get("title", "Kael's cut ranger sleeve and Mira's linen"))
	var cloth := _texture(folder.path_join("weave.png"), false)
	var nap := _texture(folder.path_join("weave_normal.png"), true)
	var labels: Dictionary = pattern.get("materials", {"MiraDressing":"P01 cut sleeve and folded dressing", "CleanStrip":"P01 fresh narrow linen"})
	for title: String in labels:
		var part: Dictionary = pattern.surfaces[title]
		var material := StandardMaterial3D.new()
		material.resource_name = str(labels[title])
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.albedo_texture = cloth
		material.normal_enabled = true
		material.normal_texture = nap
		material.normal_scale = .62
		material.roughness = .91
		material.metallic_specular = .19
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_material(material)
		for i: int in part.tri:
			var bones := PackedInt32Array([0,0,0,0])
			var weights := PackedFloat32Array([0.,0.,0.,0.])
			for k in 4:
				var index := i*4+k
				var amount := float(part.w[index])
				if amount <= .000001: continue
				var joint: String = pattern.joints[int(part.j[index])]
				if not slots.has(joint):
					push_error("Missing left sleeve binding " + joint)
					quit(1)
					return
				bones[k] = slots[joint]
				weights[k] = amount
			surface.set_bones(bones)
			surface.set_weights(weights)
			surface.set_color(Color(part.col[i*3],part.col[i*3+1],part.col[i*3+2]))
			surface.set_normal(Vector3(part.n[i*3],part.n[i*3+1],part.n[i*3+2]).normalized())
			surface.set_uv(Vector2(part.uv[i*2],part.uv[i*2+1]))
			surface.add_vertex(Vector3(part.p[i*3],part.p[i*3+1],part.p[i*3+2]))
		surface.index()
		surface.generate_tangents()
		surface.commit(mesh)
		mesh.surface_set_name(mesh.get_surface_count()-1,title)
	for key: String in pattern.targets:
		var target: Dictionary = pattern.targets[key]
		var binds := PackedInt32Array()
		var weights := PackedFloat32Array()
		for influence: Array in target.binds:
			binds.append(int(slots[str(influence[0])]))
			weights.append(float(influence[1]))
		var point := Vector3(target.point[0],target.point[1],target.point[2])
		var normal := Vector3(target.normal[0],target.normal[1],target.normal[2])
		mesh.set_meta(key, {"point": point, "normal": normal, "binds": binds, "weights": weights})
		print(key, " ", point, " ", normal, " ", target.binds)
	mesh.set_meta("fitted_size",Vector3(pattern.size[0],pattern.size[1],pattern.size[2]))
	var output := str(pattern.get("output", OUTPUT))
	var result := ResourceSaver.save(mesh, output, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if result != OK: push_error(error_string(result))
	else: print("Baked ", output)
	quit(result)


func _texture(path: String, normal_map: bool) -> PortableCompressedTexture2D:
	var image := Image.load_from_file(path)
	image.generate_mipmaps(normal_map)
	var texture := PortableCompressedTexture2D.new()
	texture.set_keep_compressed_buffer(true)
	texture.create_from_image(image, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS, normal_map)
	return texture
