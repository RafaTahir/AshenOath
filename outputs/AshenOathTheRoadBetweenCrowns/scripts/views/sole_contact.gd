extends RefCounted

## Analytic two-link reach. Tilt about a planted sole without rotating the hips.
static func place(skeleton: Skeleton3D, leg: Dictionary, foot: Vector3, pin: Vector3, compression: float, fallback_axis: Vector3) -> void:
	var hip := world_position(skeleton, int(leg.hip))
	var knee := world_position(skeleton, int(leg.knee))
	var goal := foot + pin + Vector3.UP * (float(leg.offset) - compression)
	var upper := hip.distance_to(knee)
	var lower := knee.distance_to(foot)
	if upper < 0.03 or lower < 0.03: return
	var axis := (goal - hip).normalized()
	var reach := clampf(hip.distance_to(goal), absf(upper - lower) + 0.005, upper + lower - 0.005)
	goal = hip + axis * reach
	var along := (upper * upper + reach * reach - lower * lower) / (2.0 * reach)
	var bend := knee - hip - axis * (knee - hip).dot(axis)
	if bend.length_squared() < 0.00001:
		bend = fallback_axis
		bend -= axis * bend.dot(axis)
	if bend.length_squared() < 0.00001: return
	var desired_knee := hip + axis * along + bend.normalized() * sqrt(maxf(upper * upper - along * along, 0.0))
	_solve_leg(skeleton, leg, hip, knee, foot, desired_knee, goal)

static func world_position(skeleton: Skeleton3D, bone: int) -> Vector3:
	return (skeleton.global_transform * skeleton.get_bone_global_pose(bone)).origin

static func parent_basis(skeleton: Skeleton3D, bone: int) -> Basis:
	var parent := skeleton.get_bone_parent(bone)
	return skeleton.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY

static func _solve_leg(skeleton: Skeleton3D, leg: Dictionary, hip: Vector3, knee: Vector3, foot: Vector3, desired_knee: Vector3, goal: Vector3) -> void:
	# One pose snapshot and analytic parent propagation avoid four full-rig
	# refreshes per actor. The ankle retains authored yaw and receives slope tilt.
	var frame := skeleton.global_basis.orthonormalized()
	var hip_parent := parent_basis(skeleton, int(leg.hip))
	var knee_parent := parent_basis(skeleton, int(leg.knee))
	var foot_parent := parent_basis(skeleton, int(leg.foot))
	var hip_basis := skeleton.get_bone_global_pose(int(leg.hip)).basis.orthonormalized()
	var knee_basis := skeleton.get_bone_global_pose(int(leg.knee)).basis.orthonormalized()
	var foot_basis := skeleton.get_bone_global_pose(int(leg.foot)).basis.orthonormalized()
	var upper_turn := Basis(Quaternion((knee - hip).normalized(), (desired_knee - hip).normalized()))
	var local_turn := frame.inverse() * upper_turn * frame
	var moved_knee := hip + upper_turn * (knee - hip)
	var moved_foot := hip + upper_turn * (foot - hip)
	if moved_foot.distance_squared_to(moved_knee) < 0.00001 or goal.distance_squared_to(moved_knee) < 0.00001:
		return
	var lower_turn := frame.inverse() * Basis(Quaternion((moved_foot - moved_knee).normalized(), (goal - moved_knee).normalized())) * frame
	var normal: Vector3 = leg.normal
	var slope := acos(clampf(normal.dot(Vector3.UP), -1.0, 1.0))
	var tilt_weight := minf(1.0, deg_to_rad(28.0) / maxf(slope, 0.001)) * float(leg.plant)
	var tilt := Basis(Quaternion.IDENTITY.slerp(Quaternion(Vector3.UP, normal), tilt_weight))
	var ankle := (lower_turn * local_turn * foot_parent).inverse() * frame.inverse() * tilt * frame * foot_basis
	skeleton.set_bone_pose_rotation(int(leg.hip), (hip_parent.inverse() * local_turn * hip_basis).orthonormalized().get_rotation_quaternion())
	skeleton.set_bone_pose_rotation(int(leg.knee), ((local_turn * knee_parent).inverse() * lower_turn * local_turn * knee_basis).orthonormalized().get_rotation_quaternion())
	skeleton.set_bone_pose_rotation(int(leg.foot), ankle.orthonormalized().get_rotation_quaternion())
