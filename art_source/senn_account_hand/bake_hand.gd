extends SceneTree
## The offline author reads the living character's injury turns. This second
## step binds only the used regions of his prepared sleeve and skin materials.

const TURN_SCENE := "res://assets/characters/senn_healed_little_finger.scn"
const CAST := "captain_senn|res://assets_external/design_pack_v1/humans/C07_Captain_Senn.glb"
const BODY := ^"Armature/Skeleton3D/C07_MotionFittedAssembly"
const NATIVE_SURFACE := {"Captain_Senn_MI_Ranger": 2, "Captain_Senn_MI_Regular_Male": 3}
const MATERIAL_MAPS := [
	BaseMaterial3D.TEXTURE_ALBEDO, BaseMaterial3D.TEXTURE_METALLIC, BaseMaterial3D.TEXTURE_ROUGHNESS,
	BaseMaterial3D.TEXTURE_NORMAL, BaseMaterial3D.TEXTURE_AMBIENT_OCCLUSION
]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args[0] == "read_turns":
		var existing := (load(TURN_SCENE) as PackedScene).instantiate()
		var middle: Quaternion = existing.get("middle_turn")
		var tip: Quaternion = existing.get("tip_turn")
		var out := FileAccess.open(args[1], FileAccess.WRITE)
		out.store_string(JSON.stringify({"middle": [middle.x, middle.y, middle.z, middle.w],
				"tip": [tip.x, tip.y, tip.z, tip.w]}, "", true, true))
		out.close()
		existing.free()
		quit()
		return
	var cast: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var actor := (load(str(cast[CAST]["path"])) as PackedScene).instantiate()
	var body := actor.get_node(BODY) as MeshInstance3D
	var result := ArrayMesh.new()
	result.resource_name = "Captain Senn's hand resting against the command table"
	result.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	result.add_blend_shape(&"LittleFingerLift")
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string(args[1]))
	for row: Dictionary in rows:
		var material_id := str(row.material)
		var uv := PackedVector2Array()
		var minimum := Vector2.ONE
		var maximum := Vector2.ZERO
		for i in range(0, row.uv.size(), 2):
			var point := Vector2(row.uv[i], row.uv[i + 1])
			minimum = minimum.min(point)
			maximum = maximum.max(point)
			uv.append(point)
		# Quantize the bounds on an 8-bit grid. Normal, roughness and colour
		# maps share the same exact UV subwindow at the native atlas sizes.
		minimum = (((minimum * 256.0).floor() - Vector2.ONE) / 256.0).max(Vector2.ZERO)
		maximum = (((maximum * 256.0).ceil() + Vector2.ONE) / 256.0).min(Vector2.ONE)
		var window := Rect2(minimum, maximum - minimum)
		for i in uv.size():
			uv[i] = (uv[i] - window.position) / window.size
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _vec3(row.vertices)
		arrays[Mesh.ARRAY_NORMAL] = _vec3(row.normals)
		arrays[Mesh.ARRAY_TANGENT] = PackedFloat32Array(row.tangents)
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(row.indices)
		var colours := PackedColorArray()
		for i in range(0, row.colors.size(), 4):
			colours.append(Color(row.colors[i], row.colors[i + 1], row.colors[i + 2], row.colors[i + 3]))
		arrays[Mesh.ARRAY_COLOR] = colours
		var lift := []
		lift.resize(Mesh.ARRAY_MAX)
		lift[Mesh.ARRAY_VERTEX] = _vec3(row.lift)
		lift[Mesh.ARRAY_NORMAL] = _vec3(row.normal_delta)
		lift[Mesh.ARRAY_TANGENT] = PackedFloat32Array(row.tangent_delta)
		var shapes: Array[Array] = [lift]
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes)
		var index := result.get_surface_count() - 1
		result.surface_set_name(index, material_id)
		var native := body.get_active_material(NATIVE_SURFACE[material_id]) as StandardMaterial3D
		result.surface_set_material(index, _crop_material(native, window, material_id))
	var error := ResourceSaver.save(result, args[2], ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	actor.free()
	if error == OK:
		print("Baked ", args[2], " with ", result.get_surface_count(), " fitted C07 surfaces and LittleFingerLift.")
	else:
		push_error(error_string(error))
	quit(error)

func _vec3(data: Array) -> PackedVector3Array:
	var vectors := PackedVector3Array()
	for i in range(0, data.size(), 3):
		vectors.append(Vector3(data[i], data[i + 1], data[i + 2]))
	return vectors

func _crop_material(source: StandardMaterial3D, window: Rect2, title: String) -> StandardMaterial3D:
	var copy := source.duplicate() as StandardMaterial3D
	copy.resource_name = title + " table insert"
	copy.texture_repeat = false
	var remapped: Dictionary = {}
	for channel in MATERIAL_MAPS:
		var original := source.get_texture(channel)
		if original == null:
			continue
		if not remapped.has(original):
			var image := original.get_image()
			if image.is_compressed():
				image.decompress()
			image.clear_mipmaps()
			var size := Vector2(image.get_size())
			var area := Rect2i(Vector2i((window.position * size).round()), Vector2i((window.size * size).round()))
			var tile := image.get_region(area)
			var longest := maxi(tile.get_width(), tile.get_height())
			if longest > 448:
				var scale := 448.0 / float(longest)
				tile.resize(maxi(1, roundi(tile.get_width() * scale)), maxi(1, roundi(tile.get_height() * scale)), Image.INTERPOLATE_LANCZOS)
			var normal_map: bool = channel == BaseMaterial3D.TEXTURE_NORMAL
			tile.generate_mipmaps(normal_map)
			var texture := PortableCompressedTexture2D.new()
			texture.set_keep_compressed_buffer(true)
			texture.create_from_image(tile, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS, normal_map)
			texture.resource_name = title + " cropped " + str(channel)
			remapped[original] = texture
		copy.set_texture(channel, remapped[original])
	return copy
