extends SceneTree

const PROP := "res://assets_external/environment/props/T_Trim_"
const OUT := "res://assets/narrative_props/greyfen/passengers_chair_and_pot.scn"
const POT_SCALE := .56
var furniture := Node3D.new()
var iron: StandardMaterial3D
var timber: StandardMaterial3D

func _initialize() -> void:
	var book: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	furniture.name = "PassengersChairAndPot"
	timber = _finish("Furniture", false)
	iron = _finish("Metal", true)
	var seat := _piece("Chair", book.Chair)
	var pot := _piece("CookingPot", book.CookingPot)
	# The model with its lid already contains the same pot and both handles.
	# Keep their original relative positions: nobody carries a duplicate bowl.
	pot.scale = Vector3.ONE * POT_SCALE
	var near_grip := Vector3(-.255, .057, .0006)
	var lid := Vector3(.014, .25785, .0005)
	pot.mesh.set_meta("side_grip", near_grip)
	pot.mesh.set_meta("lid_grip", lid)
	_marker(pot, "IronHandle", near_grip)
	_marker(pot, "LidStrap", lid)
	_marker(seat, "Seat", Vector3(0., .4977, 0.))
	var scene := PackedScene.new()
	var err := scene.pack(furniture)
	if err == OK: err = ResourceSaver.save(scene, OUT, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Built passenger’s original chair and lidded iron pot, ", error_string(err))
	furniture.free()
	quit(err)

func _piece(label: String, layers: Array) -> MeshInstance3D:
	var figure := MeshInstance3D.new()
	figure.name = label
	var mesh := ArrayMesh.new()
	for part: Dictionary in layers:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for index in range(0, part.p.size(), 3):
			var j := int(index/3)*2
			surface.set_normal(Vector3(part.n[index], part.n[index+1], part.n[index+2]))
			surface.set_uv(Vector2(part.uv[j], part.uv[j+1]))
			surface.add_vertex(Vector3(part.p[index], part.p[index+1], part.p[index+2]))
		for id: int in part.i: surface.add_index(id)
		surface.generate_tangents()
		surface.commit(mesh)
		var at := mesh.get_surface_count()-1
		mesh.surface_set_material(at, iron if part.metal else timber)
	mesh.resource_name = "Passenger's lidded cooking pot" if label == "CookingPot" else "The chair shared by three passengers"
	figure.mesh = mesh
	furniture.add_child(figure)
	figure.owner = furniture
	return figure

func _marker(parent: Node3D, label: String, point: Vector3) -> void:
	var mark := Marker3D.new()
	mark.name = label
	parent.add_child(mark)
	mark.position = point
	mark.owner = furniture

func _map(path: String, limit: int) -> PortableCompressedTexture2D:
	var texture := Image.load_from_file(ProjectSettings.globalize_path(path))
	var scale_at := minf(1., float(limit)/maxi(texture.get_width(), texture.get_height()))
	texture.resize(maxi(1, roundi(texture.get_width()*scale_at)), maxi(1, roundi(texture.get_height()*scale_at)), Image.INTERPOLATE_LANCZOS)
	texture.generate_mipmaps()
	var portable := PortableCompressedTexture2D.new()
	portable.set_keep_compressed_buffer(true)
	portable.create_from_image(texture, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY, false, .84)
	return portable

func _finish(family: String, is_metal: bool) -> StandardMaterial3D:
	var prefix := PROP + family + "_"
	var material := StandardMaterial3D.new()
	material.resource_name = "The pot’s rubbed iron" if is_metal else "Greyfen chair timber"
	material.albedo_texture = _map(prefix+"BaseColor.png", 640)
	material.normal_enabled = true
	material.normal_texture = _map(prefix+"Normal.png", 448)
	var orm := _map(prefix+"ORM.png", 384)
	material.roughness_texture = orm
	material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	material.metallic = 1.
	material.metallic_texture = orm
	material.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	material.ao_enabled = true
	material.ao_texture = orm
	material.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material
