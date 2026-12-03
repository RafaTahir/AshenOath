extends RefCounted

const Layout = preload("res://scripts/hud_layout_policy.gd")
const MARKERS := {"toe": "RookBootToeMend", "heel": "RookBootHeelMend"}

static func bind_pages(topic: Dictionary, game: Node) -> void:
	for page: Dictionary in topic.get("pages", []):
		var detail := str(page.get("beat", ""))
		if MARKERS.has(detail):
			page.dialogue_insert = _frame_boot.bind(weakref(game), detail)

static func _frame_boot(rig: Node, actor: Node3D, game_ref: WeakRef, detail: String) -> Dictionary:
	var game := game_ref.get_ref() as Node
	if game == null or game.current_zone_id != "greyfen" or actor.get("interaction_id") != "rook": return {}
	var mark := actor.find_child(MARKERS[detail], true, false) as Node3D
	var driver := actor.find_child("CharacterAnimationDriver", true, false)
	if not is_instance_valid(mark) or not mark.is_visible_in_tree() or driver == null or not driver.is_valid(): return {}
	var policy: Dictionary = game.hud.state._layout_policy
	if policy.is_empty(): return {}
	var size: Vector2 = policy.canvas_size
	var safe: Rect2 = policy.safe_rect
	var panel: Rect2 = Layout.dialogue_layout(policy, false, 1, 4).frame
	var room := panel.position.y - safe.position.y
	if size.x < 1.0 or size.y < 1.0 or room < .14 * size.y: return {}
	var point := mark.global_position
	var front: Vector3 = driver.get_visible_forward().slide(Vector3.UP).normalized()
	var outside := mark.global_basis.z.slide(Vector3.UP).normalized()
	var side := (point - actor.global_position).slide(Vector3.UP).slide(front).normalized()
	if side.is_zero_approx() or front.is_zero_approx(): return {}
	var player_feet := Vector2(game.player.global_position.x, game.player.global_position.z)
	var distance := .62 * maxf(1., .84 * size.y / size.x)
	var screen_y := (safe.position.y + room * .5) / size.y
	# Look at the toe from the front quarter and the heel from the outside
	# rear. The lens sits above both boots even on Greyfen's sloped lane.
	var lengthwise := front if detail == "toe" else -front
	for angle: float in [.65, .30, 1.05]:
		var eye := point + (side + lengthwise * angle + outside * .48).normalized() * distance
		eye.y = maxf(point.y + .44, game.player.global_position.y + .57)
		var nearest := Geometry2D.get_closest_point_to_segment(player_feet, Vector2(point.x, point.z), Vector2(eye.x, eye.z))
		if nearest.distance_squared_to(player_feet) < .09: continue
		var view := (point - eye).normalized()
		var up := view.cross(Vector3.UP).normalized().cross(view)
		var aim := point - up * (1.0 - 2.0 * screen_y) * point.distance_to(eye) * tan(deg_to_rad(20.0))
		# The panel can put the optical axis beneath the road. Cast from
		# above the leather so the terrain remains outside the camera probe.
		var placed: Vector3 = rig._collide_camera(point + Vector3.UP * .15, eye)
		if placed.distance_squared_to(eye) < .004:
			return {"eye": placed, "look": aim, "fov": 40.0, "subject_id": mark.get_instance_id()}
	return {}
