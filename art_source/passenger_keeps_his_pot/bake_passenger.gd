extends SceneTree

const COAT := {
	"skin":["#efdfd1","skin",.77], "eyes":["#f1e3cb","eyes",.39],
	"brow":["#7e7466","",.91], "fold_shadow":["#d5c1b2","skin",.91],
	"hair_under":["#817f73","",.88], "gray":["#a5a298","",.85],
	"silver":["#c0bfb1","",.81], "slate":["#74766d","",.90],
	"coat":["#65675a","road",.92], "coat_sleeves":["#66685c","road",.94],
	"coat_fall":["#676a5d","weave",.94], "turned_collar":["#7d7662","weave",.94],
	"undersleeve":["#958a79","weave",.97], "wrist_band":["#897d68","weave",.96],
	"bound_hem":["#56574b","weave",.93], "hem_stitch":["#a59a83","",.91],
	"breeches":["#665749","road",.92], "boots":["#54483b","road",.77]
}
var textures: Dictionary = {}

func _initialize() -> void:
	var rest := _read("Rest")
	var gathers := [_read("DrawClose"), _read("LookUp")]
	var mesh := ArrayMesh.new()
	mesh.resource_name = "The passenger who keeps the little pot"
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_blend_shape(&"DrawClose")
	mesh.add_blend_shape(&"LookUp")
	var triangle_count := 0
	for label: String in rest:
		var part: Dictionary = rest[label]
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _xyz(part.p)
		arrays[Mesh.ARRAY_NORMAL] = _xyz(part.n)
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(part.i)
		var uvs := PackedVector2Array()
		for n in range(0,part.uv.size(),2): uvs.append(Vector2(part.uv[n],part.uv[n+1]))
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		var targets: Array[Array] = []
		for pose: Dictionary in gathers:
			var target: Array = []
			target.resize(Mesh.ARRAY_MAX)
			target[Mesh.ARRAY_VERTEX] = _xyz(pose[label].p)
			target[Mesh.ARRAY_NORMAL] = _xyz(pose[label].n)
			targets.append(target)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, targets)
		var i := mesh.get_surface_count()-1
		mesh.surface_set_name(i,label)
		mesh.surface_set_material(i,_finish(label))
		triangle_count += int(part.i.size()/3)
	var marks := _read("marks")
	for key: String in marks:
		var a: Array = marks[key]
		mesh.set_meta(key,Vector3(a[0],a[1],a[2]))
	mesh.set_meta("contact_description","The right middle pad hooks below the hanging left-side bail. The left index rests across the raised lid strap. The vessel base meets the left and right folds of his own coat.")
	mesh.set_meta("pot_scale",.56)
	var error := ResourceSaver.save(mesh,OS.get_cmdline_user_args()[0],ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Native seated passenger, ",triangle_count," triangles and ",mesh.get_surface_count()," surfaces: ",error_string(error))
	quit(error)

func _read(label: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://"+label+".json"))

func _xyz(a: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(a.size()/3)
	for i in out.size(): out[i] = Vector3(a[i*3],a[i*3+1],a[i*3+2])
	return out

func _finish(key: String) -> StandardMaterial3D:
	var spec: Array = COAT[key]
	var material := StandardMaterial3D.new()
	material.resource_name = "Passenger · "+key
	material.albedo_color = Color(spec[0])
	material.roughness = spec[2]
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var id: String = spec[1]
	if not id.is_empty():
		if not textures.has(id):
			var image := Image.load_from_file("res://"+id+".png")
			image.generate_mipmaps()
			var tex := PortableCompressedTexture2D.new()
			tex.set_keep_compressed_buffer(true)
			tex.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY,false,.86)
			textures[id] = tex
		material.albedo_texture = textures[id]
	return material
