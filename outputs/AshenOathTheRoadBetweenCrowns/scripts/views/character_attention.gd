extends RefCounted

## Share a measured line of sight between neck and eyes. The source rigs
## include both +Z and -Z authoring conventions.
static func track(character_root: Node3D, own_height: float, target_point: Vector3,
		front_sign: float, head_modifier: Node, share_pitch: bool) -> float:
	var wanted_look := 0.0
	var to_target := target_point - character_root.global_position - Vector3.UP * own_height
	if to_target.length_squared() > 0.04 and to_target.length() < 10.0:
		var local_target := character_root.global_basis.orthonormalized().transposed() * to_target.normalized()
		var front := local_target.z * front_sign
		if front > -0.15:
			wanted_look = clampf(local_target.x, -0.85, 0.85)
			if head_modifier != null:
				var pitch := -atan2(to_target.y, maxf(Vector2(to_target.x, to_target.z).length(), 0.1))
				# Explicit work/listener focus shares the angle between neck and
				# eyes. Auto attention preserves its existing eye-only pitch.
				var head_pitch := clampf(pitch * 0.65, -0.20, 0.28) if share_pitch else 0.0
				head_modifier.attention_pitch = head_pitch
				head_modifier.look_pitch = clampf(pitch - head_pitch, -0.15, 0.15)
	return wanted_look

static func blink_away(role_id: String, attention_elapsed: float, wanted: float) -> float:
	var phase := fmod(attention_elapsed + float(absi(role_id.hash()) % 37) * 0.1, 6.8)
	return 0.16 * sin((phase - 5.6) / 1.2 * PI) if phase > 5.6 else wanted

static func express(face: Node, skeleton: Skeleton3D, expression_weights: Vector4,
		right_upper_lid_rest: float, blink_closure: float, eye_offset: Vector2,
		emotion: String, current_speech: float) -> void:
	var brow_raise := expression_weights.x * 0.005
	var brow_tension := expression_weights.y * 0.08
	for side: String in ["L", "R"]:
		var sign_value := 1.0 if side == "L" else -1.0
		face._face_pose(skeleton, "Eye_" + side, Vector3.ZERO, Vector3(eye_offset.y, eye_offset.x, 0))
		var upper := lerpf(right_upper_lid_rest,1.,blink_closure) if side=="R" else blink_closure
		var lid_follow := -eye_offset.y * 0.015 * (1.0 - upper)
		var squint := (1.0 - upper) * expression_weights.y * 0.0016
		face._face_pose(skeleton, "LidUpper_" + side, Vector3(0, -0.018 * upper + lid_follow - squint, 0.004 * upper))
		face._face_pose(skeleton, "LidLower_" + side, Vector3(0, 0.010 * blink_closure + lid_follow * 0.35 + squint * 0.67, 0.003 * blink_closure))
		face._face_pose(skeleton, "Brow_" + side, Vector3(0, brow_raise, 0), Vector3(0, 0, brow_tension * sign_value))
		var warmth := expression_weights.z * (0.7 if emotion == "wry" and side == "R" else 1.0)
		face._face_pose(skeleton, "Mouth_" + side, Vector3(sign_value * expression_weights.w * 0.0015, warmth * 0.004, 0))
	face._face_pose(skeleton, "Jaw", Vector3(0, -current_speech * 0.003, 0), Vector3(current_speech * 0.08, 0, 0))
