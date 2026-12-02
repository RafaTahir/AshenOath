extends Node3D
## Three living soldiers seen from the road. The witness can distinguish a
## raised hand and the men closing on it without identifying anybody's face.

const Arm = preload("res://scripts/views/character_arm_ik.gd")
const ROLE := "castle_guard_human"
var soldiers: Array[Node3D] = []
var rigs: Array[Skeleton3D] = []
var arms: Array[Array] = []
var shadow_arms: Array[Array] = []
var has_cast := false

func stage(helper: Node) -> void:
	var path: String = helper.role_resource_path(ROLE, true) if is_instance_valid(helper) else ""
	has_cast = not path.is_empty() and ResourceLoader.exists(path)
	for id: String in ["Halvern", "LeftEscort", "RightEscort"]:
		var foot := Node3D.new()
		foot.name = id
		add_child(foot)
		soldiers.append(foot)
		if has_cast and not _dress_soldier(foot, helper): has_cast = false
	if not has_cast:
		# All three figures must belong to the same memory. In an unmounted
		# region, their helmet, cuff and hand profiles fall across the gate.
		rigs.clear()
		arms.clear()
		for i in soldiers.size():
			for child: Node in soldiers[i].get_children(): child.free()
			_draw_shadow(soldiers[i], i)

func focus() -> Vector3:
	return Vector3(0, 1.085, .72) if has_cast else Vector3(0, .96, .19)

func _dress_soldier(foot: Node3D, helper: Node) -> bool:
	var visual: Node3D = helper.spawn_visual_role(ROLE, "characters")
	if visual == null: return false
	foot.add_child(visual)
	# These are anonymous living uniformed figures, seen from behind. Pose
	# only this shot's skeleton and leave all resident performers in place.
	visual.rotation.y = PI
	var rig: Skeleton3D
	if visual is Skeleton3D: rig = visual as Skeleton3D
	else:
		var skeletons := visual.find_children("*", "Skeleton3D", true, false)
		if not skeletons.is_empty(): rig = skeletons[0] as Skeleton3D
	if rig == null: return false
	for animation: Node in visual.find_children("*", "AnimationPlayer", true, false):
		var player := animation as AnimationPlayer
		player.stop()
	var chains: Array[Dictionary] = []
	for side: String in ["l", "r"]:
		var upper := rig.find_bone("upperarm_" + side)
		var lower := rig.find_bone("lowerarm_" + side)
		var hand := rig.find_bone("hand_" + side)
		if mini(upper, mini(lower, hand)) < 0: return false
		var shoulder := foot.to_local(Arm.world(rig, upper))
		var fingers: Array[int] = []
		for digit: String in ["index", "middle", "ring", "pinky"]:
			for joint: int in [2, 3]:
				var bone := rig.find_bone("%s_0%d_%s" % [digit, joint, side])
				if bone >= 0: fingers.append(bone)
		chains.append({"upper":upper, "lower":lower, "hand":hand, "side":signf(shoulder.x), "middle":rig.find_bone("middle_01_" + side),
			"index":rig.find_bone("index_01_" + side), "pinky":rig.find_bone("pinky_01_" + side), "fingers":fingers,
			"rest_upper":rig.get_bone_pose_rotation(upper), "rest_lower":rig.get_bone_pose_rotation(lower), "rest_hand":rig.get_bone_pose_rotation(hand)})
	rigs.append(rig)
	arms.append(chains)
	return true

func pose(t: float, restrained: bool) -> void:
	var refuse := 1.0 if restrained else smoothstep(.12, .70, t)
	var hold := smoothstep(.08, .76, t) if restrained else 0.0
	if has_cast:
		soldiers[0].position = Vector3(0, 0, .68 + .12 * refuse)
		soldiers[0].rotation.y = lerpf(-.12, .43, refuse)
		for i in [1, 2]:
			var side := -1.0 if i == 1 else 1.0
			soldiers[i].position = Vector3(side * lerpf(1.09, .71, hold), 0, 1.00 - .06 * hold)
			soldiers[i].rotation.y = side * lerpf(.84, 1.05, hold)
		for i in soldiers.size(): _pose_arms(i, refuse, hold)
	else:
		_pose_shadows(refuse, hold)

