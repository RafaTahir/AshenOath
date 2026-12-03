extends SceneTree

const FINISH := {
	"Skin":["#f6e4d7","skin",.78], "Eyes":["#e5ded0","eyes",.47],
	"Brows":["#544137","",.90], "Hair":["#554033","",.85], "HairShade":["#694e3b","",.87],
	"Shift":["#d0c4a6","weave",.94], "LinenFacing":["#b7ab94","weave",.92],
	"Coverlet":["#637879","weave",.96], "Selvedge":["#959883","weave",.96],
	"Pillow":["#c9bb9c","weave",.95], "Pallet":["#938571","weave",.96],
}
var materials := {}
var textures := {}

func _initialize() -> void:
	var root := Node3D.new()
	root.name = "PellsKitchenPallet"
	var figure := _mesh(_read("Looking"), _read("Keeping"))
	figure.name = "Pell"
	root.add_child(figure)
	figure.owner = root
	var pillows := _mesh(_read("Bedding"), {})
	pillows.name = "PalletAndPillows"
	root.add_child(pillows)
	pillows.owner = root
	var hand := _read("Marks")
	for key: String in hand:
		var marker := Marker3D.new()
		marker.name = "Paper" + key
		var axes: Array = hand[key].axes
		marker.transform = Transform3D(Basis(_v(axes[0]),_v(axes[1]),_v(axes[2])),_v(hand[key].position))
		root.add_child(marker)
		marker.owner = root
	var scene := PackedScene.new()
	var result := scene.pack(root)
	if result == OK:
		result = ResourceSaver.save(scene,OS.get_cmdline_user_args()[0],ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	root.free()
	if result == OK: print("Built ", OS.get_cmdline_user_args()[0])
	else: push_error(error_string(result))
	quit(result)

func _read(id: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://" + id + ".json"))

func _v(a: Array) -> Vector3:
	return Vector3(a[0],a[1],a[2])

func _xyz(a: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(0,a.size(),3): out.append(Vector3(a[i],a[i+1],a[i+2]))
	return out

func _mesh(source: Dictionary, moved: Dictionary) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	if not moved.is_empty():
		mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
		mesh.add_blend_shape("KeepTheBill")
	for key: String in source:
		var part: Dictionary = source[key]
		var points := _xyz(part.p)
		var normals := _xyz(part.n)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(part.i)
		var uv := PackedVector2Array()
		for i in range(0,part.uv.size(),2): uv.append(Vector2(part.uv[i],part.uv[i+1]))
		arrays[Mesh.ARRAY_TEX_UV] = uv
		var shapes: Array[Array] = []
		if not moved.is_empty():
			var displaced := _xyz(moved[key].p)
			var changed := _xyz(moved[key].n)
			for i in displaced.size():
				displaced[i] -= points[i]
				changed[i] -= normals[i]
			var pose := []
			pose.resize(Mesh.ARRAY_MAX)
			pose[Mesh.ARRAY_VERTEX] = displaced
			pose[Mesh.ARRAY_NORMAL] = changed
			shapes.append(pose)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,shapes)
		var idx := mesh.get_surface_count()-1
		mesh.surface_set_name(idx,key)
		mesh.surface_set_material(idx,_material(key))
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	return visual

func _material(key: String) -> StandardMaterial3D:
	if materials.has(key): return materials[key]
	var row: Array = FINISH[key]
	var material := StandardMaterial3D.new()
	material.resource_name = "Pell · " + key
	material.albedo_color = Color(row[0])
	material.roughness = float(row[2])
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var name_: String = row[1]
	if not name_.is_empty():
		if not textures.has(name_):
			var image := Image.load_from_file("res://" + name_ + ".png")
			image.generate_mipmaps()
			var texture := PortableCompressedTexture2D.new()
			texture.set_keep_compressed_buffer(true)
			texture.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY,false,.84)
			textures[name_] = texture
		material.albedo_texture = textures[name_]
	materials[key] = material
	return material
