extends SceneTree
## Pack Sella's original gate pose and two contacts on the closed wrapping.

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
	var targets: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://targets.json"))
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	for shape: String in ["TouchBinding","TestKnot"]: mesh.add_blend_shape(shape)
	var bounds := AABB()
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
		var poses: Array[Array] = []
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for p in vertices: bounds=bounds.expand(p)
		for shape: String in ["TouchBinding","TestKnot"]:
			var dp := PackedVector3Array()
			var dn := PackedVector3Array()
			dp.resize(vertices.size())
			dn.resize(vertices.size())
			if targets[shape].has(name):
				var to_vertex := _vectors(targets[shape][name].p)
				var to_normal := _vectors(targets[shape][name].n)
				for i in vertices.size():
					dp[i] = to_vertex[i]-vertices[i]
					dn[i] = to_normal[i]-normals[i]
					bounds = bounds.expand(to_vertex[i])
			var delta := []
			delta.resize(Mesh.ARRAY_MAX)
			delta[Mesh.ARRAY_VERTEX]=dp
			delta[Mesh.ARRAY_NORMAL]=dn
			poses.append(delta)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, poses)
		var slot := mesh.get_surface_count() - 1
		mesh.surface_set_name(slot, name)
		mesh.surface_set_material(slot, _material(name))
	mesh.custom_aabb=bounds.grow(.001)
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
