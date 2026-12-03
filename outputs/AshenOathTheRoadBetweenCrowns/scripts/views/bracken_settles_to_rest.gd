extends RefCounted

## The original M13 Sleep lowers its head while its breast, legs and tail
## remain in the standing bind. Keep the living Idle beneath this rest.
## Sole landmarks are on the private companion skin, in native mesh metres.
const LEGS := [
	[&"Fore1_0", &"Fore1_1", Vector3(.5855,.0599,.3423)],
	[&"Fore-1_0", &"Fore-1_1", Vector3(-.5868,.0612,.3400)],
	[&"Hind1_0", &"Hind1_1", Vector3(.5484,.0292,-.2854)],
	[&"Hind-1_0", &"Hind-1_1", Vector3(-.5501,.0295,-.2876)]
]
const TUCK_START := [.15, .245, .025, .085]
const TAIL_CURL := [.28, .37, .41]
const TAIL_DROP := [.038, .035, .030]
const TIP_SOLE := Vector3(.0011,.0650,-1.8363)
var rig: Skeleton3D
var body := -1
var head := -1
var roots := PackedInt32Array()
var shins := PackedInt32Array()
var pads := PackedVector3Array()
var tail := PackedInt32Array()
var tail_tip := Vector3.ZERO
var planted := PackedVector3Array()
var tail_ends := PackedVector3Array()


func fit(skeleton: Skeleton3D, visual: Node3D) -> bool:
	if skeleton == null or not is_instance_valid(visual): return false
	var model := visual.find_child("M13_CompiledPrivateBody", true, false) as MeshInstance3D
	if model == null or model.skin == null or model.get_node_or_null(model.skeleton) != skeleton: return false
	rig = skeleton
	var bind := {}
	for i in model.skin.get_bind_count():
		var name_on_skin := model.skin.get_bind_name(i)
		var index := rig.find_bone(name_on_skin) if name_on_skin != &"" else model.skin.get_bind_bone(i)
		if index >= 0: bind[index] = model.skin.get_bind_pose(i)
	body = rig.find_bone(&"Body")
	head = rig.find_bone(&"Head")
	if body < 0 or head < 0 or rig.get_bone_parent(body) < 0: return false
	for leg: Array in LEGS:
		var hip := _joint(leg[0])
		var shin := _joint(leg[1])
		if hip < 0 or shin < 0 or not bind.has(shin) or rig.get_bone_parent(shin) != hip: return false
		roots.append(hip)
		shins.append(shin)
		var inverse_bind: Transform3D = bind[shin]
		pads.append(inverse_bind * (leg[2] as Vector3))
	for label in [&"Tail_0", &"Tail_1", &"Tail_2"]:
		var joint := _joint(label)
		if joint < 0 or not bind.has(joint): return false
		tail.append(joint)
	var terminal_bind: Transform3D = bind[tail[2]]
	tail_tip = terminal_bind * TIP_SOLE
	planted.resize(4)
	tail_ends.resize(3)
	return true


func _joint(label: StringName) -> int:
	var bone := rig.find_bone(label)
	if bone < 0: bone = rig.find_bone(str(label).replace("_", "."))
	if bone < 0: bone = rig.find_bone(str(label).replace("_", ""))
	return bone


