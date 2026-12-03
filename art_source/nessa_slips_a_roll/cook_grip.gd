extends SceneTree
## Offline: use Bera's actual bread crust, then store the rotations in original C11 bind space.
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args[0] == "crust":
		var bread := load("res://roll.res") as ArrayMesh
		var crust: Array = bread.surface_get_arrays(0)
		var vertices: PackedVector3Array = crust[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = crust[Mesh.ARRAY_INDEX]
		var points := []
		for v in vertices:
			points.append([v.x, v.y, v.z])
		var out := FileAccess.open(args[1], FileAccess.WRITE)
		out.store_string(JSON.stringify({"points":points, "triangles":Array(indices)}))
		out.close()
		quit()
		return
	var rows: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[1]))
	var fit := Resource.new()
	fit.resource_name = "Nessa's hand around the extra roll"
	fit.set_meta("bind_center", _vec(rows.center))
	var grip := {}
	for digit: String in rows.fingers:
		var data: Dictionary = rows.fingers[digit]
		var angles: Array[Basis] = []
		for axes: Array in data.turn:
			angles.append(Basis(_vec(axes[0]), _vec(axes[1]), _vec(axes[2])))
		grip[digit] = {"joints":data.joints, "turn":angles}
	fit.set_meta("grip", grip)
	quit(ResourceSaver.save(fit, args[2], ResourceSaver.FLAG_COMPRESS))

func _vec(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])
