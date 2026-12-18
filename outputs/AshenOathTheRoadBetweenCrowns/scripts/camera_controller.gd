extends Node3D

const CombatBodyQuery = preload("res://scripts/combat_body_query.gd")
const CombatLook = preload("res://scripts/core/combat_look_input.gd")

var _query_scratch = preload("res://scripts/physics_query_scratch.gd").new()
var _visibility_batch := false
var _visibility_results: Dictionary = {}

var target: Node3D
var input_source: Node
var yaw = 0.0
var _bow_camera_weight := 0.0
var _manual_look_yaw := 0.0
var pitch = -0.19
var sensitivity = 0.003
var distance = 6.8
const MIN_ZOOM_DISTANCE := 0.0
const MAX_ZOOM_DISTANCE := 9.2
const ZOOM_STEP := 0.65
const CLOSE_VIEW_DISTANCE := 1.6
const FIRST_PERSON_DISTANCE := 0.05
const TARGET_MAX_DISTANCE := 12.0
const TARGET_OBSTRUCTION_GRACE := 0.42
var height = 2.1
var camera: Camera3D
const POSITION_STIFFNESS := 14.0
const LOOK_STIFFNESS := 8.0
const MAX_SHAKE_OFFSET := 0.18
const SHAKE_FREQUENCY := 15.0
var trauma := 0.0
var _shake_strength := 1.0
var _shake_time := 0.0
var _shake_noise := FastNoiseLite.new()
var shake_decay = 6.0
var keyboard_turn_speed = 2.2
var invert_y = false
var targeting_assist := true
var reduce_flashes := false
var gamepad_look_sensitivity := 1.0
var current_zone_id = "greyfen"

var _initialized = false
var _smoothed_anchor = Vector3.ZERO
var _smoothed_look = Vector3.ZERO
var _smoothed_position := Vector3.ZERO
var _reported_invalid_view := false
var _previous_dodge_time = 0.0
var _dodge_response = 0.0
var _landing_response = 0.0
var _previous_on_floor = true
var _fov_kick = 0.0
var _idle_time = 0.0
var _combat_focus_refresh := 0.0
var _camera_edge_seen: Dictionary = {}
var _cached_combat_focus: Node3D
var _enemy_cache: Array[Node3D] = []
var _enemy_cache_refresh := 0.0
var _enemy_cache_authoritative := false
var _locked_combat_target: Node3D
var _target_lock_marker: MeshInstance3D
var _adjusting_locked_view := false
var _target_obscured_time := 0.0
var _collision_refresh := 0.0
var _cached_collision_position := Vector3.ZERO
var _collision_from := Vector3.INF
var _collision_to := Vector3.INF
var _last_large_subject: Node3D
var _large_subject_linger := 0.0
var _manual_orbit := false
var _dialogue_tween: Tween
var _dialogue_return: Dictionary = {}
var _dialogue_frame_key := ""
var _dialogue_last_cut := 0
var _dialogue_actor: WeakRef
var _dialogue_focus := Vector3.ZERO
var _dialogue_exit: Dictionary = {}
var _camera_probe := SphereShape3D.new()

signal target_lock_changed(target: Node3D, locked: bool)

static func install_visual_clearance(root: Node3D, prepared: ConcavePolygonShape3D = null) -> void:
	var meshes := root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		meshes.push_front(root)
	for raw: Node in meshes:
		var visual := raw as MeshInstance3D
		if visual.mesh == null or visual.skin != null or visual.has_node("CameraVisualClearance"):
			continue
		var triangles := prepared if visual == root and prepared != null else preload("res://scripts/immutable_collision_shapes.gd").camera_mesh(visual.mesh)
		if triangles == null:
			continue
		# Exact static surfaces keep arches open; only camera queries see them.
		var body := StaticBody3D.new()
		body.name = "CameraVisualClearance"
		body.collision_layer = 1 << 6
		body.collision_mask = 0
		body.set_meta("walkable_support", false)
		var shape := CollisionShape3D.new()
		shape.shape = triangles
		body.add_child(shape)
		visual.add_child(body)

func setup(follow_target: Node3D, source: Node = null) -> void:
	target = follow_target
	_camera_probe.radius = 0.22
	_shake_noise.seed = 11427
	_shake_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_shake_noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	_shake_noise.frequency = 1.0
	input_source = source
	camera = Camera3D.new()
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.current = true
	camera.fov = 63.0
	camera.near = 0.05
	add_child(camera)
	camera.top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_initialized = false
	# Do not request Web pointer lock during camera construction. The browser
	# has no user gesture yet, and touch emulation must remain pointer-lock free.
	# Desktop Web captures on the first real mouse gesture through _input;
	# native desktop still captures immediately via the input router.
	if input_source != null and input_source.has_method("restore_gameplay_pointer"):
		input_source.restore_gameplay_pointer()
	else:
		_capture_pointer()

func set_zone(zone_id: String, preserve_follow: bool = false) -> void:
	current_zone_id = zone_id
	if not preserve_follow and zone_id in ["record_hall", "undercroft"]:
		height = 1.55
		distance = minf(distance, 4.2)
		pitch = _clamp_pitch(-0.08)
	if not preserve_follow: reset_follow()

func rebase_world(frame: Transform3D) -> void:
	global_transform = frame*global_transform
	if is_instance_valid(camera): camera.global_transform = frame*camera.global_transform
	_smoothed_anchor = frame*_smoothed_anchor
	_smoothed_look = frame*_smoothed_look
	_smoothed_position = frame*_smoothed_position
	_cached_collision_position = frame*_cached_collision_position
	yaw = wrapf(yaw+frame.basis.get_euler().y,-PI,PI)
	_manual_look_yaw += frame.basis.get_euler().y
	_collision_from = Vector3.INF; _collision_to = Vector3.INF; _collision_refresh = 0.0
	reset_physics_interpolation()

func set_enemy_candidates(candidates: Array) -> void:
	# game.gd owns the active encounter list. Binding it here avoids repeatedly
	# walking every scene-tree enemy group while preserving the legacy scan for
	# camera consumers that do not provide an explicit list.
	_enemy_cache.clear()
	for candidate in candidates:
		if is_instance_valid(candidate) and candidate is Node3D:
			_enemy_cache.append(candidate as Node3D)
	_enemy_cache_authoritative = true
	_enemy_cache_refresh = 0.25

func _input(event: InputEvent) -> void:
	if target == null or get_tree().paused or not _gameplay_camera_active():
		return
	if (event is InputEventMouseButton or event is InputEventMouseMotion) and event.device == -1:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_apply_mouse_motion(event.screen_relative)

func _unhandled_input(event: InputEvent) -> void:
	if target == null or get_tree().paused or not _gameplay_camera_active():
		return
	if event is InputEventMouseButton and event.device == -1:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			adjust_zoom(-ZOOM_STEP)
			get_viewport().set_input_as_handled()
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			adjust_zoom(ZOOM_STEP)
			get_viewport().set_input_as_handled()
			return
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			_capture_pointer()
			return
		_capture_pointer()

func _gameplay_camera_active() -> bool:
	return input_source == null or not input_source.has_method("is_gameplay_context") or input_source.is_gameplay_context()

