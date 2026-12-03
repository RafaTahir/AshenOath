extends SceneTree

const FINISH := {
	"skin":["#f2dfcf","skin",.76], "eyes":["#d8d3bd","eyes",.44], "brows":["#3c3029","",.90],
	"nail":["#b38978","",.72], "nail_edge":["#dfc5ac","",.59],
	"shift":["#52656d","cloth",.94], "sleeves":["#ab9e83","cloth",.93],
	"turnback":["#a39981","weave",.96], "boots":["#514331","cloth",.8],
	"skirt":["#795d4d","pail_wool",.96], "skirt_edge":["#655449","weave",.96],
	"waist":["#584b3b","cloth",.90], "waist_edge":["#7f704e","",.92],
	"hair":["#392e29","",.85], "hair_warm":["#534036","",.86],
	"ash_stave":["#947c58","staves",.90], "oak_stave":["#796648","staves",.90],
	"pale_stave":["#a48a65","staves",.86], "iron":["#514d45","",.75],
	"bail":["#696358","",.63], "grip":["#8b744e","staves",.77],
	"water":["#596c66","",.25], "meniscus":["#78908a","",.32],
}
var textures := {}

func _initialize() -> void:
	var waiting: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://Waiting.json"))
	var shape_names := ["CheckingNail", "TurnNailToLight", "RegardRook", "SetPailsDown", "ReleaseBails"]
	var poses: Array[Dictionary] = []
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Siv at the blocked Greyfen gate"
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	for title: String in shape_names:
		var pose: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://" + title + ".json"))
		poses.append(pose)
		mesh.add_blend_shape(title)
	for key: String in waiting:
		var part: Dictionary = waiting[key]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _xyz(part.p)
		arrays[Mesh.ARRAY_NORMAL] = _xyz(part.n)
		var uv := PackedVector2Array()
		for i in range(0, part.uv.size(), 2):
			uv.append(Vector2(part.uv[i], part.uv[i+1]))
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(part.i)
		var shapes: Array[Array] = []
		for index in poses.size():
			var origin: Dictionary = poses[0][key] if index == 1 or index == 2 else part
			shapes.append(_relative_pose(poses[index][key], origin))
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes)
		var surface := mesh.get_surface_count()-1
		mesh.surface_set_name(surface, key)
		mesh.surface_set_material(surface, _material(key))
	var raw_marks: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://SivPoseMarks.json"))
	var pose_marks := {}
	for pose_name: String in raw_marks:
		var marks := {}
		for mark_name: String in raw_marks[pose_name]:
			var value: Array = raw_marks[pose_name][mark_name]
			marks[mark_name] = Vector3(value[0], value[1], value[2])
		pose_marks[pose_name] = marks
	mesh.set_meta("siv_gate_poses", pose_marks)
	var result := ResourceSaver.save(mesh, OS.get_cmdline_user_args()[0],
			ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if result != OK:
		push_error(error_string(result))
	else:
		for pose_name: String in pose_marks:
			print(pose_name, " ", pose_marks[pose_name])
	quit(result)


func _relative_pose(target: Dictionary, origin: Dictionary) -> Array:
	var positions := _xyz(target.p)
	var normals := _xyz(target.n)
	var rest := _xyz(origin.p)
	var base_normals := _xyz(origin.n)
	for index in positions.size():
		positions[index] -= rest[index]
		normals[index] -= base_normals[index]
	var shape := []
	shape.resize(Mesh.ARRAY_MAX)
	shape[Mesh.ARRAY_VERTEX] = positions
	shape[Mesh.ARRAY_NORMAL] = normals
	return shape


func _xyz(values: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(0,values.size(),3): out.append(Vector3(values[i],values[i+1],values[i+2]))
	return out


func _material(key: String) -> StandardMaterial3D:
	var row: Array = FINISH[key]
	var material := StandardMaterial3D.new()
	material.resource_name = "Siv — " + key
	material.albedo_color = Color(row[0])
	material.roughness = row[2]
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	if key in ["iron","bail"]:
		material.metallic = 0.44
	var file: String = row[1]
	if file != "":
		if not textures.has(file):
			var image := Image.load_from_file("res://" + file + ".png")
			image.generate_mipmaps()
			var texture := PortableCompressedTexture2D.new()
			texture.set_keep_compressed_buffer(true)
			texture.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY,false,.83)
			textures[file] = texture
		material.albedo_texture = textures[file]
		if key == "skirt":
			material.uv1_scale = Vector3(1.0 / 6.0, 1.0, 1.0)
			material.roughness_texture = material.albedo_texture
			material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_ALPHA
	return material
