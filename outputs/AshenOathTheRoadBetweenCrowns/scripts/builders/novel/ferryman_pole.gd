extends RefCounted

const Arm = preload("res://scripts/views/character_arm_ik.gd")
const RADIUS := 0.023
const SIDES := 12

## Pose the actual crewman's native arms before the passenger builder takes its
## stationary mesh sample. All measurements here are in the actor's world units.
static func grip(driver: Node, to_zone: Transform3D) -> Dictionary:
	var rig := driver.get_skeleton() as Skeleton3D
	if rig == null: return {}
	var left := _arm(rig, "l", -1.0)
	var right := _arm(rig, "r", 1.0)
	if left.is_empty() or right.is_empty(): return {}
	var l := Arm.world(rig, left.upper)
	var r := Arm.world(rig, right.upper)
	var across := (r - l).slide(Vector3.UP).normalized()
	var front: Vector3 = driver.get_visible_forward().slide(Vector3.UP).normalized()
	if across.is_zero_approx() or front.is_zero_approx(): return {}
	var reach := l.distance_to(Arm.world(rig, left.lower)) + Arm.world(rig, left.lower).distance_to(Arm.world(rig, left.hand))
	if reach < 0.20: return {}
	# The upper end leans inboard. At the stern the iron shoe stays outside
	# the end board and outside all four occupied passenger places.
	var upshaft := (Vector3.UP - front * 0.46 - across * 0.17).normalized()
	var middle := l.lerp(r, 0.50) + (front * 0.59 - Vector3.UP * 0.46) * reach
	var idle: Array[Quaternion] = []
	for i: int in rig.get_bone_count(): idle.append(rig.get_bone_pose_rotation(i))
	var upper := _seat(rig, left, middle + upshaft * reach * 0.32, upshaft, across, front)
	var lower := _seat(rig, right, middle - upshaft * reach * 0.32, upshaft, across, front)
	if not upper.is_finite() or not lower.is_finite(): return _restore(rig, idle)
	var center := to_zone * lower.lerp(upper, 0.5)
	var axis := (to_zone.basis * (upper - lower)).normalized()
	if axis.y < 0.60: return _restore(rig, idle)
	var direction := to_zone.basis * front
	return {"foot":center - axis * ((center.y - 0.095) / axis.y), "axis":axis,
		"yaw":-PI * 0.5 - atan2(direction.x, direction.z)}


static func _restore(rig: Skeleton3D, idle: Array[Quaternion]) -> Dictionary:
	for i: int in idle.size(): rig.set_bone_pose_rotation(i, idle[i])
	return {}


static func _arm(rig: Skeleton3D, suffix: String, side: float) -> Dictionary:
	var arm := {"side":side, "suffix":suffix}
	for name: String in ["upperarm", "lowerarm", "hand", "middle_01", "index_01", "pinky_01"]:
		var index := rig.find_bone(name + "_" + suffix)
		if index < 0: return {}
		arm[name] = index
	arm.upper = arm.upperarm
	arm.lower = arm.lowerarm
	var wrist := rig.get_bone_global_rest(arm.hand)
	var local := wrist.affine_inverse()
	var knuckle := local * rig.get_bone_global_rest(arm.middle_01).origin
	var radial := local.basis * (rig.get_bone_global_rest(arm.index_01).origin - rig.get_bone_global_rest(arm.pinky_01).origin)
	var fingers := knuckle.normalized()
	radial = radial.slide(fingers).normalized()
	if radial.is_zero_approx() or fingers.is_zero_approx(): return {}
	arm.frame = Basis(radial, fingers, radial.cross(fingers))
	arm.palm = knuckle * 0.83
	return arm


static func _seat(rig: Skeleton3D, arm: Dictionary, center: Vector3, shaft: Vector3, across: Vector3, front: Vector3) -> Vector3:
	var side := float(arm.side)
	var inward := (-across * side + front * 0.14).slide(shaft).normalized()
	var z := inward * side
	var frame: Basis = arm.frame
	var wrist := Basis(shaft, z.cross(shaft), z) * frame.inverse()
	var scale_at_wrist := (rig.global_basis * rig.get_bone_global_pose(int(arm.hand)).basis).get_scale().abs()
	var goal := center - inward * RADIUS - wrist * (scale_at_wrist * Vector3(arm.palm))
	var pole := across * side * 0.60 - Vector3.UP * 0.80
	var solved := Arm.solve(rig, arm, goal, across, wrist, pole, 1.0)
	if not solved.is_finite(): return solved
	# Curl each joint around the ash shaft from its own native rest frame.
	var curl_axis := frame.y.cross(frame.z * side)
	var wrist_rest := rig.get_bone_global_rest(int(arm.hand))
	for digit: String in ["index", "middle", "ring", "pinky"]:
		for joint: int in [1, 2, 3]:
			var bone := rig.find_bone("%s_0%d_%s" % [digit, joint, arm.suffix])
			if bone < 0: continue
			var local := (rig.get_bone_global_rest(bone).basis.inverse() * wrist_rest.basis * curl_axis).normalized()
			var angle := 0.91 if joint == 1 else (1.10 if joint == 2 else 0.47)
			rig.set_bone_pose_rotation(bone, rig.get_bone_rest(bone).basis.orthonormalized().get_rotation_quaternion() * Quaternion(local, angle))
	var held := solved + wrist * (scale_at_wrist * Vector3(arm.palm)) + inward * RADIUS
	_close_thumb(rig, str(arm.suffix), held + shaft * 0.022 - z.cross(shaft) * 0.012 - inward * 0.010)
	return held


