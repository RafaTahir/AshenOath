extends RefCounted

const Cart = preload("res://scripts/builders/novel/greyfen_gate_cart.gd")
const Cast = preload("res://scripts/story_cast_profile.gd")
var figure: MeshInstance3D
var poses: Dictionary
var toward_rook := false
var reduced := false

static func passage() -> Dictionary:
	return {"shots":[{"site_arrangement":new(), "subject":"node:SivsClippedIndex", "framing":"insert",
		"include_player":false, "target_height":0.0, "distance":.32, "seconds":1.85,
		"caption":"Siv turns her left hand. One corner of the nail has torn."}]}

func bind_site(game: Node, area: Node3D, shot: Dictionary) -> bool:
	if game.current_zone_id != "greyfen" or area.get("interaction_id") != Cart.BASKET: return false
	var cart := game.zone_root.get_node_or_null(Cart.CART) as Cart
	if cart == null or cart.place != Cart.Place.REPAIR: return false
	figure = cart.get_node_or_null("SivWithWaterPails") as MeshInstance3D
	if figure == null or not figure.is_visible_in_tree() or figure.mesh == null or not figure.mesh.has_meta("siv_gate_poses"): return false
	poses = figure.mesh.get_meta("siv_gate_poses")
	if not poses.has("checked") or not poses.has("turned") or not poses.has("rook"): return false
	var settings: Node = game.input_router.settings_manager
	reduced = is_instance_valid(settings) and bool(settings.settings.get("reduced_motion", false))
	if reduced:
		shot.subject = "node:SivAtTheWheel"
		shot.framing = "reaction"
		shot.distance = .78
		shot.axis = figure.global_basis * Vector3(.32, 0, 1).normalized()
		shot.caption = "Both pails are down. Siv holds her torn nail up to the light."
		return true
	var normal: Vector3 = figure.global_basis * (poses.turned.nail_normal as Vector3)
	var face := figure.to_global(poses.turned.eyes)
	var chip := figure.to_global(poses.turned.chipped_edge)
	if not _frame_dorsal_side(shot, normal.normalized(), chip, face): return false
	var rook := Cast.registered_actor(game.zone_root, "rook")
	if is_instance_valid(rook) and rook.is_visible_in_tree():
		var start := figure.to_global(poses.rook.eyes)
		var end := rook.global_position + Vector3.UP * float(rook.get_meta("cast_eye_height", 1.55))
		var gaze: Vector3 = figure.global_basis * (poses.rook.look_direction as Vector3)
		var ray := PhysicsRayQueryParameters3D.create(start, end, 1 | (1 << 6))
		if rook is CollisionObject3D: ray.exclude = [rook.get_rid()]
		toward_rook = start.distance_to(end) <= 7.0 and gaze.normalized().dot(start.direction_to(end)) >= .88 and figure.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
	return true

func _frame_dorsal_side(shot: Dictionary, normal: Vector3, chip: Vector3, eyes: Vector3) -> bool:
	# Siv herself is looking squarely down at the nail. Come around her
	# cheek while keeping the thin lifted edge lit and facing the lens.
	var outward := normal.slide(Vector3.UP).normalized()
	if outward.is_zero_approx(): return false
	var space := figure.get_world_3d().direct_space_state
	for angle: float in [46.0, -46.0, 58.0, -58.0, 32.0, -32.0]:
		var flat := outward.rotated(Vector3.UP, deg_to_rad(angle))
		var elevation := deg_to_rad(21.0)
		var direction := flat * cos(elevation) + Vector3.UP * sin(elevation)
		var lens := chip + direction * float(shot.distance)
		var cheek := Geometry3D.get_closest_point_to_segment(eyes, chip, lens)
		if cheek.distance_to(eyes) < .128 or direction.dot(normal) < .5: continue
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(chip, lens, 1 | (1 << 6))).is_empty(): continue
		shot.axis = flat
		shot.elevation_degrees = rad_to_deg(elevation)
		return true
	return false

func followup_shots() -> Array:
	if reduced: return []
	var portrait := Portrait.new()
	portrait.visit = self
	var eye_row: Dictionary = poses.rook if toward_rook else poses.turned
	var gaze: Vector3 = figure.global_basis * (eye_row.look_direction as Vector3)
	var front := figure.global_basis.z.slide(Vector3.UP).normalized()
	var axis := (front + gaze.slide(Vector3.UP).normalized() * .45 + figure.global_basis.x.normalized() * .18).normalized()
	return [{"site_arrangement":portrait, "subject":"node:SivAtTheWheel", "framing":"reaction", "axis":axis,
		"distance":.77, "seconds":1.95, "include_player":false, "target_height":0.0,
		"caption":"She looks up at Rook. Both pails are still at her feet." if toward_rook else "She rolls her wrist back. The chipped edge catches the light."}]

func dress(stage: Node3D) -> void:
	var hand: Vector3 = (poses.checked.chipped_edge as Vector3).lerp(poses.turned.chipped_edge, .61)
	_mark(stage, "SivsClippedIndex", hand)
	if reduced: _mark(stage, "SivAtTheWheel", (poses.turned.eyes as Vector3).lerp(poses.turned.nail_center, .34))
	_play(stage, false)

func _mark(stage: Node3D, title: String, local: Vector3) -> void:
	var pin := Marker3D.new()
	pin.name = title
	stage.add_child(pin)
	pin.global_position = figure.to_global(local)

func _play(stage: Node3D, second: bool) -> void:
	var motion := HandTurn.new()
	motion.figure = figure
	motion.second = second
	motion.to_rook = toward_rook
	motion.quiet = reduced
	stage.add_child(motion)
	motion.advance(1.0 if reduced else 0.0)

class Portrait extends RefCounted:
	var visit
	func dress(stage: Node3D) -> void:
		if not is_instance_valid(visit.figure): return
		var eyes: Vector3 = visit.poses.turned.eyes
		if visit.toward_rook: eyes = eyes.lerp(visit.poses.rook.eyes, .55)
		visit._mark(stage, "SivAtTheWheel", eyes.lerp(visit.poses.turned.nail_center, .28))
		visit._play(stage, true)

class HandTurn extends Node:
	var figure: MeshInstance3D
	var elapsed := 0.0
	var second := false
	var to_rook := false
	var quiet := false
	func _process(delta: float) -> void:
		if quiet or not is_instance_valid(figure) or not figure.is_visible_in_tree():
			set_process(false)
			return
		elapsed += delta
		var duration := 1.36 if second else 1.54
		advance(minf(elapsed / duration, 1.0))
		if elapsed >= duration: set_process(false)
	func advance(t: float) -> void:
		if not is_instance_valid(figure): return
		var amount := smoothstep(.08, .92, t)
		var towards := amount if second and to_rook else 0.0
		var wrist := 1.0 - towards if second else amount
		if second and not to_rook: wrist = lerpf(1.0, .35, amount)
		figure.set_blend_shape_value(1, wrist)
		figure.set_blend_shape_value(2, towards)
