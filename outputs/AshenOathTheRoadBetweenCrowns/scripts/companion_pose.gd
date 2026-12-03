extends SkeletonModifier3D

## Additive performance on the prepared Hearthscale rig, after native animation.
const GroundRest := preload("res://scripts/views/bracken_settles_to_rest.gd")
const RestingFlanks := preload("res://scripts/views/brackens_resting_flanks.gd")
var ground_rest: GroundRest
var resting_flanks: RestingFlanks
var quiet_rest := false
var head := -1
var neck := -1
var tail := -1
var kind := ""
var elapsed := 0.0
var duration := 1.0

var look_body: Node3D
var strap_look := Vector2.INF
var kael_look := Vector2.ZERO
var return_glance := false
var glance_side := 1.0
var quiet_scent := false
var quiet_touch := false
var resting_eyes: Node

func configure(rig: Skeleton3D) -> void:
	for index in rig.get_bone_count():
		match str(rig.get_bone_name(index)).replace("_", "."):
			"Head": head = index
			"Neck": neck = index
			"Tail0", "Tail.0": tail = index

static func after_release(area: Node, player: Node3D) -> void:
	if not is_instance_valid(area) or not is_instance_valid(player):
		return
	var body := area.get_parent() as Node3D
	if body != null and body.is_visible_in_tree() and body.care_pose != null:
		body.care_pose._attend_after_release(body, player)

func _attend_after_release(body: Node3D, player: Node3D) -> void:
	var rig := get_skeleton()
	if head < 0 or rig == null or kind != "":
		return
	var eye := rig.to_global(rig.get_bone_global_pose(head).origin)
	var settings: Node = body.game.input_router.settings_manager
	var harness := body.get_parent().get_node_or_null("BrackenRescueProps/DiscardedTravellingHarness") as MeshInstance3D
	var spare_motion := settings != null and bool(settings.settings.get("reduced_motion", false))
	var glance_only := spare_motion or harness == null or harness.mesh == null or not harness.is_visible_in_tree()
	kael_look = _look_angles(body, player.global_position + Vector3.UP * 0.9 - eye)
	strap_look = Vector2.INF
	if not glance_only:
		strap_look = _look_angles(body, harness.to_global(harness.get_aabb().get_center()) - eye)
	if spare_motion:
		kael_look *= 0.44
	pose("released", 1.15 if glance_only else 2.0)
	look_body = body

func follow_scent(body: Node3D, mark: Node3D, seconds: float) -> void:
	pose("scent", seconds)
	look_body = body
	return_glance = bool(mark.get_meta("saga_scent", false)) or str(mark.interaction_id) == "tracks"
	var settings: Node = body.game.input_router.settings_manager
	quiet_scent = settings != null and bool(settings.settings.get("reduced_motion", false))
	var to_clue := (mark.global_position - body.global_position).slide(Vector3.UP)
	var player: Node3D = body.game.player
	var to_kael := (player.global_position - body.global_position).slide(Vector3.UP)
	var side := to_clue.cross(to_kael).y
	glance_side = -1.0 if side < -0.001 else 1.0

func _look_angles(body: Node3D, offset: Vector3, yaw_limit := 0.58, rear_side := 0.0) -> Vector2:
	var forward := -body.global_basis.z
	var flat := Vector3(offset.x, 0.0, offset.z)
	var yaw := 0.0
	if flat.length_squared() > 0.0001:
		yaw = forward.slide(Vector3.UP).signed_angle_to(flat, Vector3.UP)
	if rear_side != 0.0 and absf(yaw) > 2.6:
		yaw = rear_side * absf(yaw)
	return Vector2(clampf(yaw, -yaw_limit, yaw_limit), clampf(atan2(offset.y, flat.length()), -0.39, 0.35))

func pose(action: String, seconds: float) -> void:
	clear()
	kind = action
	elapsed = 0.0
	duration = maxf(seconds, 0.1)

func settle_for_rest(body: Node3D, seconds: float) -> void:
	pose("rest", seconds)
	look_body = body
	if ground_rest == null:
		var fitted := GroundRest.new()
		if fitted.fit(get_skeleton(), body.visual): ground_rest = fitted
	var preferences: Node = body.game.input_router.settings_manager
	quiet_rest = is_instance_valid(preferences) and bool(preferences.settings.get("reduced_motion", false))
	if ground_rest != null and is_instance_valid(body.visual):
		resting_flanks = RestingFlanks.fit(body.visual)
		resting_eyes = body.visual.find_child("BrackensJawHollow",true,false)
		if is_instance_valid(resting_eyes): resting_eyes.use_sleeping_lids(true)