func _begin_manual_orbit() -> void:
	_manual_orbit = true
	_clear_locked_combat_target()

func _clamp_pitch(value: float) -> float:
	var close_weight := 1.0 - smoothstep(0.0, CLOSE_VIEW_DISTANCE, distance)
	return clampf(value, lerpf(-0.75, -1.45, close_weight), lerpf(0.45, 1.45, close_weight))

func _apply_mouse_motion(relative: Vector2) -> void:
	if relative.length_squared() <= 0.0:
		return
	_begin_manual_orbit()
	var steady := _bow_aim_sensitivity()
	var turn: float = -relative.x * sensitivity * steady
	_manual_look_yaw += turn
	yaw = wrapf(yaw + turn, -PI, PI)
	var y_direction = 1.0 if invert_y else -1.0
	pitch = _clamp_pitch(pitch + relative.y * sensitivity * steady * y_direction)

func _bow_aim_sensitivity() -> float:
	if is_instance_valid(target) and target.get("bow_aiming") == true and target.has_method("get_bow_aim_sensitivity"):
		return 0.65 * float(target.call("get_bow_aim_sensitivity"))
	return 1.0

func _physics_process(_delta: float) -> void:
	if target == null or get_tree().paused or not _gameplay_camera_active():
		return
	# InputRouter publishes one snapshot per physics tick before this callback.
	# A rendered frame may follow several ticks, so discrete edges must be read
	# here before the next snapshot replaces them. Look and framing stay below.
	_apply_discrete_camera_actions()

func _process(delta: float) -> void:
	if target == null or get_tree().paused or not _gameplay_camera_active():
		return
	if _dialogue_tween != null:
		_dialogue_tween.kill()
		_dialogue_tween = null
	_apply_keyboard_camera(delta)
	_update_response_state(delta)
	_update_target_lock(delta)
	_update_view(delta)
	if not _dialogue_exit.is_empty():
		_dialogue_exit.elapsed += delta
		var weight := smoothstep(0.0, 0.6, float(_dialogue_exit.elapsed))
		var destination := camera.global_transform
		camera.global_transform = (_dialogue_exit.transform as Transform3D).interpolate_with(destination, weight)
		camera.global_position = _collide_camera(target.global_position + Vector3.UP * 1.3, camera.global_position)
		camera.fov = lerpf(float(_dialogue_exit.fov), camera.fov, weight)
		if weight >= 1.0: _dialogue_exit.clear()

func prepare_view() -> void:
	# Position the real camera under the menu without enabling gameplay input.
	if target == null or camera == null:
		return
	reset_follow()
	_update_view(0.0)
	camera.make_current()

func restore_gameplay_view() -> bool:
	if not is_instance_valid(target) or not is_instance_valid(camera) or not is_inside_tree():
		return false
	# CanvasLayer HUD rendering does not establish a valid active 3D camera.
	# Restore the existing camera; never spawn a second player/camera or load a
	# different save to recover presentation.
	if not camera.global_transform.is_finite() or absf(camera.global_basis.determinant()) < 0.000001:
		camera.global_transform = Transform3D.IDENTITY
		_initialized = false
	if not _initialized or not _smoothed_position.is_finite() or not _smoothed_look.is_finite():
		prepare_view()
	camera.make_current()
	return camera.global_transform.is_finite() and camera.is_current()

func reset_follow() -> void:
	_initialized = false
	_collision_refresh = 0.0
	_collision_from = Vector3.INF
	_collision_to = Vector3.INF
	if is_instance_valid(target) and target.is_inside_tree():
		target.reset_physics_interpolation()
	reset_physics_interpolation()

