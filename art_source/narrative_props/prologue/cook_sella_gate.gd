extends SceneTree
## Package the one fixed gate pose, without loading any live cast or animations.

const FABRICS := {
	"face": ["#f8e9df", "skin", 0.72],
	"mouth_split": ["#c5aa9b", "skin", 0.91],
	"hands": ["#f5e5d6", "skin", 0.69],
	"brows": ["#392922", "", 0.89],
	"eyes": ["#e3d6c9", "eyes", 0.44],
	"bodice": ["#775746", "cut_cloth", 0.93],
	"sleeves": ["#89715b", "cut_cloth", 0.93],
	"boots": ["#54453a", "cut_cloth", 0.75],
	"skirt": ["#6d584b", "weave", 0.97],
	"hem": ["#604e44", "weave", 0.96],
	"sash": ["#60574b", "weave", 0.95],
	"collar": ["#c8b9a0", "weave", 0.95],
	"cuffs": ["#c0ab90", "weave", 0.92],
	"hair": ["#392c28", "", 0.84],
	"hair_lights": ["#49372e", "", 0.86],
}

var textures := {}

func _initialize() -> void:
	var surfaces: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://figure.json"))
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Sella testing the closed parcel at the wagon"
	for name: String in surfaces:
		var g: Dictionary = surfaces[name]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _vectors(g.p)
		arrays[Mesh.ARRAY_NORMAL] = _vectors(g.n)
		var uv := PackedVector2Array()
		for i in range(0, g.uv.size(), 2):
			uv.append(Vector2(g.uv[i], g.uv[i + 1]))
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(g.i)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var slot := mesh.get_surface_count() - 1
		mesh.surface_set_name(slot, name)
		mesh.surface_set_material(slot, _material(name))
	var result := ResourceSaver.save(mesh, OS.get_cmdline_user_args()[0],
			ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if result == OK:
		print("Built Sella's gate figure.")
	else:
		push_error(error_string(result))
	quit(result)

func _vectors(source: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(0, source.size(), 3):
		out.append(Vector3(source[i], source[i + 1], source[i + 2]))
	return out

func _material(surface: String) -> StandardMaterial3D:
	var spec: Array = FABRICS[surface]
	var mat := StandardMaterial3D.new()
	mat.resource_name = "Sella " + surface
	mat.albedo_color = Color(spec[0])
	mat.roughness = spec[2]
	# Cloth hems, the compact neutral eye and the original hairline source
	# include open-backed sheets. They must keep their actual front geometry.
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var file: String = spec[1]
	if not file.is_empty():
		if not textures.has(file):
			var image := Image.load_from_file("res://" + file + ".png")
			image.generate_mipmaps()
			var tex := PortableCompressedTexture2D.new()
			tex.set_keep_compressed_buffer(true)
			tex.create_from_image(image, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY, false, 0.83)
			tex.resource_name = "Sella " + file
			textures[file] = tex
		mat.albedo_texture = textures[file]
	return mat
