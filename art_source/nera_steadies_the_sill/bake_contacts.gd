extends SceneTree

func _initialize() -> void:
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://poses.json"))
	var asset := Resource.new()
	asset.resource_name = "Tor's square and Nera's two grips on the sill"
	for name_of_pose: String in raw:
		var hand: Dictionary = raw[name_of_pose]
		var result := {"rest_basis":Basis(v3(hand.basis[0]),v3(hand.basis[1]),v3(hand.basis[2])),"wrist":v3(hand.seat),"turns":{},"contacts":{}}
		for joint: String in hand.turns:
			var rv := v3(hand.turns[joint])
			result.turns[StringName(joint)] = Quaternion(rv.normalized(),rv.length()) if rv.length_squared() > 1.e-12 else Quaternion.IDENTITY
		for digit: String in hand.contacts:
			result.contacts[StringName(digit)] = v3(hand.contacts[digit])
		asset.set_meta(StringName(name_of_pose),result)
	var err := ResourceSaver.save(asset,OS.get_cmdline_user_args()[0],ResourceSaver.FLAG_COMPRESS)
	quit(err)

func v3(values: Array) -> Vector3:
	return Vector3(values[0],values[1],values[2])