func _update_view(delta: float) -> void:
	_visibility_results.clear()
	_visibility_batch = true
	var followed_position: Vector3 = target.get_global_transform_interpolated().origin
	if delta <= 0.0:
		followed_position = target.global_position
	if not followed_position.is_finite():
		followed_position = target.global_position
	if not followed_position.is_finite():
		if not _reported_invalid_view:
			push_error("Gameplay camera has no finite player position; world state was not changed.")
			_reported_invalid_view = true
		_visibility_batch = false
		return
	if not is_finite(yaw): yaw = 0.0
	if not is_finite(pitch): pitch = -0.19
	if not is_finite(distance): distance = 6.8
	if not _enemy_cache_authoritative:
		_enemy_cache_refresh -= delta
		if _enemy_cache_refresh <= 0.0:
			_enemy_cache_refresh = 0.25
			_refresh_enemy_cache()
	var velocity = _target_velocity()
	var flat_speed = Vector2(velocity.x, velocity.z).length()
	var sprinting := _action_pressed("run") and flat_speed > 3.5
	var bow_aim: bool = target.get("bow_aiming") == true and target.get("can_control") == true
	_bow_camera_weight = move_toward(_bow_camera_weight, 1.0 if bow_aim else 0.0, delta * 5.5)
	_combat_focus_refresh -= delta
	if _combat_focus_refresh <= 0.0 or not is_instance_valid(_cached_combat_focus):
		_combat_focus_refresh = 0.10
		_cached_combat_focus = _nearest_combat_focus()
	var combat_focus: Node3D = _locked_combat_target if is_instance_valid(_locked_combat_target) and _is_valid_combat_target(_locked_combat_target) else _cached_combat_focus
	var close_weight := 1.0 - smoothstep(0.0, CLOSE_VIEW_DISTANCE, distance)
	var target_distance = maxf(MIN_ZOOM_DISTANCE, distance - 0.75 * (1.0 - close_weight)) if combat_focus != null else distance
	var target_height = 2.25 if combat_focus != null else height
	# Keep Kael on one side of the reticle as the shoulder bow comes up.
	# A narrow landscape viewport needs a little less lateral displacement.
	var shoulder := (0.43 if combat_focus != null else 0.63) * minf(1.0, get_viewport().get_visible_rect().size.x / 860.0)
	var look_ahead = 2.35 if combat_focus != null else 3.45
	var target_fov = 65.0 if combat_focus != null else 63.0
	var subject_height := _combat_subject_height(combat_focus)
	_large_subject_linger = maxf(0.0, _large_subject_linger - delta)
	if subject_height > 2.6:
		_last_large_subject = combat_focus
		_large_subject_linger = 1.5
	var framing_subject := combat_focus
	if framing_subject == null and _large_subject_linger > 0.0 and is_instance_valid(_last_large_subject) and bool(_last_large_subject.get("dead")):
		framing_subject = _last_large_subject
	if _manual_orbit or close_weight > 0.0 or _bow_camera_weight > 0.0:
		framing_subject = null
	if current_zone_id == "wychwood":
		if followed_position.z > 4.5:
			target_distance = minf(target_distance, 6.4)
		elif combat_focus != null:
			target_distance = minf(target_distance, 5.4)
			shoulder = 0.48
	if sprinting:
		target_fov = max(target_fov, 66.5)
	var eye_height := float(target.get_camera_eye_height()) if target.has_method("get_camera_eye_height") else 1.62
	# Precision shoulder view and eye-level sighting share the same orbit. Keep
	# the user's zoom distance so releasing aim restores their chosen framing.
	target_distance = lerpf(target_distance, minf(distance, 3.25), _bow_camera_weight)
	target_height = lerpf(target_height, eye_height + 0.06, _bow_camera_weight)
	shoulder = lerpf(shoulder, 0.55, _bow_camera_weight)
	target_fov = lerpf(target_fov, 52.0, _bow_camera_weight)
	target_height = lerpf(target_height, eye_height, close_weight)
	shoulder *= 1.0 - close_weight
	var target_pos = followed_position + Vector3(0, target_height, 0)
	var orbit = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	var desired = target_pos + orbit * Vector3(shoulder + _dodge_response * 0.12 * (1.0 - close_weight), _landing_response * 0.08 * (1.0 - close_weight), target_distance)
	var orbit_offset: Vector3 = desired - target_pos
	_collision_refresh -= delta
	if _collision_refresh <= 0.0 or not orbit_offset.is_equal_approx(_collision_to) or target_pos.distance_squared_to(_collision_from) > 0.04:
		_collision_refresh = 1.0 / 30.0
		var clipped: Vector3 = _resolve_encounter_orbit(target_pos, desired, framing_subject) if _combat_subject_height(framing_subject) > 2.6 else _collide_camera(target_pos, desired)
		_cached_collision_position = clipped - target_pos
		_collision_from = target_pos
		_collision_to = orbit_offset
	desired = target_pos if is_first_person() else target_pos + _cached_collision_position
	# A browser pointer warp can deliver one large vertical mouse delta and push
	# pitch to its lower view limit. Keep the follow camera above Kael's grounded
	# root so the renderer cannot place it beneath a bridge/terrain support plane.
	desired.y = maxf(desired.y, followed_position.y + 0.55)
	var natural_look = target_pos + Basis(Vector3.UP, yaw) * Vector3(0.31, -0.08, -look_ahead)
	var focus = _environment_focus(combat_focus)
	if focus.weight > 0.0 and not _manual_orbit and close_weight <= 0.0 and _bow_camera_weight <= 0.0:
		natural_look = natural_look.lerp(focus.point, focus.weight)
	natural_look = natural_look.lerp(desired - orbit.z * 5.0, close_weight)
	natural_look = natural_look.lerp(desired - orbit.z * 30.0, _bow_camera_weight)
	if _combat_subject_height(framing_subject) > 2.6:
		var encounter_frame := _large_encounter_frame(desired, framing_subject)
		natural_look = encounter_frame.point
		target_fov = encounter_frame.fov
	if not _initialized or not _smoothed_position.is_finite() or not _smoothed_look.is_finite():
		_smoothed_anchor = target_pos
		_smoothed_look = natural_look
		_smoothed_position = desired
		_initialized = true
	# Follow finite world-space targets directly. Repeatedly rotating stored
	# world positions through an orbit delta must not own the published view.
	_smoothed_anchor = target_pos
	global_position = target_pos
	# A wall retracts the camera on this frame via the swept sphere below.
	# Release out of a compressed boom more slowly, without lagging free aim.
	var recovering := _smoothed_position.distance_to(target_pos) + 0.40 < desired.distance_to(target_pos)
	var follow_rate := 7.5 if recovering and not _manual_orbit and _bow_camera_weight < 0.05 else POSITION_STIFFNESS
	_smoothed_position = _smoothed_position.lerp(desired, _smooth_weight(delta, follow_rate))
	_smoothed_look = _smoothed_look.lerp(natural_look, _smooth_weight(delta, LOOK_STIFFNESS))
	if is_first_person():
		# Follow the capsule, not the lagged orbit or animated head bone.
		_smoothed_position = target_pos
		_smoothed_look = natural_look
	else:
		_smoothed_position = _publish_encounter_position(target_pos, _smoothed_position, desired, framing_subject) if _combat_subject_height(framing_subject) > 2.6 else _collide_camera(target_pos, _smoothed_position)
	camera.global_position = _smoothed_position
	if target.has_method("set_camera_close_view"):
		var eye_position: Vector3 = followed_position + Vector3.UP * eye_height
		var collision_close := camera.global_position.distance_to(eye_position) < 0.85
		var active_lens := get_viewport().get_camera_3d()
		var beside_bracken := active_lens != null and active_lens.has_meta("bracken_care_camera")
		target.set_camera_close_view(collision_close and not beside_bracken)
		if collision_close and not is_first_person():
			# A shortened boom must look out along the orbit, not into Kael's feet.
			_smoothed_look = camera.global_position - orbit.z * 5.0
	if _combat_subject_height(framing_subject) > 2.6:
		# Collision and smoothing can shorten the orbit after the desired fit.
		# Fit from the published position and widen immediately, shrinking smoothly.
		var published_frame := _large_encounter_frame(camera.global_position, framing_subject)
		_smoothed_look = published_frame.point
		target_fov = published_frame.fov
		camera.fov = maxf(camera.fov, target_fov)
	_idle_time += delta
	var idle_breath = Vector3.ZERO
	if flat_speed < 0.25 and combat_focus == null and not is_first_person() and _bow_camera_weight <= 0.0 and not _reduced_story_motion:
		idle_breath.y = sin(_idle_time * 1.35) * 0.018
	camera.look_at(_smoothed_look + idle_breath, Vector3.UP)
	var shake := _trauma_offset(delta)
	if shake.length_squared() > 0.0000001:
		var frame := camera.global_basis.orthonormalized()
		camera.global_position = _collide_camera(target_pos, _smoothed_position + frame * shake)
	camera.fov = lerp(camera.fov, target_fov + _fov_kick, _smooth_weight(delta, 5.0))
	_fov_kick = max(_fov_kick - delta * 5.0, 0.0)
	_visibility_batch = false
	_visibility_results.clear()

func frame_dialogue_target(dialogue_target: Node3D) -> void:
	if target == null or camera == null or dialogue_target == null or not is_instance_valid(dialogue_target):
		return
	begin_story_frame("two_shot")
	_dialogue_actor = weakref(dialogue_target)
	_dialogue_last_cut = Time.get_ticks_msec()
	var flat_to_target := dialogue_target.global_position - target.global_position
	flat_to_target.y = 0.0
	if flat_to_target.length_squared() < 0.04:
		return
	flat_to_target = flat_to_target.normalized()
	# Place the camera behind Kael relative to the speaker, then aim at the
	# shared chest/face line so the dialogue panel does not hide both actors.
	yaw = atan2(-flat_to_target.x, -flat_to_target.z)
	pitch = -0.12
	var actor_bounds := _dialogue_actor_bounds(dialogue_target)
	var actor_focus := actor_bounds.position + actor_bounds.size * Vector3(0.5, 0.72, 0.5)
	var midpoint := (target.global_position + Vector3.UP * 1.30 + actor_focus) * 0.5
	var anchor := midpoint
	var orbit := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	var framing_distance := maxf(3.15, actor_bounds.size.y * 1.65)
	var desired := anchor + orbit * Vector3(-0.60, 0.30, framing_distance)
	desired = _resolve_dialogue_camera(midpoint, desired, dialogue_target)
	desired.y = maxf(desired.y, target.global_position.y + 0.55)
	_smoothed_anchor = anchor
	_dialogue_focus = midpoint
	_cached_collision_position = desired
	_transition_dialogue_camera(desired, midpoint, 58.0)
	_initialized = true

