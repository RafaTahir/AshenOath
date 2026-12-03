extends SceneTree
## Bake the shared lower into the original passengers' two posed bodies.
const OUTPUT := "res://assets/narrative_props/greyfen/the_two_chair_bearers.res"

func _initialize() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	var content: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("figure.json")))
	var mesh := ArrayMesh.new()
	mesh.resource_name = "The two passengers carrying their companion"
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_blend_shape("SetDown")
	var bounds := AABB()
	var first := true
	for key: String in content.parts:
		var source := folder.path_join(key)
		var base := []; base.resize(Mesh.ARRAY_MAX)
		base[Mesh.ARRAY_VERTEX] = _v3(source+"p.bin")
		base[Mesh.ARRAY_NORMAL] = _v3(source+"n.bin")
		var uvdata := FileAccess.get_file_as_bytes(source+"uv.bin").to_float32_array()
		var uv := PackedVector2Array()
		for i in range(0,uvdata.size(),2): uv.append(Vector2(uvdata[i],uvdata[i+1]))
		base[Mesh.ARRAY_TEX_UV] = uv
		base[Mesh.ARRAY_INDEX] = FileAccess.get_file_as_bytes(source+"i.bin").to_int32_array()
		var color := PackedColorArray()
		for rgb: Vector3 in _v3(source+"color.bin"): color.append(Color(rgb.x,rgb.y,rgb.z))
		base[Mesh.ARRAY_COLOR] = color
		var lowered := []; lowered.resize(Mesh.ARRAY_MAX)
		lowered[Mesh.ARRAY_VERTEX] = _v3(source+"d.bin")
		lowered[Mesh.ARRAY_NORMAL] = _v3(source+"dn.bin")
		for pose: Array in [base,lowered]:
			for point: Vector3 in pose[Mesh.ARRAY_VERTEX]:
				if first:
					bounds = AABB(point,Vector3.ZERO)
					first = false
				else: bounds = bounds.expand(point)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,base,[lowered])
		var slot := mesh.get_surface_count()-1
		mesh.surface_set_name(slot,key)
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.roughness = .87
		if key=="RoadWool":
			mat.resource_name = "Worn russet neck wool"
			mat.albedo_color = Color("#78694d")
			mat.roughness=.97
		else:
			var img := Image.load_from_file(source+".png")
			img.generate_mipmaps()
			var atlas := PortableCompressedTexture2D.new()
			atlas.set_keep_compressed_buffer(true)
			atlas.create_from_image(img,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY,false,.92)
			mat.albedo_texture=atlas
			mat.resource_name="Road-worn village clothing and skin"
		mesh.surface_set_material(slot,mat)
	mesh.custom_aabb=bounds.grow(.001)
	for label: String in content.marks:
		var p: Array=content.marks[label]
		mesh.set_meta(label,Vector3(p[0],p[1],p[2]))
	var err := ResourceSaver.save(mesh,OUTPUT,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Two chair bearers ",error_string(err)," • bounds ",bounds,
			" • set-down left thumb / first pads ",mesh.get_meta("left_thumb_down")," ",mesh.get_meta("left_index_down")," ",mesh.get_meta("left_middle_down"),
			" • right ",mesh.get_meta("right_thumb_down")," ",mesh.get_meta("right_index_down")," ",mesh.get_meta("right_middle_down"),
			" • rear palm ",mesh.get_meta("right_post_palm_down")," • eyes ",mesh.get_meta("left_eyes_down")," ",mesh.get_meta("right_eyes_down"))
	quit(err)

func _v3(path: String) -> PackedVector3Array:
	var data := FileAccess.get_file_as_bytes(path).to_float32_array()
	var vectors := PackedVector3Array()
	for i in range(0,data.size(),3): vectors.append(Vector3(data[i],data[i+1],data[i+2]))
	return vectors
