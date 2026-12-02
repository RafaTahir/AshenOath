extends "res://scripts/views/held_favour.gd"

const SLEEVE_PATH := "res://assets/everyday/folded_letter.glb"
var sleeve: Node3D
var margin := Vector3.ZERO

static func on_exchange(service: Node, controller: Node) -> void:
	after_favour(service, controller, "parcel", "folded_letter", _show_sleeve)

static func _show_sleeve(service: Node, game: Node, actor: Node3D, title: String) -> void:
	var shot := {"site_arrangement":new(), "subject":"node:SleeveOutside", "framing":"insert",
		"distance":0.61, "seconds":4.0, "caption":"Nessa offers the plain side of the sleeve. Her fingers stay on the folded edge."}
	Director.play_arrangement(service, game, "nessa_delivery_sleeve", actor, shot, title)

func bind_site(game: Node, site: Node3D, shot: Dictionary) -> bool:
	if not sample_hand(game, site): return false
	sleeve = load_prop(SLEEVE_PATH)
	if sleeve == null: return false
	var paper := false
	var seal := false
	for node: Node in sleeve.find_children("*", "MeshInstance3D", true, false):
		var piece := node as MeshInstance3D
		var part := str(piece.name).replace("_", " ").to_lower()
		if piece.mesh != null:
			if part == "closed folded letter": paper = true
			if part == "unbroken seal": seal = true
	if not claim_prop(site, sleeve, paper and seal): return false
	# The authored paper is 19 by 12 cm. Its seal is on local +Z. Keep that
	# face toward Nessa, with the upper inside corner under her actual fingers.
	var back := -(axis + Vector3.UP * 0.48).normalized()
	var right := Vector3.UP.cross(back).normalized()
	var up := back.cross(right)
	var plane := Basis(right, up, back)
	var pinch := hand.lerp(knuckle.origin, 0.93)
	grip = knuckle.affine_inverse() * Transform3D(plane, pinch)
	margin = Vector3(0.079 if right.dot(outside) >= 0.0 else -0.079, -0.049, -0.004)
	shot.axis = axis
	return true

func dress(stage: Node3D) -> void:
	var fingers := hold(stage, "NessasFoldedEdge")
	var focus := Marker3D.new()
	focus.name = "SleeveOutside"
	fingers.add_child(focus)
	focus.position = margin * 0.77
	var edge := Node3D.new()
	fingers.add_child(edge)
	edge.add_child(sleeve)
	sleeve.position = margin
	if not reduced:
		# Tip the whole closed sleeve forward about the pinched edge. The seal
		# and reverse face stay behind the paper throughout the gesture.
		edge.rotation.x = -0.24
		var settle := stage.create_tween()
		settle.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		settle.tween_property(edge, "rotation:x", 0.0, 0.78).set_delay(0.28)