func frame_dialogue_insert(actor: Node3D, compose: Callable) -> bool:
	if _reduced_story_motion or not is_instance_valid(camera) or not is_instance_valid(target) or _dialogue_return.is_empty(): return false
	if _dialogue_actor == null or _dialogue_actor.get_ref() != actor: return false
	var shot: Dictionary = compose.call(self, actor)
	if shot.is_empty(): return false
	var key := "insert:" + str(shot.subject_id)
	if _dialogue_frame_key == key: return true
	begin_story_frame(key)
	_dialogue_last_cut = Time.get_ticks_msec()
	_dialogue_focus = shot.look
	_cached_collision_position = shot.eye
	_place_dialogue_camera(shot.eye)
	_look_at_dialogue_point(shot.look)
	camera.fov = float(shot.fov)
	return true

func frame_dialogue_beat(actor: Node3D, speaker_id: String, framing: String) -> void:
	if not is_instance_valid(target) or not is_instance_valid(actor) or camera == null: return
	var leaving_insert := _dialogue_frame_key.begins_with("insert:")
	# A physical detail belongs only to the pages which requested it.
	if _reduced_story_motion or framing not in ["authored_close", "authored_two_shot"]:
		if leaving_insert: frame_dialogue_target(actor)
		return
	var actor_changed: bool = _dialogue_actor == null or _dialogue_actor.get_ref() != actor
	if framing == "authored_two_shot":
		# Returning to the conversation must work even when a player skips
		# through the close-up before its transition has finished.
		if actor_changed or _dialogue_frame_key != "two_shot":
			frame_dialogue_target(actor)
		return
	var frame_key := "close:%s" % speaker_id
	var now := Time.get_ticks_msec()
	# Hold an established composition across consecutive turns and rapid skips.
	# Text/input never waits for a camera beat to complete.
	if not actor_changed and (frame_key == _dialogue_frame_key or (not leaving_insert and now - _dialogue_last_cut < 900)):
		return
	_dialogue_frame_key = frame_key
	_dialogue_last_cut = now
	var axis := actor.global_position - target.global_position
	axis.y = 0.0
	if axis.length_squared() < 0.04: return
	axis = axis.normalized()
	var side := Vector3.UP.cross(axis).normalized()
	if not actor_changed and side.dot(_cached_collision_position - target.global_position) < 0.0:
		side = -side
	var player_speaks := speaker_id in ["player", "kael"]
	var actor_bounds := _dialogue_actor_bounds(actor)
	var actor_focus := actor_bounds.position + actor_bounds.size * Vector3(0.5, 0.72, 0.5)
	var focus := target.global_position + Vector3.UP * 1.30 if player_speaks else actor_focus
	var view_axis := axis if player_speaks else -axis
	var distance_to_face := maxf(2.65, actor_bounds.size.y * 1.5)
	# Both reverse angles stay on the same side of the line between actors.
	var desired := _resolve_dialogue_camera(focus, focus + view_axis * distance_to_face + side * 0.90 + Vector3.UP * 0.40, actor)
	_dialogue_actor = weakref(actor)
	_dialogue_focus = focus
	desired.y = maxf(desired.y, target.global_position.y + 0.55)
	_transition_dialogue_camera(desired, focus, 51.0)
	_cached_collision_position = desired

func begin_story_frame(frame_key: String) -> void:
	_dialogue_frame_key = frame_key
	if _dialogue_tween != null: _dialogue_tween.kill()
	if target.has_method("set_camera_close_view"): target.set_camera_close_view(false)
	if _dialogue_return.is_empty():
		_dialogue_return = {"yaw":yaw,"pitch":pitch,"distance":distance,"manual_orbit":_manual_orbit}
	_dialogue_exit.clear()

func frame_story_action(actor: Node3D) -> void:
	if not is_instance_valid(actor) or camera == null or not is_instance_valid(target): return
	begin_story_frame("story_action")
	_dialogue_actor = weakref(actor)
	var bounds := _dialogue_actor_bounds(actor)
	var focus := bounds.position + bounds.size * Vector3(0.5, 0.60, 0.5)
	var forward := actor.global_basis.z if bool(actor.get_meta("source_forward_positive_z", false)) else -actor.global_basis.z
	var desired := focus + forward.normalized() * 3.2 + actor.global_basis.x.normalized() * 1.1 + Vector3.UP * 0.35
	_dialogue_focus = focus
	desired = _resolve_dialogue_camera(focus, desired, actor)
	_transition_dialogue_camera(desired, focus, 58.0)

func _transition_dialogue_camera(position: Vector3, focus: Vector3, fov: float) -> void:
	if _dialogue_tween != null: _dialogue_tween.kill()
	if _reduced_story_motion:
		_place_dialogue_camera(position)
		_look_at_dialogue_point(focus)
		camera.fov = fov
		_smoothed_look = focus
		return
	_dialogue_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	_dialogue_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_dialogue_tween.tween_method(_place_dialogue_camera, camera.global_position, position, 0.65)
	_dialogue_tween.tween_method(_look_at_dialogue_point, _smoothed_look, focus, 0.65)
	_dialogue_tween.tween_property(camera, "fov", fov, 0.65)

func release_dialogue_frame() -> void:
	_dialogue_actor = null
	if _dialogue_tween != null:
		_dialogue_tween.kill()
		_dialogue_tween = null
	if _dialogue_return.is_empty():
		return
	if not _reduced_story_motion:
		_dialogue_exit = {"transform": camera.global_transform, "fov": camera.fov, "elapsed": 0.0}
	yaw = float(_dialogue_return.yaw)
	pitch = float(_dialogue_return.pitch)
	distance = float(_dialogue_return.distance)
	_manual_orbit = bool(_dialogue_return.manual_orbit)
	_dialogue_return.clear()
	_dialogue_frame_key = ""
	_collision_refresh = 0.0
	# Reset follow state; the existing dialogue exit owns the return blend.
	_initialized = false
	if is_instance_valid(target) and target.has_method("set_camera_close_view"):
		target.set_camera_close_view(is_first_person())

func _look_at_dialogue_point(point: Vector3) -> void:
	if camera.global_position.distance_squared_to(point) > 0.01:
		camera.look_at(point, Vector3.UP)
		_smoothed_look = point

func _collide_camera(from_pos: Vector3, desired: Vector3) -> Vector3:
	if from_pos.distance_squared_to(desired) < 0.000001:
		return desired
	if is_instance_valid(target):
		desired.y = maxf(desired.y, target.global_position.y + 0.55)
	var query: PhysicsShapeQueryParameters3D = _query_scratch.shape_query(_camera_probe)
	query.transform = Transform3D(Basis.IDENTITY, from_pos)
	query.motion = desired - from_pos
	query.collision_mask = 1 | (1 << 6)
	query.exclude = [target.get_rid()] if target is CollisionObject3D else []
	var fractions := get_world_3d().direct_space_state.cast_motion(query)
	if fractions.size() >= 2 and fractions[0] < 1.0:
		var margin := 0.04 / maxf(query.motion.length(), 0.04)
		return from_pos + query.motion * maxf(0.0, fractions[0] - margin)
	return desired

