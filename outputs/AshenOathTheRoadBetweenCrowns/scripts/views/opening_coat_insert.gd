extends RefCounted

const Layout = preload("res://scripts/hud_layout_policy.gd")
const LENS_DEGREES := 40.0

static func bind_pages(content: Dictionary, game: Node, coat: Node3D, cuff: Node3D, button: MeshInstance3D) -> void:
	if not is_instance_valid(coat) or not is_instance_valid(cuff) or not is_instance_valid(button): return
	var insert := _compose.bind(weakref(game), weakref(coat), weakref(cuff), weakref(button))
	# A first meeting can prepend an introduction, so use the recorded line
	# identity. Anwen's answer already has its own authored close shot.
	for page: Dictionary in content.get("pages", []):
		if page.get("line_id", "") in ["opening_care_coat.red_stitches", "opening_care_coat.mending_question"]:
			page["dialogue_insert"] = insert

static func _compose(rig: Node, actor: Node3D, game_ref: WeakRef, coat_ref: WeakRef, cuff_ref: WeakRef, button_ref: WeakRef) -> Dictionary:
	var game := game_ref.get_ref() as Node
	var coat := coat_ref.get_ref() as Node3D
	var cuff := cuff_ref.get_ref() as Node3D
	var button := button_ref.get_ref() as MeshInstance3D
	if game == null or game.current_zone_id != "greyfen" or not is_instance_valid(game.zone_root) or not is_instance_valid(game.hud): return {}
	if not is_instance_valid(coat) or not coat.is_visible_in_tree() or not game.zone_root.is_ancestor_of(coat): return {}
	if not is_instance_valid(actor) or not actor.is_visible_in_tree() or not game.zone_root.is_ancestor_of(actor): return {}
	if not is_instance_valid(cuff) or not cuff.is_visible_in_tree() or not _visible_mesh(button) or not coat.is_ancestor_of(cuff) or not coat.is_ancestor_of(button): return {}
	if not _visible_mesh(coat.get_node_or_null("../CoatBench") as MeshInstance3D) or not _visible_mesh(coat.get_node_or_null("../ShelteredShelf") as MeshInstance3D): return {}
	var policy: Dictionary = game.hud.state._layout_policy
	if policy.is_empty(): return {}
	var canvas: Vector2 = policy.canvas_size
	if canvas.x <= 0.0 or canvas.y <= 0.0: return {}
	# Reserve the taller narration page for both lines, so the question can
	# keep the same shot. A nearly full-screen reader retains ordinary dialogue.
	var panel: Rect2 = Layout.dialogue_layout(policy, false, 1, 4).frame
	var safe: Rect2 = policy.safe_rect
	var opening := panel.position.y - safe.position.y
	if opening < canvas.y * 0.14: return {}
	var screen_y := (safe.position.y + opening * 0.5) / canvas.y
	var aspect := canvas.x / canvas.y
	var distance_scale := maxf(1.0, 0.80 / aspect)
	var point := cuff.global_position.lerp(button.global_position, 0.40)
	var frame := coat.global_basis.orthonormalized()
	for offset: Vector3 in [Vector3(-0.17, 0.29, 0.53), Vector3(-0.41, 0.28, 0.43), Vector3(0.38, 0.28, 0.45)]:
		# Work from the open edge below the shelf. If a participant stands
		# across this angle, try another open edge without moving either body.
		var eye := point + frame * offset * distance_scale
		if _in_view(game.player, point, eye) or _in_view(actor, point, eye): continue
		var forward := (point - eye).normalized()
		var up := forward.cross(Vector3.UP).normalized().cross(forward)
		var half_height := point.distance_to(eye) * tan(deg_to_rad(LENS_DEGREES * 0.5))
		var look := point - up * (1.0 - 2.0 * screen_y) * half_height
		var placed: Vector3 = rig._collide_camera(look, eye)
		if placed.distance_squared_to(eye) > 0.005: continue
		return {"eye":placed, "look":look, "fov":LENS_DEGREES, "subject_id":coat.get_instance_id()}
	return {}

static func _visible_mesh(part: MeshInstance3D) -> bool:
	return is_instance_valid(part) and part.is_visible_in_tree() and part.mesh != null and not part.is_queued_for_deletion()

static func _in_view(person: Node3D, point: Vector3, eye: Vector3) -> bool:
	if not is_instance_valid(person): return false
	var at := Vector2(person.global_position.x, person.global_position.z)
	var near := Geometry2D.get_closest_point_to_segment(at, Vector2(point.x, point.z), Vector2(eye.x, eye.z))
	return at.distance_squared_to(near) < 0.12
