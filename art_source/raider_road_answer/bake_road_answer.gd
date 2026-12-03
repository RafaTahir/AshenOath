extends SceneTree

## The gesture is cut on the same M19 rig and road clothes as the hostile
## performance. Temper the open palm, then pivot on the board-side foot.
const ACTOR := "res://assets_external/characters_prepared/monsters/6402484f7fbcf29644f7b96f.scn"
const ROAD_IDLE := "res://assets/characters/wychwood_raider_motion.res"
const OUT := "res://assets/characters/wychwood_raider_road_answer.res"
const Limbs = preload("res://scripts/views/character_arm_ik.gd")
const DIGITS := ["thumb", "index", "middle", "ring", "pinky"]
var rig: Skeleton3D

func _initialize() -> void:
	bake.call_deferred()

func bake() -> void:
	var model: Node3D = load(ACTOR).instantiate()
	root.add_child(model)
	var body := model.find_child("M19_Connected_Anatomy_SkinnedAssembly", true, false) as MeshInstance3D
	rig = body.get_node(body.skeleton)
	var driver: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
	var idle := (load(ROAD_IDLE) as AnimationLibrary).get_animation(&"Idle")
	var lib := AnimationLibrary.new()
	lib.add_animation(&"TravellingIdle", idle)
	driver.add_animation_library(&"road", lib)
	driver.play(&"road/TravellingIdle")
	driver.seek(0.0, true)
	driver.advance(0.0)
	var base: Array[Quaternion] = []
	for i in rig.get_bone_count():
		base.append(rig.get_bone_pose_rotation(i))
	var right := Limbs.bind_gripping_hand(rig, "r", 1.0)
	var clip := Animation.new()
	clip.resource_name = "The Raider leaves a gap beside the cart"
	clip.length = 3.02
	var names := ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head", "upperarm_r", "lowerarm_r", "hand_r", "upperarm_l", "lowerarm_l"]
	for side: String in ["r", "l"]:
		for joint: String in ["thigh", "calf", "foot"]:
			names.append(joint + "_" + side)
	for digit: String in DIGITS:
		for joint in range(1, 4):
			names.append("%s_0%d_r" % [digit, joint])
	var joints := PackedInt32Array()
	for label: String in names:
		var joint := rig.find_bone(label)
		if joint < 0 or right.is_empty():
			push_error("Missing native road joint " + label)
			quit(1)
			return
		joints.append(joint)
		var track := clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(track, NodePath(".:" + label))
	var soles := { "l": pose("foot_l"), "r": pose("foot_r") }
	for time: float in [0., .10, .27, .44, .56, 1.03, 1.20, 1.35, 1.46, 1.57, 1.72, 1.88, 2.06, 2.22, 2.41, 2.57, 2.76, 3.02]:
		for i in base.size():
			rig.set_bone_pose_rotation(i, base[i])
		var open := smoothstep(0., .50, time)
		var lift := smoothstep(1.03, 1.46, time) * (1. - smoothstep(1.57, 2.22, time))
		var turn := smoothstep(1.36, 2.76, time)
		var step := smoothstep(1.44, 2.35, time)
		# Only the outer foot repositions. The older freight boards turn with
		# their existing bindings and present an edge where there was a wall.
		rotate_joint("pelvis", Vector3.UP, 40. * turn)
		for joint: String in ["spine_01", "spine_02", "spine_03"]:
			rotate_joint(joint, Vector3.UP, 9. * turn)
		rotate_joint("neck_01", Vector3.UP, -17. * turn)
		rotate_joint("Head", Vector3.UP, -24. * turn)
		var neck := 2. * lift - 2.5 * turn
		rotate_joint("Head", Vector3.RIGHT, neck)
		fit_foot("l", soles.l, Vector3.ZERO, 12. * turn)
		fit_foot("r", soles.r, Vector3(.067 * step, .049 * sin(PI * step), .186 * step), 44. * step)
		var palm := Vector3(-.18 - .03 * lift, -.42 + .075 * open + .143 * lift, .13 + .055 * open + .075 * lift)
		palm = palm.lerp(Vector3(-.19, -.45, .155), turn)
		var facing := Basis(Vector3.UP, deg_to_rad(55. * turn))
		var shoulder := pose("upperarm_r").origin
		var goal := rig.global_transform * (shoulder + facing * palm)
		var fingers := (facing * Vector3(-.68, -.27 + .88 * lift, .46)).normalized()
		var outward := (facing * Vector3(-.24, .48, .91)).slide(fingers).normalized()
		var wrist_basis := Basis(fingers.cross(outward), fingers, outward) * (right.frame as Basis).inverse()
		Limbs.solve(rig, right, goal, rig.global_basis.x.normalized(), rig.global_basis.orthonormalized() * wrist_basis, rig.global_basis * (facing * Vector3(-.70, -.80, -.16)), 1.)
		fit_digits(right, open, lift, turn)
		# The other hand keeps the wrist cord low throughout.
		if turn > 0.:
			rotate_joint("upperarm_l", facing * Vector3.RIGHT, 9. * turn)
			rotate_joint("lowerarm_l", facing * Vector3.RIGHT, 6. * turn)
		for i in joints.size():
			clip.rotation_track_insert_key(i, time, rig.get_bone_pose_rotation(joints[i]).normalized())
	clip.set_meta("offered", .56)
	var result := ResourceSaver.save(clip, OUT, ResourceSaver.FLAG_COMPRESS)
	model.free()
	if result == OK:
		print("Saved ", OUT, ", ", clip.get_track_count(), " native rotation tracks, ", FileAccess.get_file_as_bytes(OUT).size(), " bytes")
	quit(result)

