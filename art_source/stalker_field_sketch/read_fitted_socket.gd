extends SceneTree
## Offline source interchange, in the fitted M02 Body_lod0 mesh's bind space.
## No skeleton, stage, or camera is instanced for the drawing.
const FITTED_SOCKET := "res://assets/characters/wychwood_hunters/m02_closed_eye.res"


func _initialize() -> void:
	var mesh := load(FITTED_SOCKET) as ArrayMesh
	var args := OS.get_cmdline_user_args()
	if mesh == null or args.size() != 1:
		push_error("This source drawing needs the native M02 closed-eye fit and an interchange destination.")
		quit(1)
		return
	var surfaces: Array[Dictionary] = []
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var positions: Array = []
		var directions: Array = []
		var shades: Array = []
		for i in points.size():
			var p := points[i]
			positions.append([p.x, p.y, p.z])
			var n := normals[i]
			directions.append([n.x, n.y, n.z])
			if arrays[Mesh.ARRAY_COLOR] != null:
				var c: Color = arrays[Mesh.ARRAY_COLOR][i]
				shades.append([c.r, c.g, c.b, c.a])
		var indices := PackedInt32Array()
		if arrays[Mesh.ARRAY_INDEX] != null:
			indices = arrays[Mesh.ARRAY_INDEX]
		if indices.is_empty():
			indices = PackedInt32Array(range(points.size()))
		var mat := mesh.surface_get_material(surface)
		surfaces.append({"points": positions, "normals": directions, "colors": shades,
			"indices": Array(indices), "material": mat.resource_name if mat else "",
			"name": mesh.surface_get_name(surface)})
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	if file == null:
		push_error(error_string(FileAccess.get_open_error()))
		quit(1)
		return
	file.store_string(JSON.stringify(surfaces))
	file.close()
	quit()
