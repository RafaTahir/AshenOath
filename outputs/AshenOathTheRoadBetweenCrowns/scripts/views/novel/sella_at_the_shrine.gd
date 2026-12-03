extends RefCounted

const KNOT := &"knot"
const HAND := &"hand"
const SELLA := &"sella"
const CONTACT := "res://assets/narrative_props/prologue/anwen_and_sellas_forearm.tscn"
const PORTRAIT := "res://assets/narrative_props/prologue/sella_asks_anwen.tscn"

static func scene_path(detail: StringName) -> String:
	return CONTACT if detail == HAND else PORTRAIT

static func available(detail: StringName) -> bool:
	return ResourceLoader.exists(scene_path(detail), "PackedScene")

static func following(detail: StringName) -> StringName:
	if detail == HAND: return SELLA if available(SELLA) else KNOT
	return HAND if available(HAND) else KNOT

static func offered_label(detail: StringName) -> String:
	match following(detail):
		SELLA: return "Look up at Sella"
		HAND: return "Look at Anwen’s hand"
	return "Back to the knot"

static func caption(detail: StringName) -> String:
	if detail == HAND:
		return "Anwen rests a hand on Sella’s forearm. “I am trying to keep him safe.” A crescent of dried blood shows beneath her thumbnail."
	return "Sella looks up at Anwen. “Then tell me what to do if it isn’t safe.”"

static func begin(setting: Node3D, screen: SubViewport, detail: StringName, reduced: bool) -> void:
	if detail == SELLA:
		setting.begin(screen, reduced)
		return
	var camera := setting.get_node("Shot") as Camera3D
	camera.near = .005
	camera.far = 5.0
	var look := func(fraction: float) -> void:
		setting.set_meta("look_at_thumbnail", fraction)
		frame(setting, HAND)
		screen.render_target_update_mode = SubViewport.UPDATE_ONCE
	if reduced:
		look.call(.58)
	else:
		look.call(0.0)
		var move := setting.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		move.tween_interval(.95)
		move.tween_method(look, 0.0, 1.0, 1.15)

static func frame(setting: Node3D, detail: StringName) -> void:
	if detail == SELLA:
		setting.frame()
		return
	var camera := setting.get_node_or_null("Shot") as Camera3D
	var thumb := setting.get_node_or_null("ThumbCrescent") as Marker3D
	var contact := setting.get_node_or_null("ForearmContact") as Marker3D
	var cuff := setting.get_node_or_null("CuffStitch") as Marker3D
	var pair := setting.get_node_or_null("PairFocus") as Marker3D
	var wide := setting.get_node_or_null("PairView") as Marker3D
	var close := setting.get_node_or_null("CrescentView") as Marker3D
	if camera == null or thumb == null or contact == null or cuff == null or pair == null or wide == null or close == null: return
	# Sella looks first at the hand holding her arm, then beneath the nail.
	# These two lens axes follow the underside of the original thumbnail.
	var study := float(setting.get_meta("look_at_thumbnail", 0.0))
	var focus := pair.global_position.lerp(thumb.global_position, study)
	var axis := wide.global_basis.z.normalized().slerp(close.global_basis.z.normalized(), study)
	var distance := lerpf(pair.global_position.distance_to(wide.global_position),
		thumb.global_position.distance_to(close.global_position), study)
	var pins: Array[Vector3] = [thumb.global_position, contact.global_position.lerp(thumb.global_position, study),
		cuff.global_position.lerp(thumb.global_position, study)]
	var margin := lerpf(.012, .009, study)
	camera.fov = lerpf(42.0, 36.0, study)
	var size := camera.get_viewport().get_visible_rect().size
	if minf(size.x, size.y) <= 0.0: return
	camera.keep_aspect = Camera3D.KEEP_WIDTH if size.x < size.y else Camera3D.KEEP_HEIGHT
	var side := Vector3.UP.cross(axis).normalized()
	var up := axis.cross(side).normalized()
	var aspect := size.x / size.y
	var tangent := tan(deg_to_rad(camera.fov * .5))
	for pin: Vector3 in pins:
		var offset := pin - focus
		var width := (absf(offset.dot(side)) + margin) / (tangent * maxf(1.0, aspect))
		var height := (absf(offset.dot(up)) + margin) / (tangent / minf(1.0, aspect))
		distance = maxf(distance, offset.dot(axis) + maxf(width, height))
	camera.look_at_from_position(focus + axis * distance, focus, Vector3.UP)
