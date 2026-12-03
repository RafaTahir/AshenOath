extends SkeletonModifier3D

## Flour transfers to the same left-hand print that is painted into C11's apron.
const Fit = preload("res://scripts/models/nessa_apron_wipe_contacts.gd")
const IK = preload("res://scripts/views/character_arm_ik.gd")
const ACTION := &"NessaWipesHerApron"

var life: Node
var person: Node3D
var driver: Node
var rig: Skeleton3D
var body: MeshInstance3D
var arm: Dictionary
var palm_frame: Basis
var heel: Array
var fingers: Array
var right_shoulder: int
var cycle: int
var sockets: Array[BoneAttachment3D] = []
var open_digits := PackedInt32Array()


static func after_baking(world: Node, actor: Node3D) -> void:
	if not is_instance_valid(world.player) or actor.global_position.distance_squared_to(world.player.global_position) > 81.: return
	for entry: Dictionary in world.actors:
		if entry.node != actor or entry.profile.get("activity", "") != "bake": continue
		var animation: Node = entry.driver
		if not is_instance_valid(animation) or not is_instance_valid(animation.life_modifier) or animation.life_modifier.activity != "bake": return
		var samples: Dictionary = animation.life_modifier.last_contact_samples
		var touch: Dictionary = samples.get("left", {})
		var clock: Dictionary = animation.life_motion_sample()
		if clock.is_empty() or int(touch.get("cycle", -1)) != int(clock.cycle) or float(touch.get("error", INF)) > .06: return
		# Leave the other strokes to her ordinary working rhythm, including
		# the first stroke after returning from a conversation.
		if Time.get_ticks_msec() < int(entry.get("next_apron_wipe", -1)): return
		entry.next_apron_wipe = Time.get_ticks_msec() + 13500
		var start := _start.bind(weakref(world), weakref(actor), weakref(animation), int(clock.cycle))
		start.call_deferred()
		return


static func _start(source: WeakRef, baker: WeakRef, movement: WeakRef, stroke: int) -> void:
	var owner: Node = source.get_ref()
	var actor: Node3D = baker.get_ref()
	var motion: Node = movement.get_ref()
	if not is_instance_valid(owner) or not is_instance_valid(actor) or not is_instance_valid(motion): return
	var skeleton: Skeleton3D = motion.get_skeleton()
	if not is_instance_valid(skeleton) or skeleton.has_node(NodePath(ACTION)): return
	var model := actor.find_child("C11_MotionFittedAssembly", true, false) as MeshInstance3D
	if model == null or model.get_node_or_null(model.skeleton) != skeleton: return
	var wipe := new()
	wipe.name = ACTION
	wipe.life = owner
	wipe.person = actor
	wipe.driver = motion
	wipe.rig = skeleton
	wipe.body = model
	wipe.cycle = stroke
	if not wipe._fit() or not wipe._available():
		wipe.free()
		return
	skeleton.add_child(wipe)


func _fit() -> bool:
	arm = IK.bind_gripping_hand(rig, "l", -1.)
	right_shoulder = rig.find_bone(&"upperarm_r")
	if arm.is_empty() or right_shoulder < 0: return false
	heel = _bind_cloth(Fit.HEEL)
	fingers = _bind_cloth(Fit.FINGERS)
	if heel.is_empty() or fingers.is_empty(): return false
	var outward := Fit.PALM_OUT.normalized()
	var direction: Vector3 = (arm.frame as Basis).y.slide(outward).normalized()
	palm_frame = Basis(direction.cross(outward), direction, outward)
	for slot: Node in rig.get_children():
		if slot is BoneAttachment3D and (slot.bone_name == &"hand_l" or slot.bone_idx == int(arm.hand)):
			sockets.append(slot)
	for digit: String in ["index", "middle", "ring", "pinky"]:
		for index in range(1, 4):
			var bone := rig.find_bone("%s_0%d_l" % [digit, index])
			if bone >= 0: open_digits.append(bone)
	return true


func _bind_cloth(source: Array) -> Array:
	var bound := []
	for row: Array in source:
		var idx := rig.find_bone(row[0])
		if idx < 0: return []
		bound.append([idx,row[1],row[2],row[3]])
	return bound


func _cloth(bound: Array) -> PackedVector3Array:
	var position := Vector3.ZERO
	var outward := Vector3.ZERO
	for row: Array in bound:
		var bone := rig.global_transform * rig.get_bone_global_pose(row[0])
		position += (bone * Vector3(row[1])) * float(row[3])
		outward += (bone.basis.inverse().transposed() * Vector3(row[2])) * float(row[3])
	return PackedVector3Array([position, outward.normalized()])


func _available() -> bool:
	if not is_instance_valid(life) or not life.is_inside_tree() or life.get_tree().paused or not is_instance_valid(life.host) or life.host.current_zone_id != "greyfen": return false
	if not is_instance_valid(person) or not person.is_visible_in_tree() or life.Presence.protected(person): return false
	if not is_instance_valid(driver) or driver.dead or driver.distance_suspended or driver.story_dialogue_active or driver.has_active_action(): return false
	if not is_instance_valid(driver.life_modifier) or driver.life_modifier.activity != "bake" or not body.is_visible_in_tree() or body.layers == 0: return false
	for socket: BoneAttachment3D in sockets:
		if not is_instance_valid(socket) or not socket.is_visible_in_tree(): continue
		for raw: Node in socket.find_children("*","GeometryInstance3D",true,false):
			var held := raw as GeometryInstance3D
			if held.is_visible_in_tree() and held.layers != 0: return false
	return true


func _retire() -> void:
	active = false
	queue_free()


func _process_modification() -> void:
	if not _available():
		_retire()
		return
	var clock: Dictionary = driver.life_motion_sample()
	if int(clock.get("cycle", -1)) != cycle or float(clock.phase) >= .985:
		_retire()
		return
	var phase := float(clock.phase)
	var amount := smoothstep(.615, .748, phase) * (1. - smoothstep(.877, .982, phase))
	if amount <= .0001: return
	var start := _cloth(heel)
	var end := _cloth(fingers)
	var sweep := smoothstep(.747, .867, phase)
	var normal := start[1].slerp(end[1], sweep)
	var direction := start[0].direction_to(end[0]).slide(normal).normalized()
	if direction.is_zero_approx(): return
	var palm_out := -normal
	var wrist_basis := Basis(direction.cross(palm_out), direction, palm_out) * palm_frame.transposed()
	var wrist := rig.global_transform * rig.get_bone_global_pose(int(arm.hand))
	var target := start[0].lerp(end[0], sweep) + normal * .0015 - wrist_basis * (Fit.PALM * wrist.basis.get_scale().abs())
	var shoulder := IK.world(rig, int(arm.upper))
	var elbow := IK.world(rig, int(arm.lower))
	if shoulder.distance_to(target) > shoulder.distance_to(elbow) + elbow.distance_to(wrist.origin) - .003: return
	var right := shoulder.direction_to(IK.world(rig,right_shoulder)).slide(Vector3.UP).normalized()
	var approach := wrist.origin.lerp(target, amount) + normal * (.026 * sin(PI * amount))
	var pole := shoulder.direction_to(elbow).lerp((-right * .68 + Vector3.DOWN * .73).normalized(), amount)
	IK.solve(rig, arm, approach, right, wrist.basis.orthonormalized().slerp(wrist_basis,amount), pole, 1.)
	for joint in open_digits:
		var rest := rig.get_bone_rest(joint).basis.orthonormalized().get_rotation_quaternion()
		rig.set_bone_pose_rotation(joint, rig.get_bone_pose_rotation(joint).slerp(rest, amount * .92))
