extends SceneTree
## Bind the three original C10 wool panels to the published named body.

const OUTPUT := "res://assets/characters/merrows_office_coat.res"
const ACTOR := "vargan_steward|res://assets_external/design_pack_v1/humans/C10_Steward_Merrow.glb"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2:
		push_error("Pass the cut pattern and its tobacco-wool atlas.")
		quit(1)
		return
	var pattern: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var library: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var donor: Node = load(library[ACTOR].path).instantiate()
	var body := donor.find_child("C10_MotionFittedAssembly", true, false) as MeshInstance3D
	var binds := {}
	for i in body.skin.get_bind_count():
		binds[str(body.skin.get_bind_name(i))] = i
	donor.free()

	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var coords := PackedVector2Array()
	var indices := PackedInt32Array()
	var weights := PackedFloat32Array()
	var joints := PackedInt32Array()
	for panel: Dictionary in pattern.panels:
		var first := points.size()
		for i in panel.p.size():
			points.append(Vector3(panel.p[i][0], panel.p[i][1], panel.p[i][2]))
			normals.append(Vector3(panel.n[i][0], panel.n[i][1], panel.n[i][2]))
			coords.append(Vector2(panel.uv[i][0], panel.uv[i][1]))
			var total := float(panel.w[i][0]) + float(panel.w[i][1]) + float(panel.w[i][2]) + float(panel.w[i][3])
			for j in 4:
				var influence := float(panel.w[i][j])
				var bone: String = pattern.bones[int(panel.j[i][j])]
				if influence > 0.0 and not binds.has(bone):
					push_error("Missing C10 skin binding: " + bone)
					quit(1)
					return
				joints.append(int(binds.get(bone,0)))
				weights.append(influence / total)
		for index: int in panel.indices:
			indices.append(first + index)
	var image := Image.load_from_file(args[1])
	image.generate_mipmaps()
	var weave := PortableCompressedTexture2D.new()
	weave.set_keep_compressed_buffer(true)
	weave.create_from_image(image, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY, false, 0.92)
	weave.resource_name = "Tobacco wool, pressed fronts and worked waist"
	var finish := StandardMaterial3D.new()
	finish.resource_name = "Merrow's old office broadcloth"
	finish.albedo_texture = weave
	finish.roughness = 0.92
	finish.metallic_specular = 0.28
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = coords
	arrays[Mesh.ARRAY_BONES] = joints
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Steward Merrow's good office coat"
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_name(0, "Two pressed fronts and the short back skirt")
	mesh.surface_set_material(0,finish)
	var result := ResourceSaver.save(mesh,OUTPUT,ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if result == OK:
		print("Merrow office wool: %d native vertices, %d triangles, %d bytes" % [points.size(),indices.size()/3,FileAccess.open(OUTPUT, FileAccess.READ).get_length()])
	else:
		push_error(error_string(result))
	quit(result)
