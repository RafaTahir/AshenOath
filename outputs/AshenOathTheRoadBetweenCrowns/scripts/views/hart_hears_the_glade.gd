extends SkeletonModifier3D

## The living glade witness offers the old road. Its original M08 idle owns
## the body throughout; the ears and antlers share the native Head binding.
const LABEL := &"HartHearsTheGlade"
const CHAIN := [&"Neck1", &"Neck2", &"Neck3", &"Head"]
const YAW_SHARES := [0.12, 0.22, 0.30, 0.36]
const BOW_DEGREES := [4.8, 6.8, 7.7, 5.9]
const CANT_SHARES := [0.05, 0.16, 0.28, 0.51]

var display: Node3D
var preferences: Node
var animation: Node
var rig: Skeleton3D
var joints := PackedInt32Array()
var fraction := 0.0
var previous_modes: Dictionary = {}
var retired := false


static func begin(witness: Node3D, settings: Node) -> Node:
	if not is_instance_valid(witness) or witness.name != &"WhiteHartWitnessDisplay": return null
	if not witness.is_inside_tree() or not witness.is_visible_in_tree() or witness.is_queued_for_deletion(): return null
	var driver := witness.find_child("HartWitnessAnimation", true, false)
	if driver == null or not driver.is_valid(): return null
	var skeleton := driver.get_skeleton() as Skeleton3D
	if skeleton == null or not witness.is_ancestor_of(skeleton): return null
	var previous = skeleton.get_node_or_null(NodePath(LABEL))
	if previous != null:
		if previous.display == witness and previous._standing(): return previous
		previous.retire()
	var pose := new()
	pose.name = LABEL
	pose.display = witness
	pose.preferences = settings
	pose.animation = driver
	pose.rig = skeleton
	if not pose._fit() or not pose._standing():
		pose.free()
		return null
	pose.process_mode = Node.PROCESS_MODE_ALWAYS
	skeleton.add_child(pose)
	pose._keep_ambient_clock()
	witness.visibility_changed.connect(pose._visibility_changed)
	witness.tree_exiting.connect(pose.retire, CONNECT_ONE_SHOT)
	return pose


func _fit() -> bool:
	var parent_bone := rig.find_bone(&"Torso3")
	if parent_bone < 0: return false
	for bone: StringName in CHAIN:
		var next := rig.find_bone(bone)
		if next < 0 or rig.get_bone_parent(next) != parent_bone: return false
		joints.append(next)
		parent_bone = next
	return true


func _standing() -> bool:
	if retired or not is_instance_valid(display) or not display.is_inside_tree() or not display.is_visible_in_tree() or display.is_queued_for_deletion(): return false
	if not is_instance_valid(rig) or not is_instance_valid(animation) or not animation.is_valid() or animation.get_skeleton() != rig: return false
	return not animation.dead and not animation.distance_suspended and not animation.externally_ticked and not animation.has_active_action() \
			and animation.grounded and animation.current_speed_mps < 0.06 and animation.requested_speed_ratio < 0.035 \
			and animation.locomotion_state == "idle" and animation.presentation_state == "" \
			and rig.process_mode != Node.PROCESS_MODE_DISABLED and animation.process_mode != Node.PROCESS_MODE_DISABLED


func _keep_ambient_clock() -> void:
	# Only the witness skeleton and its existing manual idle clock need to
	# process during a dialogue pause. Never restart a clip or advance twice.
	var owners: Array[Node] = [rig, animation]
	var timer := animation.manual_tick_timer as Timer
	if is_instance_valid(timer) and timer.process_mode == Node.PROCESS_MODE_PAUSABLE:
		owners.append(timer)
	for owner: Node in owners:
		if owner.process_mode == Node.PROCESS_MODE_ALWAYS: continue
		previous_modes[owner] = owner.process_mode
		owner.process_mode = Node.PROCESS_MODE_ALWAYS


func set_progress(progress: float) -> void:
	if retired or not is_finite(progress): return
	fraction = clampf(progress, 0., 1.)


func _process_modification_with_delta(_delta: float) -> void:
	if not _standing():
		retire()
		return
	var still := is_instance_valid(preferences) and bool(preferences.settings.get("reduced_motion", false))
	var t := 1.0 if still else fraction
	var turn := smoothstep(0.0, 0.26, t) * (1.0 - smoothstep(0.29, 0.57, t))
	var bow := smoothstep(0.43, 0.90, t)
	if turn <= 0.0001 and bow <= 0.0001: return
	# Axes from the animal's own standing neck, including imported orientation
	# and wrapper yaw. +X is its anatomical left in the native bind mesh.
	var roots := rig.global_transform * rig.get_bone_global_pose(joints[0])
	var crown := rig.global_transform * rig.get_bone_global_pose(joints[-1])
	var forward := (crown.origin - roots.origin).slide(Vector3.UP).normalized()
	if forward.is_zero_approx(): return
	var across := Vector3.UP.cross(forward).normalized()
	for i in joints.size():
		var yaw := deg_to_rad((11.5 * turn + 1.8 * bow) * float(YAW_SHARES[i]))
		var pitch := deg_to_rad(float(BOW_DEGREES[i]) * bow)
		var cant := deg_to_rad((-2.7 * turn - 0.7 * bow) * float(CANT_SHARES[i]))
		var world_turn := Basis(Vector3.UP, yaw) * Basis(across, pitch) * Basis(forward, cant)
		var joint := joints[i]
		var parent := rig.get_bone_parent(joint)
		var parent_basis := (rig.global_basis * rig.get_bone_global_pose(parent).basis).orthonormalized()
		var change := (parent_basis.inverse() * world_turn * parent_basis).orthonormalized().get_rotation_quaternion()
		rig.set_bone_pose_rotation(joint, (change * rig.get_bone_pose_rotation(joint)).normalized())


func _visibility_changed() -> void:
	if not _standing(): retire()


func _restore_clock() -> void:
	for owner in previous_modes:
		if is_instance_valid(owner) and owner.process_mode == Node.PROCESS_MODE_ALWAYS:
			owner.process_mode = previous_modes[owner]
	previous_modes.clear()


func _exit_tree() -> void:
	_restore_clock()


func retire() -> void:
	if retired: return
	retired = true
	active = false
	_restore_clock()
	if is_instance_valid(display) and display.visibility_changed.is_connected(_visibility_changed):
		display.visibility_changed.disconnect(_visibility_changed)
	if get_parent() != null: name = &"RetiringHartNeck"
	queue_free()