func _pose_arms(person: int, refuse: float, hold: float) -> void:
	var foot := soldiers[person]
	var rig := rigs[person]
	for chain: Dictionary in arms[person]:
		rig.set_bone_pose_rotation(chain.upper, chain.rest_upper)
		rig.set_bone_pose_rotation(chain.lower, chain.rest_lower)
		rig.set_bone_pose_rotation(chain.hand, chain.rest_hand)
		var side := float(chain.side)
		var wrist := foot.to_global(Vector3(side * .25, .86, .065))
		var elbow_pole := Vector3.DOWN + foot.global_basis.x.normalized() * side * .45
		var gripping := false
		if person == 0 and side > 0:
			wrist = foot.to_global(Vector3(.31 + .13 * refuse - .08 * hold, .96 + .50 * refuse - .26 * hold, -.24 + .25 * refuse + .08 * hold))
		elif person != 0:
			var towards := 1.0 if person == 1 else -1.0
			var shoulder := Arm.world(rig, chain.upper)
			if (shoulder - foot.global_position).dot(global_basis.x.normalized()) * towards > 0.0:
				# The sleeves close over the captain's upper arms. Hands stay
				# above his belt and clearly apart from the closed crossbar.
				gripping = true
				var across := (global_basis.x.normalized()*towards - global_basis.z.normalized()*.24).normalized()
				wrist = wrist.lerp(sleeve(person) - across * .073, hold)
				# Make room for the forearm alongside the sleeve. Pointing the
				# elbow at the ground would fold the hand back over the wrist.
				var at_side := -global_basis.x.normalized()*towards*.70 + global_basis.z.normalized()*.86 - Vector3.UP*.12
				elbow_pole = elbow_pole.lerp(at_side, hold)
				for bone: int in chain.fingers:
					var open := rig.get_bone_rest(bone).basis.get_rotation_quaternion()
					rig.set_bone_pose_rotation(bone, open * Quaternion(Vector3.RIGHT, .80 * hold))
		Arm.solve(rig, chain, wrist, foot.global_basis.x.normalized(), null, elbow_pole, 1.0)
		if gripping and hold > 0.0: _seat_palm(rig, chain, sleeve(person), hold)

func _seat_palm(rig: Skeleton3D, arm: Dictionary, contact: Vector3, hold: float) -> void:
	if mini(arm.middle, mini(arm.index, arm.pinky)) < 0: return
	var wrist := Arm.world(rig, arm.hand)
	var forearm := Arm.world(rig, arm.lower).direction_to(wrist)
	var aim := forearm.slerp(wrist.direction_to(contact), .30).normalized()
	var forward := wrist.direction_to(Arm.world(rig, arm.middle))
	var wide := Arm.world(rig, arm.pinky).direction_to(Arm.world(rig, arm.index)).slide(forward).normalized()
	# Set the thumb side up and curl the fingers round the sleeve. Measuring
	# the palm from knuckles preserves the mirrored hands' native bone axes.
	var up := Vector3.UP.slide(aim).normalized()
	var turn := Basis(aim, up, aim.cross(up)) * Basis(forward, wide, forward.cross(wide)).inverse()
	var parent := (rig.global_transform * rig.get_bone_global_pose(rig.get_bone_parent(arm.hand))).basis.orthonormalized()
	var local := rig.get_bone_pose_rotation(arm.hand)
	var desired := (parent.inverse() * turn * parent * Basis(local)).orthonormalized().get_rotation_quaternion()
	rig.set_bone_pose_rotation(arm.hand, local.slerp(desired, hold))

func sleeve(escort: int) -> Vector3:
	var side := -1.0 if escort == 1 else 1.0
	var arm: Dictionary = arms[0][0] if float(arms[0][0].side) == side else arms[0][1]
	var shoulder := Arm.world(rigs[0], arm.upper)
	var elbow := Arm.world(rigs[0], arm.lower)
	return shoulder.lerp(elbow, .56) + global_basis.z.normalized() * .065 + global_basis.x.normalized() * side * .033