func _dialogue_actor_bounds(actor: Node3D) -> AABB:
	var combined := AABB()
	var found := false
	var visual_owner: Node = actor
	var external_id: String = str(actor.get_meta("external_character_visual", ""))
	if external_id != "" and actor.get_parent() != null:
		var external: Node = actor.get_parent().find_child(external_id, true, false)
		if external != null:
			visual_owner = external
	var meshes: Array[Node] = visual_owner.find_children("*", "MeshInstance3D", true, false)
	if visual_owner is MeshInstance3D:
		meshes.push_front(visual_owner)
	for raw in meshes:
		var mesh := raw as MeshInstance3D
		if mesh.mesh == null or not mesh.is_visible_in_tree() or str(mesh.name).to_lower().contains("shadow"):
			continue
		var bounds: AABB = mesh.global_transform * mesh.mesh.get_aabb()
		combined = combined.merge(bounds) if found else bounds
		found = true
	return combined if found else AABB(actor.global_position + Vector3(-0.35, 0, -0.35), Vector3(0.7, 1.7, 0.7))

func _resolve_dialogue_camera(focus: Vector3, desired: Vector3, actor: Node3D) -> Vector3:
	var actor_bounds := _dialogue_actor_bounds(actor)
	var bounds := actor_bounds.grow(0.30)
	var best := _collide_camera(focus, desired)
	var best_visible := -1
	var sightlines: Array[Vector3] = [focus, target.global_position + Vector3.UP * 1.30,
		actor_bounds.position + actor_bounds.size * Vector3(0.5, 0.82, 0.5)]
	var exclusions: Array[RID] = []
	if target is CollisionObject3D:
		exclusions.append(target.get_rid())
	if actor is CollisionObject3D:
		exclusions.append(actor.get_rid())
	for angle in [0.0, 30.0, -30.0, 60.0, -60.0, 90.0, -90.0, 180.0]:
		var candidate := _collide_camera(focus, focus + Basis(Vector3.UP, deg_to_rad(angle)) * (desired - focus))
		if bounds.has_point(candidate) or candidate.distance_to(target.global_position + Vector3.UP * 1.3) < 0.65:
			continue
		var visible := 0
		for point: Vector3 in sightlines:
			var query: PhysicsRayQueryParameters3D = _query_scratch.ray(candidate, point, 1 | (1 << 6))
			query.exclude = exclusions
			query.hit_from_inside = true
			if get_world_3d().direct_space_state.intersect_ray(query).is_empty():
				visible += 1
		if visible == sightlines.size():
			return candidate
		if visible > best_visible:
			best = candidate
			best_visible = visible
	return best

func _place_dialogue_camera(position: Vector3) -> void:
	# Choose the composition once, not another orbit angle on every tween tick.
	camera.global_position = _collide_camera(_dialogue_focus, position)
	_smoothed_position = camera.global_position

func shake(amount: float) -> void:
	if reduce_flashes or _reduced_story_motion or _shake_strength <= 0.0 or shake_decay >= 999.0:
		return
	trauma = clampf(trauma + maxf(amount, 0.0) / 0.35, 0.0, 1.0)
	_fov_kick = max(_fov_kick, amount * 4.8)

func _trauma_offset(delta: float) -> Vector3:
	_shake_time += maxf(delta, 0.0) * SHAKE_FREQUENCY
	if reduce_flashes or _reduced_story_motion or _shake_strength <= 0.0 or shake_decay >= 999.0:
		trauma = 0.0
	var amplitude := trauma * trauma * MAX_SHAKE_OFFSET * _shake_strength
	var offset := Vector3(_shake_noise.get_noise_2d(_shake_time, 0.0), _shake_noise.get_noise_2d(_shake_time, 73.0), 0.0) * amplitude
	trauma = maxf(trauma - maxf(shake_decay, 0.0) * 0.25 * maxf(delta, 0.0), 0.0)
	return offset

func get_flat_forward() -> Vector3:
	return -Basis(Vector3.UP, yaw).z.normalized()

func get_flat_right() -> Vector3:
	return Basis(Vector3.UP, yaw).x.normalized()

func _apply_discrete_camera_actions() -> void:
	if _action_just_pressed("target_lock"):
		if _locked_combat_target == null:
			_set_locked_combat_target(_cached_combat_focus if is_instance_valid(_cached_combat_focus) and _is_valid_combat_target(_cached_combat_focus) else _nearest_combat_focus())
		else:
			_clear_locked_combat_target()
	if _locked_combat_target != null:
		if _action_just_pressed("target_next"):
			_cycle_combat_target(1)
		elif _action_just_pressed("target_previous"):
			_cycle_combat_target(-1)
	if input_source != null and str(input_source.active_device) == "touch":
		if _action_just_pressed("camera_zoom_in"):
			adjust_zoom(-ZOOM_STEP)
		elif _action_just_pressed("camera_zoom_out"):
			adjust_zoom(ZOOM_STEP)

func _apply_keyboard_camera(delta: float) -> void:
	var look := _look_input()
	if input_source != null and str(input_source.active_device) == "touch":
		_apply_mouse_motion(input_source.consume_touch_look_delta() * 2.0)
	var steady := _bow_aim_sensitivity()
	var turn := look.x
	var tilt := look.y
	var pad_lock: bool = _locked_combat_target != null and input_source != null and input_source.active_device == "gamepad" and "combat_look" in input_source
	var horizontal: int = input_source.combat_look.horizontal if pad_lock else CombatLook.Motion.FREE_ORBIT
	var vertical: int = input_source.combat_look.vertical if pad_lock else CombatLook.Motion.FREE_ORBIT
	_adjusting_locked_view = pad_lock and ((horizontal == CombatLook.Motion.ADJUST and absf(turn) > 0.01) or (vertical == CombatLook.Motion.ADJUST and absf(tilt) > 0.01))
	if absf(turn) > 0.01 and horizontal != CombatLook.Motion.SWITCH:
		if horizontal == CombatLook.Motion.FREE_ORBIT: _begin_manual_orbit()
		var look_turn: float = -turn * keyboard_turn_speed * steady * delta
		_manual_look_yaw += look_turn
		yaw = wrapf(yaw + look_turn, -PI, PI)
	if absf(tilt) > 0.01 and vertical != CombatLook.Motion.SWITCH:
		if vertical == CombatLook.Motion.FREE_ORBIT: _begin_manual_orbit()
		var y_direction = -1.0 if invert_y else 1.0
		pitch = _clamp_pitch(pitch - tilt * keyboard_turn_speed * steady * 0.55 * delta * y_direction)
	var zoom_axis: float = input_source.action_axis("camera_zoom_in", "camera_zoom_out") \
		if input_source != null and input_source.has_method("action_axis") \
		else Input.get_axis("camera_zoom_in", "camera_zoom_out")
	if target != null and target.has_method("get_weapon_mode") and target.get_weapon_mode() == "bow" \
			and input_source != null \
			and input_source.is_action_pressed("cycle_arrow"):
		# The shared arrow-selection gesture owns this input even if a pointer
		# capture/mouse event changes the last-reported device during the press.
		zoom_axis = 0.0
	if zoom_axis > 0.0 and input_source != null and input_source.companion_zoom_reserved():
		zoom_axis = 0.0
	if absf(zoom_axis) > 0.01:
		adjust_zoom(zoom_axis * 3.4 * delta)

