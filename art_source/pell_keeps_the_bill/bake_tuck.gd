extends SceneTree

func _initialize() -> void:
	var src: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tuck.json"))
	var out := Resource.new()
	out.resource_name = "Pell slides her own drawing under the ticking"
	var patches := {}
	for surface: String in src.patches:
		var row: Dictionary = src.patches[surface]
		patches[surface] = {"vertices":int(row.vertices), "indices":PackedInt32Array(row.indices),
			"positions":_shorts(row.positions), "normals":_shorts(row.normals)}
	var axes: Array = src.basis
	var basis := Basis(_v(axes[0]),_v(axes[1]),_v(axes[2]))
	out.set_meta("patches",patches)
	out.set_meta("neck",_v(src.neck))
	out.set_meta("poses",PackedStringArray(src.poses))
	out.set_meta("edge",Transform3D(basis,_v(src.edge)))
	out.set_meta("tucked",Transform3D(basis,_v(src.tucked)))
	var path := OS.get_cmdline_user_args()[0]
	var err := ResourceSaver.save(out,path,ResourceSaver.FLAG_COMPRESS)
	if err == OK: print("Cooked ",path," (",FileAccess.get_size(path)," bytes); paper ",src.edge," -> ",src.tucked)
	else: push_error(error_string(err))
	quit(err)

func _v(values: Array) -> Vector3:
	return Vector3(values[0],values[1],values[2])

func _shorts(values: Array) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(values.size()*2)
	for i in values.size(): bytes.encode_s16(i*2,int(values[i]))
	return bytes