func pose(label: String) -> Transform3D:
	return rig.get_bone_global_pose(rig.find_bone(label))

func rotate_joint(label: String, axis: Vector3, degrees: float) -> void:
	var joint := rig.find_bone(label)
	var parent := rig.get_bone_global_pose(rig.get_bone_parent(joint)).basis.orthonormalized()
	var orientation := pose(label).basis.orthonormalized()
	rig.set_bone_pose_rotation(joint, (parent.inverse() * Basis(axis.normalized(), deg_to_rad(degrees)) * orientation).get_rotation_quaternion())

func fit_foot(side: String, sole: Transform3D, offset: Vector3, degrees: float) -> void:
	var sign_x := -1. if side == "r" else 1.
	var limb := {"upper":rig.find_bone("thigh_" + side), "lower":rig.find_bone("calf_" + side), "hand":rig.find_bone("foot_" + side), "side":sign_x}
	var turn := Basis(Vector3.UP, deg_to_rad(degrees))
	var goal := rig.global_transform * (sole.origin + offset)
	var foot := rig.global_basis.orthonormalized() * turn * sole.basis.orthonormalized()
	Limbs.solve(rig, limb, goal, rig.global_basis.x.normalized(), foot, rig.global_basis * (turn * Vector3(.13 * sign_x, 0., 1.)), 1.)

func fit_digits(right: Dictionary, open: float, lift: float, turn: float) -> void:
	var hand := rig.get_bone_global_rest(right.hand).basis
	var frame: Basis = right.frame
	var splay := [-.18, -.080, -.015, .045, .13]
	for d in DIGITS.size():
		for k in range(1, 4):
			var joint := rig.find_bone("%s_0%d_r" % [DIGITS[d], k])
			var local := rig.get_bone_global_rest(joint).basis.inverse() * hand
			var spread := float(splay[d]) * (.45 + .55 * open) if k == 1 else 0.
			var curl := (.075 + .012 * d + .10 * turn - .045 * lift) * (1. if k <= 2 else .55)
			var rotation := Quaternion((local * frame.z).normalized(), spread) * Quaternion((local * frame.y.cross(frame.z)).normalized(), curl)
			rig.set_bone_pose_rotation(joint, rig.get_bone_rest(joint).basis.orthonormalized().get_rotation_quaternion() * rotation)