func welcome_hand(body: Node3D, seconds: float) -> void:
	pose("pet", seconds)
	look_body = body
	resting_eyes = null
	var preferences: Node = body.game.input_router.settings_manager
	quiet_touch = is_instance_valid(preferences) and bool(preferences.settings.get("reduced_motion", false))

func clear() -> void:
	if is_instance_valid(resting_flanks): resting_flanks.hide()
	if is_instance_valid(resting_eyes):
		resting_eyes.set_lid_settle(0.0)
		resting_eyes.hush()
		if kind == "rest": resting_eyes.use_sleeping_lids(false)
	resting_eyes = null
	kind = ""
	look_body = null

func _process_modification() -> void:
	var rig := get_skeleton()
	if kind == "" or rig == null:
		return
	if kind == "rest" and ground_rest != null and is_instance_valid(look_body):
		if not look_body.care_started or look_body.care_kind != "rest" or not look_body.is_visible_in_tree():
			clear()
			return
		var progress := clampf(float(look_body.care_elapsed)/duration,0.,1.)
		ground_rest.perform(progress, quiet_rest)
		if is_instance_valid(resting_flanks): resting_flanks.rest(progress,quiet_rest)
		if is_instance_valid(resting_eyes):
			# His chin settles first. Both eyes open before his legs untuck.
			var closed := smoothstep(.32,.54,progress)*(1.-smoothstep(.70,.82,progress))
			resting_eyes.set_lid_settle(1. if quiet_rest else closed)
			resting_eyes.resonate(look_body, progress >= .40, 1.-smoothstep(.75,.90,progress), quiet_rest)
		return
	elapsed += get_process_delta_time()
	var blend := minf(clampf(elapsed / 0.3, 0.0, 1.0), clampf((duration - elapsed) / 0.35, 0.0, 1.0))
	if elapsed >= duration:
		clear()
		return
	if kind == "released":
		_release_glance(rig)
		return
	if kind == "scent":
		_track_scent(rig, blend)
		return
	if kind == "pet" and head >= 0 and is_instance_valid(look_body) and is_instance_valid(look_body.game.player):
		var hand: Node = look_body.game.player.player_equipment_pose_view.bracken_hand
		if is_instance_valid(hand) and not hand.is_queued_for_deletion():
			_take_offered_hand(rig, hand)
			return
	var pitch := 0.10
	var tilt := 0.0
	var wag := 0.0
	match kind:
		"pet":
			tilt = sin(elapsed * 2.2) * 0.10
			wag = sin(elapsed * 8.0) * 0.22
		"feed":
			pitch = 0.22 + sin(elapsed * 7.0) * 0.035
			wag = sin(elapsed * 5.0) * 0.10
		"rest": pitch = 0.13 + sin(elapsed * 1.4) * 0.018
		"sniff": pitch = 0.25 + sin(elapsed * 5.0) * 0.025
	if head >= 0:
		rig.set_bone_pose_rotation(head, rig.get_bone_pose_rotation(head) * Quaternion.from_euler(Vector3(pitch, 0.0, tilt) * blend))
	if neck >= 0:
		rig.set_bone_pose_rotation(neck, rig.get_bone_pose_rotation(neck) * Quaternion(Vector3.RIGHT, pitch * 0.25 * blend))
	if tail >= 0:
		rig.set_bone_pose_rotation(tail, rig.get_bone_pose_rotation(tail) * Quaternion(Vector3.FORWARD, wag * blend))