func adjust_zoom(amount: float) -> void:
	distance = clampf(distance + amount, MIN_ZOOM_DISTANCE, MAX_ZOOM_DISTANCE)
	pitch = _clamp_pitch(pitch)
	_collision_refresh = 0.0
	if distance < CLOSE_VIEW_DISTANCE:
		_begin_manual_orbit()

func is_first_person() -> bool:
	return distance <= FIRST_PERSON_DISTANCE

func _exit_tree() -> void:
	if is_instance_valid(target) and target.has_method("set_camera_close_view"):
		target.set_camera_close_view(false)

func get_zoom_distance() -> float:
	return distance

func get_manual_look_yaw() -> float:
	return _manual_look_yaw

func follow_movement_heading(heading: float) -> void:
	if absf(angle_difference(yaw, heading)) < 0.0001:
		return
	_manual_orbit = true
	_clear_locked_combat_target()
	yaw = wrapf(heading, -PI, PI)
	_collision_refresh = 0.0

func _capture_pointer() -> void:
	if input_source != null and input_source.has_method("capture_pointer"):
		input_source.capture_pointer()

func apply_settings(mouse_sensitivity: float, use_invert_y: bool, controller_sensitivity: float = 1.0) -> void:
	sensitivity = mouse_sensitivity
	invert_y = use_invert_y
	gamepad_look_sensitivity = controller_sensitivity

func save_activity_view() -> Dictionary:
	return {"yaw": yaw, "pitch": pitch, "distance": distance, "manual_orbit": _manual_orbit}

func restore_activity_view(saved: Dictionary) -> void:
	if saved.is_empty():
		return
	yaw = float(saved.yaw)
	pitch = float(saved.pitch)
	distance = float(saved.distance)
	_manual_orbit = bool(saved.manual_orbit)
	_collision_refresh = 0.0
	if is_instance_valid(target) and target.has_method("set_camera_close_view"):
		target.set_camera_close_view(is_first_person())

func training_aim_direction(origin: Vector3) -> Vector3:
	return bow_aim_solution(origin, 30.0, false).direction

func bow_aim_solution(origin: Vector3, reach: float, allow_locked_target: bool = true) -> Dictionary:
	if not is_instance_valid(camera):
		return {"direction": get_flat_forward(), "point": origin + get_flat_forward() * reach, "blocked": false}
	var screen := camera.get_viewport().get_visible_rect().size * 0.5
	var ray_origin := camera.project_ray_origin(screen)
	var view_direction := camera.project_ray_normal(screen)
	var endpoint := ray_origin + view_direction * (reach + ray_origin.distance_to(origin))
	var training := is_instance_valid(target) and target.has_method("is_bow_training_active") and bool(target.call("is_bow_training_active"))
	var intended: Node3D = get_locked_combat_target() if allow_locked_target and not training else null
	var shooter_exclusions: Array[RID] = []
	if target is CollisionObject3D:
		shooter_exclusions.append((target as CollisionObject3D).get_rid())
	var aimed_exclusions: Array[RID] = shooter_exclusions.duplicate()
	if is_instance_valid(intended):
		endpoint = CombatBodyQuery.aim_point_for(intended)
		if intended is CollisionObject3D:
			aimed_exclusions.append((intended as CollisionObject3D).get_rid())
	var query: PhysicsRayQueryParameters3D = _query_scratch.ray(ray_origin, endpoint, 1 | 128)
	query.exclude = aimed_exclusions
	query.collide_with_areas = false
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty(): endpoint = hit.position
	var offset := endpoint - origin
	var blocked := offset.dot(view_direction) <= 0.01
	var direction := offset.normalized() if offset.length_squared() > 0.0001 else view_direction
	endpoint = origin + direction * minf(offset.length(), reach)
	# The camera sees around a shoulder; the arrow still leaves the real bow.
	query.from = origin
	query.to = endpoint
	var muzzle_hit := get_world_3d().direct_space_state.intersect_ray(query)
	var obstructed := false
	if not muzzle_hit.is_empty():
		obstructed = origin.distance_to(muzzle_hit.position) + 0.10 < origin.distance_to(endpoint)
		endpoint = muzzle_hit.position
		var collider: CollisionObject3D = muzzle_hit.get("collider") as CollisionObject3D
		blocked = blocked or (origin.distance_to(endpoint) < 0.55 and collider != null and (collider.collision_layer & 1) != 0)
	var eye: Vector3 = target.global_position + Vector3.UP * target.get_camera_eye_height() if is_instance_valid(target) and target.has_method("get_camera_eye_height") else ray_origin
	query.from = eye
	query.to = origin
	query.collision_mask = 1
	query.exclude = shooter_exclusions
	blocked = blocked or not get_world_3d().direct_space_state.intersect_ray(query).is_empty()
	return {"direction": direction, "point": endpoint, "blocked": blocked, "obstructed": obstructed}

var _reduced_story_motion := false

func apply_accessibility(values: Dictionary) -> void:
	_reduced_story_motion = bool(values.get("reduced_motion", false))
	targeting_assist = bool(values.get("targeting_assist", true))
	reduce_flashes = bool(values.get("flash_reduction", false))
	_shake_strength = clampf(float(values.get("camera_shake", 1.0)), 0.0, 1.0)
	if reduce_flashes or bool(values.get("reduced_motion", false)):
		trauma = 0.0
		_fov_kick = 0.0

func assist_attack_direction(origin: Vector3, forward: Vector3, reach: float = 4.0) -> Vector3:
	if not targeting_assist or forward.length_squared() < 0.5:
		return forward
	var selected: Node3D = get_locked_combat_target()
	if selected == null:
		selected = _cached_combat_focus if is_instance_valid(_cached_combat_focus) else null
	if selected == null or not _is_valid_combat_target(selected):
		return forward
	var offset: Vector3 = selected.global_position - origin
	offset.y = 0.0
	var flat_forward := Vector3(forward.x, 0.0, forward.z).normalized()
	if offset.length_squared() < 0.04 or offset.length() > reach:
		return forward
	var desired := offset.normalized()
	if flat_forward.dot(desired) < cos(deg_to_rad(18.0)):
		return forward
	# Assistance only steadies an already intended target inside a narrow cone.
	# It never acquires a hidden target or overrides a turn away from a foe.
	return flat_forward.slerp(desired, 0.55).normalized()

func _look_input() -> Vector2:
	if input_source != null and input_source.has_method("look_vector"):
		return input_source.look_vector()
	return Vector2(
		Input.get_axis("camera_left", "camera_right"),
		Input.get_axis("camera_up", "camera_down")
	) * gamepad_look_sensitivity

func _action_just_pressed(action: StringName) -> bool:
	if input_source != null and input_source.has_method("is_action_just_pressed"):
		if not input_source.is_action_just_pressed(action):
			return false
		var frame := Engine.get_physics_frames()
		if int(_camera_edge_seen.get(str(action), -1)) == frame:
			return false
		_camera_edge_seen[str(action)] = frame
		return true
	return Input.is_action_just_pressed(action)

