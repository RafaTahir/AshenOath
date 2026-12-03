extends RefCounted

const FIGURE := "res://assets/narrative_props/greyfen/siv_water_pails.tscn"
const MARK := Vector3(1.05, 0, -1.36)


static func project(cart: Node3D, waiting: bool, checking_nail: bool) -> void:
	var siv := cart.get_node_or_null("SivWithWaterPails") as MeshInstance3D
	if not waiting and not checking_nail:
		if siv != null: siv.hide()
		return
	if siv == null:
		if not ResourceLoader.exists(FIGURE, "PackedScene"): return
		var figure := load(FIGURE) as PackedScene
		if figure == null: return
		siv = figure.instantiate() as MeshInstance3D
		if siv == null: return
		siv.position = MARK
		siv.rotation.y = deg_to_rad(-37.0)
		cart.add_child(siv)
	siv.set_blend_shape_value(0, 1.0 if checking_nail else 0.0)
	siv.show()