func _take_offered_hand(rig: Skeleton3D, hand: Node) -> void:
	# His first movement is his own. He watches the offered hand and lifts
	# his muzzle; its unplated underside comes down gently into Kael's palm.
	if not look_body.care_started or look_body.care_kind != "pet": return
	var clock := clampf(float(look_body.care_elapsed) / duration, 0.0, 1.0)
	var welcome := smoothstep(.03, .28, clock) * (1.0 - smoothstep(.80, 1.0, clock))
	var settle := smoothstep(.35, .53, clock) * (1.0 - smoothstep(.80, .97, clock))
	if hand.at_contact():
		if not is_instance_valid(resting_eyes):
			resting_eyes = look_body.visual.find_child("BrackensJawHollow", true, false)
		if is_instance_valid(resting_eyes):
			var ease := smoothstep(.48, .62, clock) * (1.0 - smoothstep(.68, .81, clock))
			resting_eyes.set_lid_settle(ease)
	elif is_instance_valid(resting_eyes):
		resting_eyes.set_lid_settle(0.0)
	if is_instance_valid(resting_eyes):
		var pressure := 1.-smoothstep(.71,.83,clock)
		resting_eyes.resonate(look_body, hand.at_contact(), pressure, quiet_touch)
	var angle := Vector2.ZERO
	var pad: Vector3 = hand.contact_point()
	if pad.is_finite():
		var eye := rig.to_global(rig.get_bone_global_pose(head).origin)
		angle = _look_angles(look_body, pad - eye, .32)
	var amount := .57 if quiet_touch else 1.0
	var look := Vector2(angle.x * .42 * welcome, .16 * welcome - .082 * settle) * amount
	if neck >= 0: _turn_toward(rig, neck, look_body, look * .32)
	_turn_toward(rig, head, look_body, look * .68)
	if tail >= 0 and not quiet_touch:
		var sweep := sin(PI * smoothstep(.24, .82, clock)) * .14
		rig.set_bone_pose_rotation(tail, rig.get_bone_pose_rotation(tail) * Quaternion(Vector3.FORWARD, sweep))


func _release_glance(rig: Skeleton3D) -> void:
	var body := look_body
	if not is_instance_valid(body) or body.placement_pending or body.sheltering or body.care_kind != "" or body.command != "wait" or body.scent_remaining > 0.0 or body.trial_direction.is_finite():
		clear()
		return
	var game: Node = body.game
	if not game.input_router.is_gameplay_context() or game.zone_root != body.get_parent() or game._story_has_active_combat():
		clear()
		return
	var look := kael_look * smoothstep(0.0, 0.38, elapsed)
	if strap_look.is_finite():
		var dip := strap_look * smoothstep(0.0, 0.38, elapsed)
		look = dip.lerp(kael_look, smoothstep(0.48, 1.12, elapsed))
	look *= 1.0 - smoothstep(duration - 0.48, duration, elapsed)
	_turn_toward(rig, head, body, look)

func _track_scent(rig: Skeleton3D, blend: float) -> void:
	var body := look_body
	if not is_instance_valid(body) or head < 0 or body.scent_target == null or body.scent_remaining <= 0.0:
		clear()
		return
	var mark := body.scent_target.get_ref() as Node3D
	if not is_instance_valid(mark):
		clear()
		return
	var eye := rig.to_global(rig.get_bone_global_pose(head).origin)
	var look := _look_angles(body, mark.global_position - eye)
	if not quiet_scent:
		# A single sweep follows the scrape before the chin comes back up.
		look.x += 0.14 * sin(TAU * smoothstep(0.20, 1.14, elapsed))
		look.y = minf(look.y, -0.24)
	if return_glance:
		var player: Node3D = body.game.player
		var toward_player := _look_angles(body, player.global_position + Vector3.UP * 0.90 - eye, 0.94, glance_side)
		look = look.lerp(toward_player, smoothstep(1.05, 1.88, elapsed))
	look *= blend * (0.58 if quiet_scent else 1.0)
	if neck >= 0:
		_turn_toward(rig, neck, body, look * 0.36)
		look *= 0.64
	_turn_toward(rig, head, body, look)

func _turn_toward(rig: Skeleton3D, bone: int, body: Node3D, look: Vector2) -> void:
	# The neck and head have oblique hinge axes on the Hearthscale skeleton.
	var frame := (rig.global_basis * rig.get_bone_global_pose(bone).basis).orthonormalized().get_rotation_quaternion()
	var pitch_axis := body.global_basis.x.normalized().rotated(Vector3.UP, look.x)
	var turn := Quaternion(pitch_axis, look.y) * Quaternion(Vector3.UP, look.x)
	var local_turn := frame.inverse() * turn * frame
	rig.set_bone_pose_rotation(bone, (rig.get_bone_pose_rotation(bone) * local_turn).normalized())
