extends SceneTree

const RAIDER := "wychwood_raider_creature|res://assets_external/design_pack_v1/creatures/M19_Wychwood_Raider.glb"
const OUT := "res://assets/characters/wychwood_raider_bound_foot.res"

func _initialize() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	var pieces: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("pattern.json")))
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var actor := (load(catalog[RAIDER].path) as PackedScene).instantiate()
	var body := actor.find_child("M19_Connected_Anatomy_SkinnedAssembly", true, false) as MeshInstance3D
	var slots := {}
	for i in body.skin.get_bind_count(): slots[str(body.skin.get_bind_name(i))] = i
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in pieces.p.size():
		var binds := PackedInt32Array()
		for j in pieces.j[i]: binds.append(slots[pieces.joints[int(j)]])
		surface.set_bones(binds)
		surface.set_weights(PackedFloat32Array(pieces.w[i]))
		surface.set_uv(Vector2(pieces.uv[i][0], pieces.uv[i][1]))
		surface.set_normal(_v(pieces.n[i]))
		surface.set_color(Color(pieces.c[i][0], pieces.c[i][1], pieces.c[i][2]))
		surface.add_vertex(_v(pieces.p[i]))
	for i in pieces.indices: surface.add_index(int(i))
	var grain := Image.load_from_file(folder.path_join("hide.png"))
	grain.generate_mipmaps()
	var leather := StandardMaterial3D.new()
	leather.resource_name = "Scuffed hide with pale cut edges"
	leather.vertex_color_use_as_albedo = true
	leather.vertex_color_is_srgb = true
	leather.albedo_texture = ImageTexture.create_from_image(grain)
	leather.cull_mode = BaseMaterial3D.CULL_DISABLED
	leather.roughness = .81
	leather.metallic_specular = .21
	surface.set_material(leather)
	var mesh := surface.commit()
	mesh.resource_name = "The foot through the spokes"
	actor.free()
	var result := ResourceSaver.save(mesh, OUT, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if result == OK: print("Cut three strips around the Raider's ankle and instep, ", FileAccess.get_size(OUT), " bytes")
	quit(result)

func _v(p: Array) -> Vector3:
	return Vector3(p[0], p[1], p[2])
