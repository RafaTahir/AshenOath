extends SkeletonModifier3D

## The M15's Idle/Feed/Investigate clips own its jaw, throat and three sac
## shapes. Only the live Greyfen sighting adds this small turn of its head.
const Ecology = preload("res://scripts/models/ecology_response.gd")
const EYE_BEARING := 0.40 # The native pupil sits forward and outside its socket.

var habitat: Area3D
var motion: Ecology
var driver: Node
var game: Node
var head := -1
var attending := false
var near_eye_yaw := 0.0
var reduced := false


static func install(actor: Area3D, controller: Node, ecology: Ecology, host: Node) -> void:
	var rig := controller.get_skeleton() as Skeleton3D
	if rig == null:
		return
	var index := rig.find_bone("Head")
	if index < 0:
		return
	var gesture = rig.get_node_or_null("ReedBankAttention")
	if gesture == null:
		gesture = new()
		gesture.name = "ReedBankAttention"
		rig.add_child(gesture)
	# Rebind a retained visual to the current visit's ecology clock.
	gesture.habitat = actor
	gesture.head = index
	gesture.motion = ecology
	gesture.driver = controller
	gesture.game = host
	gesture.attending = false


func _process_modification() -> void:
	if motion == null or (motion.state != Ecology.State.ALERT and motion.state != Ecology.State.RETURN):
		attending = false
		return
	if not is_instance_valid(driver) or driver.dead or driver.distance_suspended or driver.action_active or driver.story_dialogue_active or driver.presentation_state != "ecology":
		attending = false
		return
	if not is_instance_valid(game) or not is_instance_valid(game.player) or not game.game_started or game.zone_transition_pending or not game.player.can_control or get_tree().paused:
		attending = false
		return
	if str(driver.observation_clip).get_file().to_lower() != motion.selected_clip().to_lower():
		return
	var skeleton := get_skeleton()
	if skeleton == null or not skeleton.is_visible_in_tree() or not is_instance_valid(habitat) or not is_instance_valid(game.zone_root) or not game.zone_root.is_ancestor_of(habitat):
		attending = false
		return
	var forward: Vector3 = driver.get_visible_forward()
	if forward.is_zero_approx():
		return
	var head_frame := skeleton.global_basis * skeleton.get_bone_global_pose(head).basis
	if not attending:
		if motion.state != Ecology.State.ALERT:
			return
		var position := skeleton.to_global(skeleton.get_bone_global_pose(head).origin)
		var direction: Vector3 = (game.player.global_position - position).slide(Vector3.UP)
		var bearing := forward.signed_angle_to(direction.normalized(), Vector3.UP) if direction.length_squared() > 0.0001 else 0.0
		# The nearer lateral eye already faces some way outside the muzzle.
		# Fix the bearing once, leaving the feet planted even if Kael moves.
		near_eye_yaw = signf(bearing) * clampf(absf(bearing) - EYE_BEARING, 0.0, 0.41)
		var settings: Node = game.input_router.settings_manager
		reduced = settings != null and bool(settings.settings.get("reduced_motion", false))
		attending = true

	var amount := smoothstep(0.0, 0.47 if reduced else 0.34, motion.elapsed)
	if motion.state == Ecology.State.RETURN:
		amount = 1.0 - smoothstep(0.04, float(motion.profile.settle), motion.elapsed)
	if amount <= 0.0:
		return
	if reduced:
		amount *= 0.42
	var yaw := near_eye_yaw * amount
	var right := forward.cross(Vector3.UP).normalized().rotated(Vector3.UP, yaw)
	var world_turn := Quaternion(right, 0.085 * amount) * Quaternion(Vector3.UP, yaw)
	var animated := head_frame.orthonormalized().get_rotation_quaternion()
	var local_turn := animated.inverse() * world_turn * animated
	skeleton.set_bone_pose_rotation(head, (skeleton.get_bone_pose_rotation(head) * local_turn).normalized())