func _update_target_lock(delta: float) -> void:
	if _locked_combat_target != null and not is_instance_valid(_locked_combat_target):
		_clear_locked_combat_target()
	if _locked_combat_target != null:
		if not _is_target_alive_in_range(_locked_combat_target):
			_clear_locked_combat_target()
		elif _target_is_visible(_locked_combat_target):
			_target_obscured_time = 0.0
			_set_target_marker_visible(true)
			if not is_first_person() and not _adjusting_locked_view:
				_soft_frame_locked_target(_locked_combat_target, delta)
		else:
			# Keep the target through a brief tree/actor occlusion. A sustained
			# obstruction returns control to the normal free camera.
			_target_obscured_time += delta
			_set_target_marker_visible(false)
			if _target_obscured_time > TARGET_OBSTRUCTION_GRACE:
				_clear_locked_combat_target()

func _is_valid_combat_target(candidate: Node3D) -> bool:
	return _is_target_alive_in_range(candidate) and _target_is_visible(candidate)

func _is_target_alive_in_range(candidate: Node3D) -> bool:
	if candidate == null or not is_instance_valid(candidate):
		return false
	if bool(candidate.get("dead")):
		return false
	if candidate.has_method("is_encounter_active") and not bool(candidate.is_encounter_active()):
		return false
	if target == null or target.global_position.distance_to(candidate.global_position) > TARGET_MAX_DISTANCE:
		return false
	return true

func _target_is_visible(candidate: Node3D) -> bool:
	if not _visibility_batch:
		return _target_is_visible_uncached(candidate)
	if candidate == null:
		return false
	var key := [candidate.get_instance_id(), candidate.global_position, target.global_position]
	if not _visibility_results.has(key):
		_visibility_results[key] = _target_is_visible_uncached(candidate)
	return bool(_visibility_results[key])

func _target_is_visible_uncached(candidate: Node3D) -> bool:
	if candidate == null or get_world_3d() == null:
		return false
	var origins := [target.global_position + Vector3.UP * 1.05, target.global_position + Vector3.UP * 1.48]
	var endpoints := [candidate.global_position + Vector3.UP * 0.88, candidate.global_position + Vector3.UP * 1.42]
	var exclusions := _target_query_exclusions(candidate)
	for index in range(origins.size()):
		var query: PhysicsRayQueryParameters3D = _query_scratch.ray(origins[index], endpoints[index], 1)
		query.exclude = exclusions
		query.collide_with_areas = false
		if get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			return true
	return false

func _target_query_exclusions(candidate: Node3D) -> Array[RID]:
	var exclusions: Array[RID] = []
	if target is CollisionObject3D:
		exclusions.append((target as CollisionObject3D).get_rid())
	if candidate is CollisionObject3D:
		exclusions.append((candidate as CollisionObject3D).get_rid())
	return exclusions

func _available_combat_targets() -> Array[Node3D]:
	var result: Array[Node3D] = []
	var scored: Array[Dictionary] = []
	var forward := get_flat_forward()
	var right := get_flat_right()
	var origin := target.global_position
	for node in _enemy_cache:
		if not is_instance_valid(node) or not _is_valid_combat_target(node):
			continue
		var offset: Vector3 = node.global_position - origin
		offset.y = 0.0
		var direction := offset.normalized()
		scored.append({"node": node, "angle": atan2(right.dot(direction), forward.dot(direction)), "distance": origin.distance_squared_to(node.global_position)})
	scored.sort_custom(func(a: Dictionary, b: Dictionary):
		if not is_equal_approx(float(a.angle), float(b.angle)):
			return float(a.angle) < float(b.angle)
		return float(a.distance) < float(b.distance))
	for entry in scored:
		result.append(entry.node)
	return result

func _cycle_combat_target(direction: int) -> void:
	var candidates := _available_combat_targets()
	if candidates.is_empty():
		_clear_locked_combat_target()
		return
	var index := candidates.find(_locked_combat_target)
	if index < 0:
		index = 0 if direction >= 0 else candidates.size() - 1
	else:
		index = posmod(index + direction, candidates.size())
	_set_locked_combat_target(candidates[index])

func _set_locked_combat_target(value: Node3D) -> void:
	if not _is_valid_combat_target(value):
		_clear_locked_combat_target()
		return
	_locked_combat_target = value
	_manual_orbit = false
	_cached_combat_focus = value
	_target_obscured_time = 0.0
	if _target_lock_marker != null and is_instance_valid(_target_lock_marker):
		_target_lock_marker.queue_free()
	_target_lock_marker = MeshInstance3D.new()
	_target_lock_marker.name = "SoftLockMarker"
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.16
	mesh.outer_radius = 0.22
	mesh.rings = 8
	mesh.ring_segments = 16
	_target_lock_marker.mesh = mesh
	_target_lock_marker.position = Vector3(0, 1.72, 0)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.92, 0.67, 0.28, 0.86)
	material.emission_enabled = true
	material.emission = Color(0.72, 0.28, 0.08)
	material.emission_energy_multiplier = 1.2
	_target_lock_marker.material_override = material
	_target_lock_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	value.add_child(_target_lock_marker)
	target_lock_changed.emit(value, true)

func _clear_locked_combat_target() -> void:
	if _target_lock_marker != null and is_instance_valid(_target_lock_marker):
		_target_lock_marker.queue_free()
	_target_lock_marker = null
	if is_instance_valid(_locked_combat_target):
		target_lock_changed.emit(_locked_combat_target, false)
	_locked_combat_target = null
	if not is_instance_valid(_cached_combat_focus):
		_cached_combat_focus = null
	_target_obscured_time = 0.0
	_adjusting_locked_view = false

func _set_target_marker_visible(value: bool) -> void:
	if _target_lock_marker != null and is_instance_valid(_target_lock_marker):
		_target_lock_marker.visible = value

func _soft_frame_locked_target(combat_target: Node3D, delta: float) -> void:
	if target == null or combat_target == null or not is_instance_valid(combat_target):
		return
	var flat_to_target := combat_target.global_position - target.global_position
	flat_to_target.y = 0.0
	if flat_to_target.length_squared() < 0.04:
		return
	var desired_yaw := atan2(-flat_to_target.x, -flat_to_target.z)
	yaw = lerp_angle(yaw, desired_yaw, _smooth_weight(delta, 3.8))

func get_locked_combat_target() -> Node3D:
	return _locked_combat_target if is_instance_valid(_locked_combat_target) and _is_target_alive_in_range(_locked_combat_target) else null

func clear_target_lock() -> void:
	_clear_locked_combat_target()

func _action_pressed(action: StringName) -> bool:
	if input_source != null and input_source.has_method("is_action_pressed"):
		return input_source.is_action_pressed(action)
	return Input.is_action_pressed(action)

func _smooth_weight(delta: float, speed: float) -> float:
	return 1.0 - exp(-speed * delta)

func _target_velocity() -> Vector3:
	var raw_velocity = target.get("velocity")
	if typeof(raw_velocity) == TYPE_VECTOR3:
		return raw_velocity
	return Vector3.ZERO

