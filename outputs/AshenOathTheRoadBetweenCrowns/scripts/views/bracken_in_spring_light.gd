extends RefCounted

const Plates = preload("res://scripts/views/brackens_spring_plates.gd")
const Jaw = preload("res://scripts/views/bracken_jaw_hollow.gd")
const Frame = preload("res://scripts/views/dialogue_detail_frame.gd")

static func bind_greeting(game: Node, area: Node3D, conversation: Dictionary) -> void:
	var bracken := game.zone_root.get_node_or_null("Bracken") as Node3D
	if not is_instance_valid(bracken) or bracken.interaction != area or not bracken.spring_coat: return
	for page: Dictionary in conversation.get("pages", []):
		if page.get("scene_id") == "bracken_rescue" and page.get("beat") == "greeting":
			page["speaker_actor_id"] = area.get_instance_id()
			page["dialogue_insert"] = _compose.bind(weakref(game), weakref(bracken))
			return

static func _compose(camera: Node, area: Node3D, host: WeakRef, companion: WeakRef) -> Dictionary:
	var game := host.get_ref() as Node
	var bracken := companion.get_ref() as Node3D
	if not is_instance_valid(game) or not is_instance_valid(bracken) or not bracken.spring_coat or bracken.interaction != area: return {}
	if bracken.get_parent() != game.zone_root or not bracken.is_visible_in_tree() or bracken.placement_pending: return {}
	var scale_edge := Plates.marker(bracken.visual) as Marker3D
	if not is_instance_valid(scale_edge): return {}
	var point := scale_edge.global_position
	var cheek := Jaw.marker(bracken) as Node3D
	var span := .3
	if is_instance_valid(cheek):
		span = point.distance_to(cheek.global_position)
		point = point.lerp(cheek.global_position, .40)
	var side := scale_edge.global_basis.z.slide(Vector3.UP).normalized()
	if side.is_zero_approx(): side = bracken.global_basis.x.normalized()
	var view := (side - bracken.global_basis.z.normalized()*.25 + Vector3.UP*.58).normalized()
	var avoid := {}
	avoid[game.player] = .23
	return Frame.compose(game, camera, point, view, Vector2(span*.63+.09, span*.34+.10),
		.7, "bracken_spring_%d" % bracken.get_instance_id(), avoid)