func perform(fraction: float, reduced: bool) -> void:
	var t := clampf(fraction, 0., 1.)
	var weight := 1. if reduced else smoothstep(.015, .37, t) * (1. - smoothstep(.77, .97, t))
	if weight <= .00001: return
	var up := (rig.global_basis.inverse() * Vector3.UP).normalized()
	var left := (rig.get_bone_global_pose(roots[0]).origin - rig.get_bone_global_pose(roots[1]).origin).slide(up).normalized()
	if left.is_zero_approx(): return
	var forward := left.cross(up).normalized()
	for i in planted.size():
		planted[i] = rig.get_bone_global_pose(shins[i]) * pads[i]
	for i in tail.size():
		tail_ends[i] = _tail_end(i)

	# Hind feet take the weight first. Chest comes down between the forearms;
	# there are only ~5 cm of native clearance beneath the standing breast.
	var breast := 1. if reduced else smoothstep(.12, .46, t) * (1. - smoothstep(.75, .94, t))
	var parent_basis := rig.get_bone_global_pose(rig.get_bone_parent(body)).basis
	var sink := up * (.044 * weight) + forward * (.021 * weight)
	rig.set_bone_pose_position(body, rig.get_bone_pose_position(body) - parent_basis.inverse() * sink)
	_rotate(body, Quaternion(left, .036 * breast) * Quaternion(forward, -.015 * breast))
	for i in planted.size():
		var fore := i < 2
		var side := 1. if i % 2 == 0 else -1.
		var starts := float(TUCK_START[i])
		var phase := 1. if reduced else smoothstep(starts, starts + .19, t)
		var gathered := phase if reduced else phase * (1. - smoothstep(.75 + .017 * i, .97, t))
		var tuck := left * (-side * (.082 if fore else .10)) + forward * (-.033 if fore else .055)
		var target := planted[i] + tuck * gathered - up * ((.020 if fore else .003) * gathered)
		if not reduced:
			target += up * (.012 * sin(PI * gathered))
		_fold_leg(i, target)

	# Lay the tail around one flank while retaining each segment's actual
	# length and clearance. Bending only the root would sweep the tip high.
	for i in tail.size():
		var at := rig.get_bone_global_pose(tail[i]).origin
		var span := _tail_end(i) - at
		var length := span.length()
		if length < .001: continue
		var flat := span.slide(up).normalized()
		if flat.is_zero_approx(): continue
		var turn := float(TAIL_CURL[i]) * breast
		var height := clampf((tail_ends[i] - at).dot(up) - float(TAIL_DROP[i]) * breast, -length * .96, length * .96)
		var destination := flat.rotated(up, turn) * sqrt(maxf(0., length * length - height * height)) + up * height
		_aim(tail[i], span, destination)
	# Head folds after the breast has taken weight. Leave Jaw, eyelids and
	# the separate offered-hand/scent performances to their existing owners.
	_rotate(head, Quaternion(up, -.085 * breast) * Quaternion(left, .113 * breast))


func _fold_leg(i: int, pad_goal: Vector3) -> void:
	var start := rig.get_bone_global_pose(roots[i]).origin
	var knee := rig.get_bone_global_pose(shins[i]).origin
	var pad := rig.get_bone_global_pose(shins[i]) * pads[i]
	var first := knee.distance_to(start)
	var second := knee.distance_to(pad)
	var toward := pad_goal - start
	if first < .001 or second < .001 or toward.length_squared() < .00001: return
	var axis := toward.normalized()
	var pole := (knee - start).slide(axis).normalized()
	if pole.is_zero_approx(): return
	var reach := clampf(toward.length(), absf(first - second) + .0001, first + second - .0001)
	var along := (first * first - second * second + reach * reach) / (2. * reach)
	var bend := sqrt(maxf(0., first * first - along * along))
	_aim(roots[i], knee - start, axis * along + pole * bend)
	var lower := rig.get_bone_global_pose(shins[i])
	_aim(shins[i], lower * pads[i] - lower.origin, pad_goal - lower.origin)


func _tail_end(i: int) -> Vector3:
	if i < 2: return rig.get_bone_global_pose(tail[i + 1]).origin
	return rig.get_bone_global_pose(tail[i]) * tail_tip


func _aim(joint: int, from: Vector3, toward: Vector3) -> void:
	if from.length_squared() < .000001 or toward.length_squared() < .000001: return
	_rotate(joint, Quaternion(from.normalized(), toward.normalized()))


func _rotate(joint: int, turn: Quaternion) -> void:
	var parent := rig.get_bone_parent(joint)
	var parent_frame := rig.get_bone_global_pose(parent).basis.orthonormalized().get_rotation_quaternion()
	rig.set_bone_pose_rotation(joint, (parent_frame.inverse() * turn * parent_frame * rig.get_bone_pose_rotation(joint)).normalized())
