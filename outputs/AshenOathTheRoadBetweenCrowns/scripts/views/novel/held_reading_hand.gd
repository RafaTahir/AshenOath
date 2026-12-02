extends SkeletonModifier3D

const IK = preload("res://scripts/views/character_arm_ik.gd")

signal lost_contact

var rig: Skeleton3D
var arm := {"side":-1.0}
var right := Vector3.ZERO
var lens := Vector3.ZERO
var grip := Vector3.ZERO
var hand_to_grip := Vector3.ZERO
var wrist := Basis.IDENTITY
var sheet_frame := Transform3D.IDENTITY

func fit_player(player: Node3D) -> bool:
	var loadout: Node = player.equipment_loadout
	if not is_instance_valid(loadout) or loadout.is_transitioning() or loadout.bow_drawn: return false
	if player.has_node("NovelBurden"): return false
	var driver: Node = player.animation_driver
	if not is_instance_valid(driver) or not driver.is_valid(): return false
	return fit(driver)

func mount(stage: Node3D) -> void:
	rig.add_child(self)
	var skip := Callable(stage.get_parent(), "skip")
	rig.tree_exiting.connect(skip, CONNECT_ONE_SHOT | CONNECT_DEFERRED)
	lost_contact.connect(skip, CONNECT_ONE_SHOT | CONNECT_DEFERRED)
	stage.tree_exiting.connect(_retire.bind(skip), CONNECT_ONE_SHOT)

func _retire(skip: Callable) -> void:
	active = false
	if is_instance_valid(rig) and rig.tree_exiting.is_connected(skip): rig.tree_exiting.disconnect(skip)
	if lost_contact.is_connected(skip): lost_contact.disconnect(skip)
	queue_free()

func fit(driver: Node) -> bool:
	rig = driver.get_skeleton()
	if not is_instance_valid(rig) or not rig.is_visible_in_tree(): return false
	for joint: String in ["upperarm", "lowerarm", "hand", "index_01", "middle_01", "pinky_01", "thumb_02", "index_02"]:
		var i := rig.find_bone(joint + "_l")
		if i < 0: return false
		arm[joint] = i
	arm.upper = arm.upperarm
	arm.lower = arm.lowerarm
	var other := rig.find_bone("upperarm_r")
	if other < 0: return false
	# A held prop has prior claim on Kael’s left palm.
	for child: Node in rig.get_children():
		var socket := child as BoneAttachment3D
		if socket == null or socket.bone_name != &"hand_l": continue
		for raw: Node in socket.find_children("*", "GeometryInstance3D", true, false):
			var visible_item := raw as GeometryInstance3D
			if visible_item.layers != 0 and visible_item.is_visible_in_tree(): return false
	var shoulder := IK.world(rig, arm.upper)
	var elbow := IK.world(rig, arm.lower)
	var length := shoulder.distance_to(elbow) + elbow.distance_to(IK.world(rig, arm.hand))
	right = (IK.world(rig, other) - shoulder).slide(Vector3.UP).normalized()
	var forward: Vector3 = driver.get_visible_forward().slide(right).slide(Vector3.UP).normalized()
	if length < 0.2 or right.is_zero_approx() or forward.is_zero_approx(): return false
	lens = (forward * 0.52 - right).normalized()
	var sheet_basis := Basis.looking_at(-lens, Vector3.UP) * Basis(Vector3.RIGHT, deg_to_rad(32.0))
	grip = shoulder + forward * length * 0.47 - right * length * 0.09 - Vector3.UP * length * 0.45
	sheet_frame = Transform3D(sheet_basis, grip + sheet_basis * Vector3(0.033, 0.001, 0.073))
	var local := rig.get_bone_global_rest(arm.hand).affine_inverse()
	var knuckle := local * rig.get_bone_global_rest(arm.middle_01).origin
	var lengthwise := knuckle.normalized()
	var radial := (local.basis * (rig.get_bone_global_rest(arm.index_01).origin - rig.get_bone_global_rest(arm.pinky_01).origin)).slide(lengthwise).normalized()
	if radial.is_zero_approx() or lengthwise.is_zero_approx(): return false
	var local_axes := Basis(radial, lengthwise, radial.cross(lengthwise))
	var fingers := sheet_basis.z
	var palm_normal := -sheet_basis.y
	wrist = Basis(fingers.cross(palm_normal), fingers, palm_normal) * local_axes.inverse()
	hand_to_grip = local * rig.get_bone_global_rest(arm.index_02).origin.lerp(rig.get_bone_global_rest(arm.thumb_02).origin, 0.5)
	return true

func _process_modification() -> void:
	var scale_at_wrist := (rig.global_basis * rig.get_bone_global_pose(arm.hand).basis).get_scale().abs()
	var goal := grip - wrist * (scale_at_wrist * hand_to_grip)
	var solved := IK.solve(rig, arm, goal, right, wrist, -right * 0.6 + Vector3.DOWN, 1.0)
	if not solved.is_finite() or solved.distance_squared_to(goal) > 0.0025:
		active = false
		lost_contact.emit()
