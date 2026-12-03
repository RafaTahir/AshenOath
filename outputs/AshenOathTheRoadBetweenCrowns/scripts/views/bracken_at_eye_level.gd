extends Camera3D

## The player can offer a still hand and watch Bracken choose to lean on it.
## This lens belongs to the gameplay viewport, even in a streamed zone.
const Hollow = preload("res://scripts/views/bracken_jaw_hollow.gd")
const SOLIDS := 1 | (1 << 6)
var host: Node
var animal: Node3D
var hand: Node
var chin: Marker3D
var pupil: Marker3D
var previous: Camera3D
var filming := false
var finished := false

static func begin(game: Node, companion: Node3D):
	if not is_instance_valid(game.camera_rig) or not is_instance_valid(game.player): return null
	var base := game.camera_rig.camera as Camera3D
	if base == null or base.get_viewport().get_camera_3d() != base: return null
	var offered: Node = game.player.player_equipment_pose_view.bracken_hand
	if not is_instance_valid(offered): return null
	var pad := Hollow.marker(companion)
	var eye := Hollow.eye(companion)
	if pad == null or eye == null: return null
	var lens := new()
	lens.name = "BesideBracken"
	lens.host = game
	lens.animal = companion
	lens.hand = offered
	lens.chin = pad
	lens.pupil = eye
	lens.previous = base
	lens.set_meta("bracken_care_camera", true)
	lens.cull_mask = base.cull_mask
	lens.environment = base.environment
	lens.attributes = base.attributes
	lens.fov = 40.0
	lens.near = .025
	lens.far = base.far
	lens.top_level = true
	lens.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	lens.process_mode = Node.PROCESS_MODE_ALWAYS
	base.get_parent().add_child(lens)
	return lens

func _physics_process(_delta: float) -> void:
	if finished: return
	if not is_instance_valid(host) or not is_instance_valid(animal) or not is_instance_valid(hand) or not is_instance_valid(previous):
		retire()
		return
	if not host.input_router.is_gameplay_context() or get_tree().paused or not animal.care_watching or not animal.is_visible_in_tree() or animal.get_parent() != host.zone_root:
		retire()
		return
	var current_lens := get_viewport().get_camera_3d()
	if current_lens != (self if filming else previous) or animal.care_elapsed >= animal.care_duration * .87:
		retire()
		return
	if filming or not hand.at_contact(): return
	if not _position_at_contact():
		retire()
		return
	filming = true
	make_current()
	host.player.set_camera_close_view(false)

func _position_at_contact() -> bool:
	if not is_instance_valid(chin) or not is_instance_valid(pupil): return false
	var tip: Vector3 = hand.contact_point()
	if not tip.is_finite(): return false
	var contact := chin.global_position.lerp(tip, .4)
	var focus := contact.lerp(pupil.global_position, .45)
	var side: Vector3 = animal.visual.global_basis.x.slide(Vector3.UP).normalized()
	var front: Vector3 = -animal.global_basis.z.slide(Vector3.UP).normalized()
	var frame := get_viewport().get_visible_rect().size
	keep_aspect = Camera3D.KEEP_WIDTH if frame.x < frame.y else Camera3D.KEEP_HEIGHT
	var distance := maxf(.54, contact.distance_to(pupil.global_position) * 2.5)
	var probe := SphereShape3D.new()
	probe.radius = .045
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = probe
	query.collision_mask = SOLIDS
	query.exclude = [animal.get_rid(), host.player.get_rid()]
	var space := previous.get_world_3d().direct_space_state
	for toward_snout: float in [.64, .36, .12]:
		var shot := focus + (side + front * toward_snout).normalized() * distance - Vector3.UP * .045
		var player_at: Vector3 = host.player.global_position
		var kael := Vector2(player_at.x, player_at.z)
		var between := Geometry2D.get_closest_point_to_segment(kael, Vector2(shot.x, shot.z), Vector2(focus.x, focus.z))
		if between.distance_to(kael) < .16: continue
		query.transform = Transform3D(Basis.IDENTITY, focus)
		query.motion = shot - focus
		if space.cast_motion(query)[0] < .99: continue
		query.transform.origin = shot
		query.motion = Vector3.ZERO
		if not space.intersect_shape(query, 1).is_empty(): continue
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(shot, pupil.global_position, SOLIDS, query.exclude)).is_empty(): continue
		look_at_from_position(shot, focus, Vector3.UP)
		reset_physics_interpolation()
		return true
	return false

func _input(event: InputEvent) -> void:
	if finished: return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and event.relative.length() > 3.0:
		retire()
	elif event is InputEventScreenDrag and event.relative.length() > 6.0:
		retire()
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		retire()
	else:
		for action: StringName in [&"camera_left", &"camera_right", &"camera_up", &"camera_down", &"camera_zoom_in", &"camera_zoom_out"]:
			if event.is_action_pressed(action) and event.get_action_strength(action) > .25:
				retire()
				return

func retire() -> void:
	if finished: return
	finished = true
	set_physics_process(false)
	set_process_input(false)
	if filming and is_inside_tree() and get_viewport().get_camera_3d() == self and is_instance_valid(previous) and previous.is_inside_tree():
		previous.make_current()
	queue_free()
