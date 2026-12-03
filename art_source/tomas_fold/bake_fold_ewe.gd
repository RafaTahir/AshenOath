extends SceneTree

const OUTPUT := "res://assets/narrative_props/greyfen/fold_ewe.scn"

func _vec(values: Array, index: int) -> Vector3:
	return Vector3(values[index], values[index+1], values[index+2])

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var source := "/tmp/ashenoath_fold_ewe.json" if args.is_empty() else args[0]
	var data = JSON.parse_string(FileAccess.get_file_as_string(source))
	if not data is Dictionary:
		push_error("Author the fold ewe before cooking its native surfaces.")
		quit(1)
		return
	var figure := Node3D.new()
	figure.name = "FoldEwe"
	var head: MeshInstance3D
	var wool := StandardMaterial3D.new()
	wool.resource_name = "Oatmeal fleece, horn and weathered facial wool"
	wool.vertex_color_use_as_albedo = true
	wool.vertex_color_is_srgb = true
	wool.roughness = .91
	var hide := wool.duplicate() as StandardMaterial3D
	hide.resource_name = "Fine face hair and folded ear skin"
	hide.roughness = .79
	for part: String in ["FleeceAndFeet", "ListeningHead", "EarLeft", "EarRight", "LowerJaw"]:
		var src: Dictionary = data[part]
		var points := PackedVector3Array()
		var normals := PackedVector3Array()
		var colors := PackedColorArray()
		for offset in range(0, src.points.size(), 3):
			points.append(_vec(src.points, offset))
			normals.append(_vec(src.normals, offset))
			var rgb := _vec(src.colors, offset)
			colors.append(Color(rgb.x, rgb.y, rgb.z))
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(src.indices)
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, wool if part == "FleeceAndFeet" else hide)
		mesh.resource_name = part
		var node := MeshInstance3D.new()
		node.name = part
		node.mesh = mesh
		node.visibility_range_end = 30.
		node.visibility_range_end_margin = 2.
		var pivot := _vec(src.origin, 0)
		if part.begins_with("Ear") or part == "LowerJaw":
			head.add_child(node)
			node.position = pivot - head.position
		else:
			figure.add_child(node)
			node.position = pivot
		if part == "ListeningHead": head = node
		node.owner = figure
	var pcm := FileAccess.get_file_as_bytes(source.get_basename()+".pcm")
	if pcm.is_empty():
		figure.free()
		quit(ERR_FILE_CANT_READ)
		return
	var voice := AudioStreamWAV.new()
	voice.format = AudioStreamWAV.FORMAT_16_BITS
	voice.mix_rate = 22050
	voice.data = pcm
	var call := AudioStreamPlayer3D.new()
	call.name = "Bleat"
	call.stream = voice
	call.volume_db = -15.
	call.unit_size = 4.
	call.max_distance = 19.
	head.add_child(call)
	call.position = Vector3(0.,-.01,.34)
	call.owner = figure
	var scene := PackedScene.new()
	var error := scene.pack(figure)
	if error == OK:
		error = ResourceSaver.save(scene, OUTPUT, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if error != OK: push_error("The native fold ewe could not be written: " + error_string(error))
	figure.free()
	quit(error)
