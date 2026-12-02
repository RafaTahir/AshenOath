extends "res://scripts/views/held_favour.gd"

const CASE_PATH := "res://assets/everyday/seed_case.glb"
var case_scene: Node3D
var lid: MeshInstance3D
var notch: MeshInstance3D

static func on_exchange(service: Node, controller: Node) -> void:
	after_favour(service, controller, "stems", "seed_case", _show_case)

static func _show_case(service: Node, game: Node, actor: Node3D, title: String) -> void:
	var caption := ""
	for object: Dictionary in service.content.get("objects", []):
		if object.get("asset") == "seed_case" and object.get("actor") == "mira" and object.get("zone") == "wychwood":
			caption = str(object.get("text", "")).get_slice(". ", 0).trim_suffix(".") + "."
			break
	if caption.length() < 2: return
	var shot := {"site_arrangement":new(), "subject":"node:MirasEmptySeedCase", "framing":"insert",
		"distance":0.51, "seconds":3.7, "caption":caption}
	Director.play_arrangement(service, game, "mira_seed_case", actor, shot, title)

func bind_site(game: Node, site: Node3D, shot: Dictionary) -> bool:
	if not sample_hand(game, site): return false
	case_scene = load_prop(CASE_PATH)
	if case_scene == null: return false
	for node: Node in case_scene.find_children("*", "MeshInstance3D", true, false):
		var piece := node as MeshInstance3D
		var part_name := str(piece.name).replace("_", " ").to_lower()
		if part_name == "sliding lid": lid = piece
		if part_name == "finger notch": notch = piece
	if not claim_prop(site, case_scene, lid != null and notch != null and lid.mesh != null and notch.mesh != null): return false
	# The case is 11 cm across. Its inside edge touches the hand; the brass
	# thumb notch is on the outside with the lid facing the lens.
	var up := (Vector3.UP + axis * 0.42).normalized()
	var lengthwise := outside.slide(up).normalized()
	var basis := Basis(lengthwise, up, lengthwise.cross(up))
	var center := hand.lerp(knuckle.origin, 0.86) + lengthwise * 0.047 + up * 0.012
	grip = knuckle.affine_inverse() * Transform3D(basis, center)
	shot.axis = axis
	return true

func dress(stage: Node3D) -> void:
	hold(stage, "MirasEmptySeedCase").add_child(case_scene)
	var travel := Vector3.RIGHT * 0.021
	if reduced:
		lid.position += travel
		notch.position += travel
	else:
		var slide := stage.create_tween().set_parallel(true)
		slide.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		for piece: MeshInstance3D in [lid, notch]:
			slide.tween_property(piece, "position", piece.position + travel, 0.90).set_delay(0.44)
