extends "res://pell_art.gd"

func _initialize() -> void:
	var pallet := Node3D.new()
	pallet.name = "PellAtMiras"
	var child := _mesh(_read("Rest"), _read("Inhale"))
	child.name = "Pell"
	(child.mesh as ArrayMesh).set_blend_shape_name(0,"ShallowBreath")
	pallet.add_child(child)
	child.owner = pallet
	var linen := _mesh(_read("Linen"),{})
	linen.name = "PalletAndPillow"
	pallet.add_child(linen)
	linen.owner = pallet
	var focus := Marker3D.new()
	focus.name = "FaceAndFist"
	focus.position = _v(_read("Focus").at)
	pallet.add_child(focus)
	focus.owner = pallet
	var packed := PackedScene.new()
	var result := packed.pack(pallet)
	if result == OK:
		result = ResourceSaver.save(packed,OS.get_cmdline_user_args()[0],ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	pallet.free()
	if result == OK: print("Built ",OS.get_cmdline_user_args()[0])
	else: push_error(error_string(result))
	quit(result)
