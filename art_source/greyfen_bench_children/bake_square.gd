extends SceneTree

const FINISH := {
	"OlderSkin":["older","#fff5ec",.79], "YoungerSkin":["younger","#fff3e7",.80],
	"UmberEyes":["eyes","#ece0c7",.39], "HazelEyes":["eyes","#e0ddbc",.38],
	"BlackLocks":["","#352c28",.86], "WarmLocks":["","#4e3b31",.88],
	"FlaxHair":["","#957653",.90], "RustCap":["wool","#9a6148",.95],
	"CapWelt":["wool","#835a49",.96], "CapSeam":["linen","#a9785b",.96],
	"SlateJerkin":["seams","#637783",.94], "JerkinEdge":["linen","#526774",.94],
	"LichenLinen":["linen","#c3b49b",.96], "LinenEdge":["linen","#b1a48e",.97],
	"ClayHose":["seams","#796b59",.96], "ChestnutLeather":["seams","#69503e",.82],
	"OatShirt":["linen","#c8b68f",.96], "OatCuffs":["linen","#ac9d82",.95],
	"OatThread":["linen","#a49274",.95], "RedKerchief":["wool","#965d50",.95],
	"KerchiefEdge":["linen","#b38672",.95], "UmberHose":["seams","#65584c",.95],
	"ScuffedBoots":["seams","#6e5643",.86], "TornCrumb":["bread","#d7b47b",.97],
	"BakedCrust":["bread","#99673c",.95],
}
var textures := {}
var materials := {}

func _initialize() -> void:
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Two children bargaining under the square bench"
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	mesh.add_blend_shape("Bargaining")
	mesh.add_blend_shape("Following")
	var base := _read("Waiting")
	var offer := _read("Bargaining")
	var follow := _read("Following")
	for key: String in base:
		_surface(mesh, key, base[key], [offer[key], follow[key]])
	var marks := _read("marks")
	var points := {}
	for frame: String in marks:
		points[frame] = {}
		for key: String in marks[frame]:
			var v: Array = marks[frame][key]
			points[frame][key] = Vector3(v[0], v[1], v[2])
	mesh.set_meta("bench_children_contacts", points)
	var crumb := ArrayMesh.new()
	crumb.resource_name = "A torn corner of bread in the open palm"
	var bread := _read("crumb")
	for key: String in bread: _surface(crumb, key, bread[key], [])
	mesh.set_meta("bread_crumb", crumb)
	var destination := OS.get_cmdline_user_args()[0]
	var error := ResourceSaver.save(mesh, destination, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if error == OK: print("Baked ", destination, " bounds ", mesh.get_aabb(), " contacts ", points)
	else: push_error(error_string(error))
	quit(error)

func _read(id: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://" + id + ".json"))

func _vectors(data: Array) -> PackedVector3Array:
	var result := PackedVector3Array()
	result.resize(data.size()/3)
	for i in result.size():
		result[i] = Vector3(data[i*3], data[i*3+1], data[i*3+2])
	return result

func _surface(mesh: ArrayMesh, key: String, data: Dictionary, alternatives: Array) -> void:
	var base := _vectors(data.p)
	var normals := _vectors(data.n)
	var uv := PackedVector2Array()
	uv.resize(data.uv.size()/2)
	for i in uv.size(): uv[i] = Vector2(data.uv[i*2], data.uv[i*2+1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = base
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(data.i)
	arrays[Mesh.ARRAY_TEX_UV] = uv
	var shapes := []
	for other: Dictionary in alternatives:
		var p := _vectors(other.p)
		var n := _vectors(other.n)
		for i in p.size():
			p[i] -= base[i]
			n[i] -= normals[i]
		var shape := []
		shape.resize(Mesh.ARRAY_MAX)
		shape[Mesh.ARRAY_VERTEX] = p
		shape[Mesh.ARRAY_NORMAL] = n
		shapes.append(shape)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes)
	var idx := mesh.get_surface_count()-1
	mesh.surface_set_name(idx,key)
	mesh.surface_set_material(idx,_material(key.get_file()))

func _material(key: String) -> StandardMaterial3D:
	if materials.has(key): return materials[key]
	var row: Array = FINISH[key]
	var paint := StandardMaterial3D.new()
	paint.resource_name = key
	paint.albedo_color = Color(row[1])
	paint.roughness = row[2]
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	if not str(row[0]).is_empty():
		var id: String = row[0]
		if not textures.has(id):
			var image := Image.load_from_file("res://" + id + ".png")
			image.generate_mipmaps()
			var texture := PortableCompressedTexture2D.new()
			texture.set_keep_compressed_buffer(true)
			texture.create_from_image(image, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY, false, .90)
			textures[id] = texture
		paint.albedo_texture = textures[id]
	materials[key] = paint
	return paint
