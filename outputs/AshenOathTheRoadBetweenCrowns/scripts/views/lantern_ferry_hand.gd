extends Node3D
## The summer grain-boat hand on the first public load. The boat owns the
## clock and both banks own the ends of the line. This figure has no simulation.

const Arm = preload("res://scripts/views/character_arm_ik.gd")
const RADIUS := 0.016
const ACTIVE := &"first_load_haul_in_use"
var rig: Skeleton3D
var left: Dictionary
var right: Dictionary
var rest: Dictionary = {}
var spine := -1
var neck := -1
var working_center := Vector3.ZERO
var haul: Node3D
var original_span: MeshInstance3D
var west := Vector3.ZERO
var east := Vector3.ZERO
var lengths: Array[MeshInstance3D] = []
var restore_rig := false
var last_still := false
var previous_pose := -1.0
var hand_west := Vector3.ZERO
var hand_east := Vector3.ZERO

static func board(game, boat: Node3D):
	if not is_instance_valid(boat): return null
	var hauling := boat.get_node_or_null("../HaulRig") as Node3D
	if not is_instance_valid(hauling): return null
	var hand := new()
	hand.name = "FirstLoadFerryHand"
	boat.add_child(hand)
	if not hand._fit(game, hauling):
		hand.free()
		return null
	return hand

func _fit(game, hauling: Node3D) -> bool:
	# Find the original single horizontal span, including in previously packed
	# region scenes. Its two ends are the actual hauling posts, not the guide.
	for part in hauling.get_children():
		if part is MeshInstance3D and part.mesh is BoxMesh:
			var size: Vector3 = part.mesh.size
			if size.x > 3.0 and size.y < 0.1:
				original_span = part
				west = hauling.to_local(part.to_global(Vector3.LEFT * size.x * 0.5))
				east = hauling.to_local(part.to_global(Vector3.RIGHT * size.x * 0.5))
				break
	if original_span == null: return false
	var body: Node3D = game._make_role_visual("villager_human", "characters", Vector3.ONE)
	if body == null: return false
	var stance := Node3D.new()
	stance.position = Vector3(0.17, 0.24, 0.46)
	add_child(stance)
	stance.add_child(body)
	preload("res://scripts/views/lantern_ferrymans_beard.gd").attach(body)
	game._configure_npc_animation(body, "first_load_ferry_hand")
	var driver = body.get_node_or_null("CharacterAnimationDriver")
	if driver == null or not driver.is_valid(): return false
	driver.set_external_tick(true)
	driver.sample_pose()
	rig = driver.get_skeleton()
	if rig == null: return false
	var front: Vector3 = driver.get_visible_forward()
	if front.is_zero_approx(): return false
	stance.rotate_y(front.signed_angle_to(global_basis.z.normalized(), global_basis.y.normalized()))
	left = Arm.bind_gripping_hand(rig, "l", -1.0)
	right = Arm.bind_gripping_hand(rig, "r", 1.0)
	if left.is_empty() or right.is_empty(): return false
	var shoulder := Arm.world(rig, right.upper)
	var elbow := Arm.world(rig, right.lower)
	var reach := shoulder.distance_to(elbow) + elbow.distance_to(Arm.world(rig, right.hand))
	if reach < 0.3: return false
	working_center = to_local(shoulder.lerp(Arm.world(rig, left.upper), 0.5))
	working_center += Vector3(0.0, -reach * 0.56, reach * 0.52)
	spine = rig.find_bone("spine_01")
	neck = rig.find_bone("neck_01")
	for bone: int in [spine, neck]:
		if bone >= 0: rest[bone] = rig.get_bone_pose_rotation(bone)
	for arm in [left, right]:
		for bone: int in [arm.upper, arm.lower, arm.hand, rig.find_bone("thumb_01_" + str(arm.suffix)), rig.find_bone("thumb_02_" + str(arm.suffix))]:
			if bone >= 0: rest[bone] = rig.get_bone_pose_rotation(bone)
	haul = hauling
	restore_rig = haul.visible
	haul.add_to_group(ACTIVE)
	haul.show()
	original_span.hide()
	var cord := CylinderMesh.new()
	cord.top_radius = RADIUS
	cord.bottom_radius = RADIUS
	cord.height = 1.0
	cord.radial_segments = 10
	cord.rings = 0
	for i in 3:
		var length := MeshInstance3D.new()
		length.mesh = cord
		length.material_override = original_span.get_active_material(0)
		add_child(length)
		lengths.append(length)
	return true

