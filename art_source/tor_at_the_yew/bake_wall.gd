extends SceneTree
## Offline native art bake. Geometry, markers and all material maps live in
## the resulting PackedScene; it has no script, Area3D or collision owner.

const FINISH := {
	"stone": ["Greyfen fieldstone", "#faf8f2", "stone", .91, .0],
	"mortar": ["Damp lime and stone meal", "#4f5147", "stone", .97, .0],
	"soil": ["Rain beneath the yew", "#dad7cd", "earth", .90, .0],
	"bark": ["Yew, red heart under ridged bark", "#fbf5ee", "yew", .85, .0],
	"needle": ["Living yew needles", "#385039", "", .66, .0],
	"iron": ["Forged iron and scale", "#585653", "", .69, .64],
	"bearing": ["Worn lip of Tor's wedge", "#86837b", "", .40, .76],
	"polish": ["Chain polish across the bearing", "#a39e90", "", .32, .77],
}
var mats := {}
var textures := {}

func _initialize() -> void:
	var payload: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://model.json"))
	var root := Node3D.new()
	root.name = "YewChainGap"
	var count := 0
	for node_name: String in payload.parts:
		var mesh := ArrayMesh.new()
		mesh.resource_name = node_name
		var surfaces: Dictionary = payload.parts[node_name]
		for id: String in surfaces:
			var data: Dictionary = surfaces[id]
			var geometry := []
			geometry.resize(Mesh.ARRAY_MAX)
			var points := _vectors(data.p)
			geometry[Mesh.ARRAY_VERTEX] = points
			geometry[Mesh.ARRAY_NORMAL] = _vectors(data.n)
			var color := PackedColorArray()
			var uv := PackedVector2Array()
			for i in range(0,data.rgb.size(),3): color.append(Color(data.rgb[i],data.rgb[i+1],data.rgb[i+2]))
			for i in range(0,data.uv.size(),2): uv.append(Vector2(data.uv[i],data.uv[i+1]))
			geometry[Mesh.ARRAY_COLOR] = color
			geometry[Mesh.ARRAY_TEX_UV] = uv
			# Native tangents put the shallow rock relief onto each dressed
			# stone's true face and bedding plane.
			var st := SurfaceTool.new()
			st.create_from_arrays(geometry)
			st.generate_tangents()
			st.index()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,st.commit_to_arrays())
			var slot := mesh.get_surface_count()-1
			mesh.surface_set_name(slot,id)
			mesh.surface_set_material(slot,_finish(id))
			count += points.size()/3
		var item := MeshInstance3D.new()
		item.name = node_name
		item.mesh = mesh
		root.add_child(item)
		item.owner = root
	for id: String in payload.marks:
		var v: Array = payload.marks[id]
		var marker := Marker3D.new()
		marker.name = id
		marker.position = Vector3(v[0],v[1],v[2])
		root.add_child(marker)
		marker.owner = root
	var scene := PackedScene.new()
	var result := scene.pack(root)
	if result == OK:
		result = ResourceSaver.save(scene,OS.get_cmdline_user_args()[0],ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if result == OK: print("Baked yew wall: ",count," triangles; ",payload.parts.keys(),", markers ",payload.marks)
	else: push_error(error_string(result))
	root.free()
	quit(result)

func _vectors(values: Array) -> PackedVector3Array:
	var result := PackedVector3Array()
	for i in range(0,values.size(),3): result.append(Vector3(values[i],values[i+1],values[i+2]))
	return result

func _texture(file: String) -> PortableCompressedTexture2D:
	if textures.has(file): return textures[file]
	var map := Image.load_from_file("res://"+file+".png")
	map.generate_mipmaps(file.ends_with("_normal"))
	var tex := PortableCompressedTexture2D.new()
	tex.set_keep_compressed_buffer(true)
	tex.create_from_image(map,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	tex.resource_name = file
	textures[file] = tex
	return tex

func _finish(id: String) -> StandardMaterial3D:
	if mats.has(id): return mats[id]
	var row: Array = FINISH[id]
	var mat := StandardMaterial3D.new()
	mat.resource_name = row[0]
	mat.albedo_color = Color(row[1])
	mat.roughness = row[3]
	mat.metallic = row[4]
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	if not str(row[2]).is_empty(): mat.albedo_texture = _texture(row[2])
	if id == "stone":
		mat.normal_enabled = true
		mat.normal_texture = _texture("stone_normal")
		mat.normal_scale = .66
	if id == "mortar": mat.albedo_color = Color("#93a08c")
	if id == "needle" or id == "polish": mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mats[id] = mat
	return mat