func _draw_shadow(foot: Node3D, index: int) -> void:
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ink.albedo_color = Color(.075, .062, .047, .90) if index == 0 else Color(.115, .11, .080, .85)
	# Bell-shaped coat below the belt, squared shoulders, and the swept rim
	# of a guard's cap show profiles at the scale of the slats.
	_profile(foot, PackedVector2Array([Vector2(-.25,.16),Vector2(-.19,.62),Vector2(-.24,1.04),Vector2(-.15,1.13),Vector2(.13,1.13),Vector2(.23,1.04),Vector2(.18,.62),Vector2(.24,.20),Vector2(.03,.16),Vector2(-.01,.37),Vector2(-.08,.16)]), ink)
	_profile(foot, PackedVector2Array([Vector2(-.11,1.08),Vector2(-.09,1.19),Vector2(-.14,1.26),Vector2(-.19,1.28),Vector2(-.13,1.32),Vector2(-.10,1.41),Vector2(.01,1.46),Vector2(.11,1.41),Vector2(.13,1.33),Vector2(.18,1.30),Vector2(.12,1.27),Vector2(.11,1.20),Vector2(.06,1.16),Vector2(.09,1.08)]), ink)
	var limbs: Array[Node3D] = []
	for side: float in [-1.0, 1.0]:
		for width: float in [.092, .070]:
			limbs.append(_profile(foot, PackedVector2Array([Vector2(-width,0),Vector2(width,0),Vector2(width*.70,1),Vector2(-width*.72,1)]), ink))
		var palm := _profile(foot, PackedVector2Array([Vector2(-.040,-.015),Vector2(.025,-.018),Vector2(.061,.018),Vector2(.079,.050),Vector2(.068,.063),Vector2(.042,.047),Vector2(.027,.120),Vector2(.011,.128),Vector2(.001,.111),Vector2(-.017,.123),Vector2(-.028,.113),Vector2(-.039,.064)]), ink)
		limbs.append(palm)
	shadow_arms.append(limbs)

func _profile(foot: Node3D, polygon: PackedVector2Array, ink: StandardMaterial3D) -> MeshInstance3D:
	var vertices := PackedVector3Array()
	for point: Vector2 in polygon: vertices.append(Vector3(point.x, point.y, 0))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = Geometry2D.triangulate_polygon(polygon)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = ink
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	foot.add_child(part)
	return part

func _pose_shadows(refuse: float, hold: float) -> void:
	for i in soldiers.size():
		var side := -1.0 if i == 1 else 1.0
		var x := -.05 + refuse * .07 if i == 0 else side * lerpf(.85, .54, hold)
		soldiers[i].position = Vector3(x, .055, .138 + i * .002)
		soldiers[i].scale.x = 1.0 - .12 * refuse if i == 0 else .98
		var limbs: Array = shadow_arms[i]
		for j in 2:
			var hand_side := -1.0 if j == 0 else 1.0
			var shoulder := Vector2(hand_side * .185, 1.05)
			var elbow := Vector2(hand_side * .244, .82)
			var wrist := Vector2(hand_side * .222, .63)
			if i == 0 and hand_side > 0:
				elbow = elbow.lerp(Vector2(.30,.89), refuse)
				wrist = wrist.lerp(Vector2(.36-.07*hold,1.12-.19*hold), refuse)
			elif i != 0 and hand_side == -side:
				elbow = elbow.lerp(Vector2(hand_side * .26,.85), hold)
				wrist = wrist.lerp(Vector2(hand_side * .37,1.02 if i == 2 else .92), hold)
			_shadow_segment(limbs[j*3], shoulder, elbow)
			_shadow_segment(limbs[j*3+1], elbow, wrist)
			var palm := limbs[j*3+2] as Node3D
			palm.position = Vector3(wrist.x, wrist.y, .0004)
			palm.rotation.z = (wrist - elbow).angle() - PI * .5

func _shadow_segment(part: Node3D, start: Vector2, end: Vector2) -> void:
	var direction := end - start
	part.position = Vector3(start.x, start.y, .0002)
	part.rotation.z = direction.angle() - PI * .5
	part.scale.y = direction.length()