func advance(progress: float, reduced: bool) -> void:
	# Unhurried pulls, with both hands planted through the midstream
	# pulse and the last approach. Reset one grip at a time.
	var clock := 1.5 * smoothstep(0.0, 0.44, progress) + 2.0 * smoothstep(0.56, 0.95, progress)
	var phase := 0.50 if reduced else fposmod(clock, 1.0)
	var pose_changed := not is_equal_approx(previous_pose, phase) or reduced != last_still
	var draw := smoothstep(0.03, 0.53, phase)
	var west_return := smoothstep(0.55, 0.77, phase)
	var east_return := smoothstep(0.77, 0.99, phase)
	var west_lift := sin(PI * west_return)
	var east_lift := sin(PI * east_return)
	var bank_w := to_local(haul.to_global(west))
	var bank_e := to_local(haul.to_global(east))
	var hand_w := working_center + Vector3(-0.17 + 0.09 - 0.22 * (draw - west_return), 0, 0)
	var hand_e := working_center + Vector3(0.15 + 0.09 - 0.22 * (draw - east_return), 0, 0)
	hand_w.x = maxf(hand_w.x, bank_w.x + 0.03)
	hand_e.x = minf(hand_e.x, bank_e.x - 0.03)
	# An open hand slides up and over the rope. With only the other hand
	# bearing weight the free length runs straight to its bank mooring.
	var released_w := bank_w.lerp(hand_e, inverse_lerp(bank_w.x, hand_e.x, hand_w.x))
	var released_e := hand_w.lerp(bank_e, inverse_lerp(hand_w.x, bank_e.x, hand_e.x))
	hand_w = hand_w.lerp(released_w, west_lift)
	hand_e = hand_e.lerp(released_e, east_lift)
	if pose_changed:
		for bone: int in rest: rig.set_bone_pose_rotation(bone, rest[bone])
		_tip(spine, Vector3.RIGHT, 0.14)
		_tip(spine, Vector3.BACK, lerpf(-0.060, 0.105, draw - 0.5 * (east_return + west_return)))
		_tip(neck, Vector3.RIGHT, 0.12)
		var along := (global_basis * hand_w.direction_to(hand_e)).normalized()
		var across := (Arm.world(rig, right.upper) - Arm.world(rig, left.upper)).slide(Vector3.UP).normalized()
		var offset_w := Vector3(0, 0.060, -0.026) * west_lift
		var offset_e := Vector3(0, 0.060, -0.026) * east_lift
		var w := Arm.wrap_hand(rig, right, to_global(hand_w + offset_w), along, across, global_basis.z.normalized(), RADIUS, 1.0 - 0.73 * west_lift)
		var e := Arm.wrap_hand(rig, left, to_global(hand_e + offset_e), along, across, global_basis.z.normalized(), RADIUS, 1.0 - 0.73 * east_lift)
		if w.is_finite(): hand_w = to_local(w) - offset_w
		if e.is_finite(): hand_e = to_local(e) - offset_e
	else:
		hand_w = hand_west
		hand_e = hand_east
	hand_west = hand_w
	hand_east = hand_e
	_set_length(0, bank_w, hand_w)
	_set_length(1, hand_w, hand_e)
	_set_length(2, hand_e, bank_e)
	last_still = reduced
	previous_pose = phase

func _tip(bone: int, axis: Vector3, angle: float) -> void:
	if bone < 0: return
	var parent_basis := (rig.global_basis * rig.get_bone_global_pose(rig.get_bone_parent(bone)).basis).orthonormalized()
	var local_axis := (parent_basis.inverse() * global_basis * axis).normalized()
	rig.set_bone_pose_rotation(bone, Quaternion(local_axis, angle) * rig.get_bone_pose_rotation(bone))

func _set_length(index: int, a: Vector3, b: Vector3) -> void:
	var segment := lengths[index]
	var length := a.distance_to(b)
	segment.visible = length > 0.001
	if segment.visible:
		var frame := Basis(Quaternion(Vector3.UP, a.direction_to(b))).scaled_local(Vector3(1, length, 1))
		segment.transform = Transform3D(frame, (a + b) * 0.5)

func retire() -> void:
	if is_instance_valid(get_parent()): get_parent().remove_child(self)
	queue_free()

func _exit_tree() -> void:
	if is_instance_valid(original_span) and is_instance_valid(haul):
		original_span.show()
		haul.remove_from_group(ACTIVE)
		haul.visible = restore_rig
