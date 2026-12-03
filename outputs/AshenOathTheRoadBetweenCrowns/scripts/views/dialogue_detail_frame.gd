extends RefCounted

const Layout = preload("res://scripts/hud_layout_policy.gd")
const FOV := 35.0

## Keep the named detail in the part of the screen above the dialogue panel.
## Each person in clearance receives a physical radius in metres. If their
## body or the world blocks every angle, retain the ordinary conversation shot.
static func compose(game: Node, camera: Node, focus: Vector3, outward: Vector3,
		half_size: Vector2, min_distance: float, subject_id: String, clearance: Dictionary,
		fallback_side := Vector3.RIGHT) -> Dictionary:
	if outward.is_zero_approx(): return {}
	var layout: Dictionary = game.hud.state._layout_policy
	if layout.is_empty(): return {}
	var canvas: Vector2 = layout.canvas_size
	if minf(canvas.x, canvas.y) <= 0.0: return {}
	var safe: Rect2 = layout.safe_rect
	var dialogue: Rect2 = Layout.dialogue_layout(layout, false, 1, 4).frame
	var room := dialogue.position.y - safe.position.y
	if room < canvas.y * .18: return {}
	var tangent := tan(deg_to_rad(FOV * .5))
	var distance := maxf(min_distance, half_size.y * canvas.y / (tangent * room))
	distance = maxf(distance, half_size.x * canvas.y / (tangent * canvas.x))
	var subject_y := (safe.position.y + room * .51) / canvas.y
	var side := outward.cross(Vector3.UP).normalized()
	if side.is_zero_approx(): side = fallback_side.normalized()
	for angle: float in [.42, -.45, .76, -.80]:
		var eye := focus + (outward + side * angle + Vector3.UP * .055).normalized() * distance
		if _blocked(focus, eye, clearance): continue
		var view := eye.direction_to(focus)
		var up := view.cross(Vector3.UP).normalized().cross(view)
		var aim := focus - up * (1.0 - subject_y * 2.0) * distance * tangent
		var actual: Vector3 = camera._collide_camera(aim, eye)
		if actual.distance_squared_to(eye) < .004:
			return {"subject_id":subject_id, "eye":actual, "look":aim, "fov":FOV}
	return {}

static func _blocked(focus: Vector3, eye: Vector3, clearance: Dictionary) -> bool:
	var start := Vector2(focus.x, focus.z)
	var end := Vector2(eye.x, eye.z)
	if start.distance_squared_to(end) < .0001: return true
	for person: Node3D in clearance:
		if not is_instance_valid(person): continue
		var at := Vector2(person.global_position.x, person.global_position.z)
		var radius := float(clearance[person])
		if Geometry2D.get_closest_point_to_segment(at, start, end).distance_squared_to(at) < radius * radius:
			return true
	return false