static func _close_thumb(rig: Skeleton3D, suffix: String, contact: Vector3) -> void:
	var tip := rig.find_bone("thumb_03_" + suffix)
	if tip < 0: return
	for joint_name: String in ["thumb_01_", "thumb_02_"]:
		var joint := rig.find_bone(joint_name + suffix)
		if joint < 0: return
		var pivot := Arm.world(rig, joint)
		var from := pivot.direction_to(Arm.world(rig, tip))
		var to := pivot.direction_to(contact)
		if from.is_zero_approx() or to.is_zero_approx(): return
		var turn := Quaternion(from, to)
		var angle := turn.get_angle()
		if angle > 0.50: turn = Quaternion.IDENTITY.slerp(turn, 0.50 / angle)
		var parent := (rig.global_basis * rig.get_bone_global_pose(rig.get_bone_parent(joint)).basis).orthonormalized()
		var local := (parent.inverse() * Basis(turn) * parent).get_rotation_quaternion()
		rig.set_bone_pose_rotation(joint, local * rig.get_bone_pose_rotation(joint))


static func dress(posed: Node3D, grip_pose: Dictionary) -> void:
	var axis: Vector3 = grip_pose.axis
	var crosswise := axis.cross(Vector3.FORWARD).normalized()
	var pole := MeshInstance3D.new()
	pole.name = "FerrymansShodPuntPole"
	pole.mesh = _pole_mesh()
	pole.transform = Transform3D(Basis(crosswise, axis, crosswise.cross(axis)), grip_pose.foot)
	posed.add_child(pole)
	pole.owner = posed
	posed.set_meta("outboard_yaw", grip_pose.yaw)


static func _pole_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	# Each ring carries its height, radius and the finish at that point.
	# The low wet wood dries in an irregular band. The palms have burnished
	# the middle and left the wood above the upper hand comparatively pale.
	_turn(mesh, [
		[0.14,0.0245,"504234"], [0.25,0.024,"514531"], [0.44,0.0238,"66553b"],
		[0.48,0.0238,"927652"], [0.70,0.024,"a28258"], [0.86,0.0235,"aa8a5c"],
		[0.95,0.0228,"c09b6c"], [1.40,0.0231,"c6a471"], [1.51,0.0235,"ab8b60"],
		[1.82,0.0229,"b89d71"], [2.25,0.021,"bca77c"], [2.58,0.0185,"b59d74"],
		[2.60,0.0145,"c3ac83"],
	], false)
	_turn(mesh, [
		[0.00,0.014,"7c7a70"], [0.012,0.022,"696a63"], [0.040,0.027,"535752"],
		[0.146,0.026,"62645b"], [0.153,0.0275,"838378"], [0.161,0.0244,"56574f"],
	], true)
	return mesh


static func _turn(mesh: ArrayMesh, rows: Array, iron: bool) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring: int in rows.size():
		var row: Array = rows[ring]
		var y := float(row[0])
		var radius := float(row[1])
		var color := Color(str(row[2]))
		for segment: int in SIDES:
			var a := TAU * float(segment) / SIDES
			var ridge := Vector3(cos(a), 0, sin(a))
			var bend := maxf(y - 1.64, 0.0)
			var variation := 0.075 * sin(2.0 * a + 0.31) + 0.035 * cos(5.0 * a + y * 0.65)
			var waterline := 0.020 * sin(2.0 * a + 0.51) if ring in [2, 3] and not iron else 0.0
			surface.set_normal(ridge)
			surface.set_color(color.lightened(maxf(0.0, variation)).darkened(maxf(0.0, -variation)))
			surface.add_vertex(ridge * radius + Vector3(0.014 * bend * bend, y + waterline, 0.006 * bend))
	for ring: int in rows.size() - 1:
		for segment: int in SIDES:
			var here := ring * SIDES + segment
			var next := ring * SIDES + (segment + 1) % SIDES
			for vertex: int in [here, next + SIDES, here + SIDES, here, next, next + SIDES]:
				surface.add_index(vertex)
	var top := (rows.size() - 1) * SIDES
	for i: int in range(1, SIDES - 1):
		for vertex: int in [0, i + 1, i, top, top + i, top + i + 1]:
			surface.add_index(vertex)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.68 if iron else 0.88
	material.metallic = 0.48 if iron else 0.0
	surface.set_material(material)
	surface.commit(mesh)
