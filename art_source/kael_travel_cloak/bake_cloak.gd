extends SceneTree

const KEY := "player_kael|res://assets_external/design_pack_v1/humans/P01_Kael.glb"
const OUT := "res://assets/characters/kael_travel_cloak.res"
const COLORS := {"wool":"#52655c","facing":"#454a42","turned_hem":"#637064","thread":"#968b70","toggle":"#675341","leather":"#594638"}

func _initialize() -> void:
	var source: String = OS.get_cmdline_user_args()[0]
	var cloth: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(source.path_join("cloak.json")))
	var actors: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var actor: Node = load(str(actors[KEY].path)).instantiate()
	var body := actor.find_child("P01_MotionFittedAssembly",true,false) as MeshInstance3D
	var bones := {}
	for i in body.skin.get_bind_count(): bones[str(body.skin.get_bind_name(i))] = i
	var bindings := PackedInt32Array()
	for name: String in cloth.bones: bindings.append(int(bones.get(name,-1)))
	actor.free()
	var wool := Image.load_from_file(source.path_join("wool.png"))
	wool.generate_mipmaps()
	var texture := PortableCompressedTexture2D.new()
	texture.set_keep_compressed_buffer(true)
	texture.create_from_image(wool,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY,false,.84)
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Kael's travelling cloak"
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	mesh.add_blend_shape("OnTheRoad")
	mesh.add_blend_shape("Turning")
	mesh.add_blend_shape("LeftFootfall")
	mesh.add_blend_shape("RightFootfall")
	mesh.add_blend_shape("AroundHarlsBell")
	mesh.add_blend_shape("ForwardShoulder")
	mesh.add_blend_shape("GatheredShoulder")
	for key: String in ["bell_mouth","bell_axis","bell_cross"]:
		var v: Array = cloth[key]
		mesh.set_meta(key,Vector3(v[0],v[1],v[2]))
	mesh.set_meta("bell_ties",cloth.bell_ties)
	for key: String in cloth.parts:
		if not _panel(mesh,cloth.parts[key],key,bindings,texture):
			push_error("Kael's cloak requires the fitted coat's shoulder and spine bindings.")
			quit(1)
			return
	var result := ResourceSaver.save(mesh,OUT,ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Baked Kael's travelling cloak: ",error_string(result))
	quit(result)

func _xyz(flat: Array) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in range(0,flat.size(),3): points.append(Vector3(flat[i],flat[i+1],flat[i+2]))
	return points

func _panel(mesh: ArrayMesh, part: Dictionary, key: String, bindings: PackedInt32Array, cloth: Texture2D) -> bool:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _xyz(part.pos)
	arrays[Mesh.ARRAY_NORMAL] = _xyz(part.normal)
	var uv := PackedVector2Array()
	for i in range(0,part.uv.size(),2): uv.append(Vector2(part.uv[i],part.uv[i+1]))
	arrays[Mesh.ARRAY_TEX_UV] = uv
	var joints := PackedInt32Array()
	for i in part.j.size():
		var bind := bindings[int(part.j[i])]
		if bind < 0 and float(part.w[i]) > 0: return false
		joints.append(maxi(0,bind))
	arrays[Mesh.ARRAY_BONES] = joints
	arrays[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array(part.w)
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(part.i)
	var shapes: Array = []
	for target: String in ["lift","sway","left_step","right_step","bell","bow_shoulder","draw_shoulder"]:
		var shape := []
		shape.resize(Mesh.ARRAY_MAX)
		shape[Mesh.ARRAY_VERTEX] = _xyz(part[target])
		shape[Mesh.ARRAY_NORMAL] = _xyz(part["n"+target])
		shapes.append(shape)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,shapes)
	var mat := StandardMaterial3D.new()
	mat.resource_name = "Kael's cloak — " + key
	mat.albedo_color = Color(COLORS[key])
	mat.albedo_texture = cloth if key not in ["toggle", "leather"] else null
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = {"toggle": .79, "leather": .86}.get(key, .95)
	var index := mesh.get_surface_count()-1
	mesh.surface_set_name(index,key)
	mesh.surface_set_material(index,mat)
	return true
