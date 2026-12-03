extends SceneTree

const FINISH := {
	"skin":["#f2dfcf","skin",.76], "eyes":["#d8d3bd","eyes",.44], "brows":["#3c3029","",.90],
	"nail":["#b38978","",.72],
	"shift":["#52656d","cloth",.94], "sleeves":["#ab9e83","cloth",.93],
	"turnback":["#a39981","weave",.96], "boots":["#514331","cloth",.8],
	"skirt":["#795d4d","weave",.96], "skirt_edge":["#655449","weave",.96],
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
	var free: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://CheckingNail.json"))
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Siv at the blocked Greyfen gate"
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	mesh.add_blend_shape("CheckingNail")
	for key: String in waiting:
		var part: Dictionary = waiting[key]
		var rest := _xyz(part.p)
		var base_n := _xyz(part.n)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = rest
		arrays[Mesh.ARRAY_NORMAL] = base_n
		var uv := PackedVector2Array()
		for i in range(0,part.uv.size(),2): uv.append(Vector2(part.uv[i],part.uv[i+1]))
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(part.i)
		var moved := _xyz(free[key].p)
		var shifted := _xyz(free[key].n)
		for i in moved.size():
			moved[i] -= rest[i]
			shifted[i] -= base_n[i]
		var morph := []
		morph.resize(Mesh.ARRAY_MAX)
		morph[Mesh.ARRAY_VERTEX] = moved
		morph[Mesh.ARRAY_NORMAL] = shifted
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [morph])
		var s := mesh.get_surface_count()-1
		mesh.surface_set_name(s,key)
		mesh.surface_set_material(s,_material(key))
	var result := ResourceSaver.save(mesh,OS.get_cmdline_user_args()[0],
			ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if result != OK: push_error(error_string(result))
	quit(result)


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
	return material
