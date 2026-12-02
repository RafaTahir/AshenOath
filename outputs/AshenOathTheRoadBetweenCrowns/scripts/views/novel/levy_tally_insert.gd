extends RefCounted

var bracelets := Vector3.ZERO
var opening := Vector3.ZERO

static func passage() -> Dictionary:
	var view := new()
	var count := {"site_arrangement":view, "subject":"node:LevyBraceletRow", "framing":"insert",
		"axis":Vector3(0.30, 0, 1.0), "distance":0.91, "seconds":2.2, "caption":"Three bracelets on the table."}
	var shoe := {"site_arrangement":view, "subject":"node:LevyShoeOpening", "framing":"insert",
		"axis":Vector3(0.18, 0, 1.0), "distance":0.51, "seconds":2.7, "caption":"Beside them, one small, empty shoe."}
	return {"shots":[count, shoe]}

func bind_site(game: Node, site: Node3D, _shot: Dictionary) -> bool:
	if game.current_zone_id != "bandit_road" or site.get("interaction_id") != "novel_levy_inventory_1": return false
	var effects := site.get_node_or_null("Workpiece/Effects") as Node3D
	if effects == null or not effects.is_visible_in_tree(): return false
	var center := Vector3.ZERO
	for index in range(1, 4):
		var bracelet := effects.get_node_or_null("Bracelet%d" % index) as MeshInstance3D
		if bracelet == null or bracelet.mesh == null or not bracelet.is_visible_in_tree(): return false
		center += bracelet.global_transform * bracelet.mesh.get_aabb().get_center()
	var shoe := effects.get_node_or_null("SmallShoe") as Node3D
	if shoe == null or not shoe.is_visible_in_tree(): return false
	var parts := shoe.find_children("*", "MeshInstance3D", true, false)
	if shoe is MeshInstance3D: parts.append(shoe)
	if not parts.any(func(part: Node) -> bool:
		var mesh := part as MeshInstance3D
		return mesh != null and mesh.mesh != null and mesh.is_visible_in_tree()
	): return false
	bracelets = center / 3.0
	# The shoe pivot is at its sole. Keep its collar above the center of the
	# frame so that the viewer looks into the empty upper from the open edge.
	opening = shoe.global_position + Vector3.UP * 0.055
	return true

func dress(stage: Node3D) -> void:
	_mark(stage, "LevyBraceletRow", bracelets)
	_mark(stage, "LevyShoeOpening", opening)

func _mark(stage: Node3D, id: String, at: Vector3) -> void:
	var mark := Marker3D.new()
	mark.name = id
	stage.add_child(mark)
	mark.global_position = at