func _update_response_state(delta: float) -> void:
	var dodge_time = 0.0
	var raw_dodge_time = target.get("dodge_time")
	if typeof(raw_dodge_time) == TYPE_FLOAT or typeof(raw_dodge_time) == TYPE_INT:
		dodge_time = float(raw_dodge_time)
	if dodge_time > 0.0 and _previous_dodge_time <= 0.0:
		_dodge_response = 1.0
		_fov_kick = max(_fov_kick, 0.9)
	_previous_dodge_time = dodge_time
	_dodge_response = max(_dodge_response - delta * 4.5, 0.0)
	var on_floor = true
	if target.has_method("is_on_floor"):
		on_floor = target.is_on_floor()
	if on_floor and not _previous_on_floor:
		_landing_response = 1.0
		_fov_kick = max(_fov_kick, 0.45)
	_previous_on_floor = on_floor
	_landing_response = max(_landing_response - delta * 6.0, 0.0)

func _nearest_combat_focus() -> Node3D:
	var candidates: Array[Node3D] = []
	for candidate in _enemy_cache:
		if not is_instance_valid(candidate):
			continue
		if _is_target_alive_in_range(candidate):
			candidates.append(candidate)
	candidates.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return target.global_position.distance_squared_to(a.global_position) < target.global_position.distance_squared_to(b.global_position)
	)
	for candidate in candidates:
		if _target_is_visible(candidate):
			return candidate
	return null

func _refresh_enemy_cache() -> void:
	if _enemy_cache_authoritative:
		return
	_enemy_cache.clear()
	for node in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(node) and node is Node3D:
			_enemy_cache.append(node as Node3D)

func _environment_focus(combat_focus: Node3D) -> Dictionary:
	if combat_focus != null:
		var subject_height := _combat_subject_height(combat_focus)
		return {
			"point": (target.global_position + combat_focus.global_position) * 0.5 + Vector3(0, subject_height * 0.5 if subject_height > 2.6 else 1.05, 0),
			"weight": 0.58,
		}
	var player_pos = target.global_position
	if current_zone_id == "greyfen":
		var shrine = Vector3(4.8, 1.2, -5.4)
		var shrine_distance = player_pos.distance_to(shrine)
		if shrine_distance < 8.0:
			return {"point": shrine, "weight": clamp(1.0 - shrine_distance / 8.0, 0.0, 1.0) * 0.32}
		if player_pos.z < -7.0:
			return {"point": Vector3(0.0, 1.45, -14.3), "weight": 0.24}
	elif current_zone_id == "wychwood":
		if player_pos.z > 2.0:
			return {"point": Vector3(0.0, 1.4, -5.5), "weight": 0.24}
		if player_pos.z <= 2.0:
			return {"point": Vector3(0.0, 1.25, -9.2), "weight": 0.28}
	return {"point": Vector3.ZERO, "weight": 0.0}

func _combat_subject_height(combat_focus: Node3D) -> float:
	return float(combat_focus.get_meta("camera_subject_height", 1.9)) if is_instance_valid(combat_focus) else 1.9

func _large_encounter_frame(camera_position: Vector3, subject: Node3D) -> Dictionary:
	var points: Array[Vector3] = []
	var player_bounds := AABB(Vector3(-0.32, 0, -0.32), Vector3(0.64, 1.78, 0.64))
	for index in range(8):
		points.append(target.global_position + player_bounds.get_endpoint(index))
	var bounds: AABB = subject.get_meta("camera_subject_bounds", AABB())
	if bounds.size != Vector3.ZERO:
		for index in range(8):
			points.append(subject.global_transform * bounds.get_endpoint(index))
	else:
		points.append(subject.global_position)
		points.append(subject.global_position + Vector3.UP * _combat_subject_height(subject))
	var centre := Vector3.ZERO
	for point in points:
		centre += point
	centre /= points.size()
	var forward := centre - camera_position
	forward.y = 0.0
	forward = forward.normalized()
	var minimum_angle := INF
	var maximum_angle := -INF
	for point in points:
		var offset: Vector3 = point - camera_position
		var depth := maxf(0.1, offset.dot(forward))
		var angle := atan2(offset.y, depth)
		minimum_angle = minf(minimum_angle, angle)
		maximum_angle = maxf(maximum_angle, angle)
	var centre_angle := (minimum_angle + maximum_angle) * 0.5
	var direction := forward * cos(centre_angle) + Vector3.UP * sin(centre_angle)
	var right := forward.cross(Vector3.UP)
	var up := right.cross(direction)
	var aspect := maxf(1.0, get_viewport().get_visible_rect().size.aspect())
	var half_angle := 0.0
	for point in points:
		var offset := point - camera_position
		var depth := maxf(0.01, offset.dot(direction))
		half_angle = maxf(half_angle, atan2(absf(offset.dot(up)), depth))
		half_angle = maxf(half_angle, atan2(absf(offset.dot(right)) / aspect, depth))
	var required_fov := rad_to_deg(half_angle) * 2.0 + 8.0
	return {"point": camera_position + direction * 5.0, "fov": clampf(required_fov, 65.0, 90.0), "required_fov": required_fov}

func _resolve_encounter_orbit(anchor: Vector3, desired: Vector3, subject: Node3D) -> Vector3:
	var best := _collide_camera(anchor, desired)
	var best_frame := _large_encounter_frame(best, subject)
	var bounds: AABB = subject.get_meta("camera_subject_bounds", AABB())
	var separation := target.global_position - subject.global_position
	separation.y = 0.0
	var close_overlap := bounds.size != Vector3.ZERO and separation.length() < maxf(absf(bounds.position.z), absf(bounds.end.z))
	if best_frame.required_fov <= 90.0 and not close_overlap and not _player_view_obstructed(best):
		return best
	# Keep authored vegetation and player collisions intact. A large creature
	# needs a clear flank orbit rather than a camera squeezed into its anatomy.
	for degrees in [30.0, -30.0, 60.0, -60.0, 90.0, -90.0]:
		var candidate := anchor + Basis(Vector3.UP, deg_to_rad(degrees)) * (desired - anchor)
		candidate = _collide_camera(anchor, candidate)
		var candidate_frame := _large_encounter_frame(candidate, subject)
		if candidate_frame.required_fov <= 90.0 and not _player_view_obstructed(candidate):
			return candidate
		if candidate_frame.required_fov < best_frame.required_fov:
			best = candidate
			best_frame = candidate_frame
		if best_frame.required_fov <= 90.0 and not _player_view_obstructed(best):
			break
	return best

func _player_view_obstructed(camera_position: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var body := AABB(Vector3(-0.32, 0.2, -0.32), Vector3(0.64, 1.5, 0.64))
	for index in range(8):
		var point := target.global_position + body.get_endpoint(index)
		var query: PhysicsRayQueryParameters3D = _query_scratch.ray(camera_position, point, 1 | (1 << 6))
		query.exclude = [target.get_rid()] if target is CollisionObject3D else []
		query.hit_from_inside = true
		if not space.intersect_ray(query).is_empty():
			return true
	return false

func _publish_encounter_position(anchor: Vector3, smoothed: Vector3, resolved: Vector3, subject: Node3D) -> Vector3:
	var published := _collide_camera(anchor, smoothed)
	# A clear interpolation can still crop the foreground body beyond the FOV cap.
	var frame := _large_encounter_frame(published, subject)
	return resolved if frame.required_fov > 90.0 or _player_view_obstructed(published) else published
