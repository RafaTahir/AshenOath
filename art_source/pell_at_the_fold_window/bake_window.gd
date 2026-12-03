extends "res://pallet_materials.gd"

func _initialize() -> void:
	var skin := _mesh(_read("Window"), {})
	skin.mesh.resource_name = "Pell at the kitchen glass"
	var marks := _read("Marks")
	for key: String in ["eyes","sheet","left_pad","right_pad"]:
		skin.mesh.set_meta(key,_v(marks[key]))
	skin.mesh.set_meta("roll",float(marks.roll))
	var result := ResourceSaver.save(skin.mesh,OS.get_cmdline_user_args()[0],ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	skin.free()
	if result==OK: print("Baked Pell at the kitchen glass. Eye and paper marks: ",marks.eyes," / ",marks.sheet)
	else: push_error(error_string(result))
	quit(result)
