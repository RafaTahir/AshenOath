extends SkeletonModifier3D

const IK = preload("res://scripts/views/character_arm_ik.gd")
const Linen = preload("res://scripts/held_prop_geometry.gd")
const WET_LINEN := """
shader_type spatial;
render_mode cull_disabled;
uniform float squeeze : hint_range(0.0, 1.0) = 0.0;
varying float hem;
varying float ridge;
void vertex() {
	float u = clamp(VERTEX.x / 0.20 + 0.5, 0.0, 1.0);
	float v = clamp((0.115 - VERTEX.y) / 0.23, 0.0, 1.0);
	float middle = sin(PI * u);
	float gathered = 0.032 + middle * mix(0.12, 0.063, squeeze);
	float roll = (2.0 * u - 1.0) * mix(0.10, 1.38, squeeze);
	vec2 folds = vec2((0.12 - v) * gathered, VERTEX.z * mix(0.85, 0.58, squeeze));
	VERTEX.yz = mat2(vec2(cos(roll), sin(roll)), vec2(-sin(roll), cos(roll))) * folds;
	NORMAL = normalize(vec3(0.0, -sin(roll), cos(roll)) * sign(NORMAL.z));
	hem = smoothstep(0.83, 0.92, v);
	ridge = 0.5 + 0.5 * cos(u * TAU * 2.0 + v * 0.7);
}
void fragment() {
	ALBEDO = mix(vec3(0.52, 0.57, 0.50), vec3(0.74, 0.75, 0.64), ridge) * (1.0 - 0.19 * hem);
	ROUGHNESS = mix(0.86, 0.68, hem);
}
"""

signal contact_lost

var _lost_contact := false
var rig: Skeleton3D
var driver: Node
var arms: Array[Dictionary] = []
var across := Vector3.ZERO
var forward := Vector3.ZERO
var reach := INF
var linen: MeshInstance3D
var material: ShaderMaterial
var squeeze := 0.0
static var linen_shader: Shader


func fit(animation: Node) -> bool:
	driver = animation
	rig = driver.get_skeleton()
	if not is_instance_valid(rig): return false
	for suffix: String in ["l", "r"]:
		var arm := _arm(suffix)
		if arm.is_empty(): return false
		arms.append(arm)
		var shoulder := IK.world(rig, arm.upper)
		var elbow := IK.world(rig, arm.lower)
		reach = minf(reach, shoulder.distance_to(elbow) + elbow.distance_to(IK.world(rig, arm.hand)))
	across = (IK.world(rig, arms[1].upper) - IK.world(rig, arms[0].upper)).slide(Vector3.UP).normalized()
	forward = driver.get_visible_forward().slide(across).slide(Vector3.UP).normalized()
	return reach > 0.20 and not across.is_zero_approx() and not forward.is_zero_approx()


func _arm(suffix: String) -> Dictionary:
	var upper := rig.find_bone("upperarm_" + suffix)
	var lower := rig.find_bone("lowerarm_" + suffix)
	var hand := rig.find_bone("hand_" + suffix)
	var index := rig.find_bone("index_01_" + suffix)
	var pinky := rig.find_bone("pinky_01_" + suffix)
	var middle := rig.find_bone("middle_01_" + suffix)
	if mini(mini(mini(upper, lower), hand), mini(mini(index, pinky), middle)) < 0: return {}
	var wrist := rig.get_bone_global_rest(hand)
	var local := wrist.affine_inverse()
	var knuckle := local * rig.get_bone_global_rest(middle).origin
	var index_at := local * rig.get_bone_global_rest(index).origin
	var pinky_at := local * rig.get_bone_global_rest(pinky).origin
	var lengthwise := knuckle.normalized()
	var radial := (index_at - pinky_at).slide(lengthwise).normalized()
	if radial.is_zero_approx() or lengthwise.is_zero_approx(): return {}
	var sign_side := -1.0 if suffix == "l" else 1.0
	var frame := Basis(radial, lengthwise, radial.cross(lengthwise))
	var bend_axis := lengthwise.cross(frame.z * sign_side)
	var fingers: Array[Dictionary] = []
	for digit: String in ["index", "middle", "ring", "pinky"]:
		for joint: String in ["01", "02"]:
			var bone := rig.find_bone(digit + "_" + joint + "_" + suffix)
			if bone < 0: continue
			var rest := rig.get_bone_global_rest(bone)
			var axis := (rest.basis.inverse() * wrist.basis * bend_axis).normalized()
			fingers.append({"bone":bone, "axis":axis, "rest":rig.get_bone_rest(bone).basis.orthonormalized().get_rotation_quaternion(),
				"angle":0.61 if joint == "01" else 0.88})
	return {"upper":upper, "lower":lower, "hand":hand, "side":sign_side, "frame":frame.inverse(),
		"palm":knuckle.lerp(index_at, 0.30) * 0.88, "fingers":fingers}


func palms_centre() -> Vector3:
	var shoulders := IK.world(rig, arms[0].upper).lerp(IK.world(rig, arms[1].upper), 0.5)
	return shoulders + (forward * 0.51 - Vector3.UP * (0.40 + 0.028 * squeeze)) * reach


func make_linen(stage: Node3D) -> void:
	if linen_shader == null:
		linen_shader = Shader.new()
		linen_shader.code = WET_LINEN
	material = ShaderMaterial.new()
	material.shader = linen_shader
	material.set_shader_parameter("squeeze", squeeze)
	linen = MeshInstance3D.new()
	linen.name = "MirasWrungLinen"
	linen.mesh = Linen.cloth()
	linen.material_override = material
	linen.hide()
	stage.add_child(linen)


func set_squeeze(value: float) -> void:
	squeeze = value
	if material != null: material.set_shader_parameter("squeeze", squeeze)


func _process_modification() -> void:
	if _lost_contact or not is_instance_valid(linen) or not linen.is_inside_tree(): return
	if not is_instance_valid(driver) or driver.dead or driver.distance_suspended or driver.story_dialogue_active or driver.has_active_action():
		_lose_contact()
		return
	var center := palms_centre()
	var contacts: Array[Vector3] = []
	for arm: Dictionary in arms:
		var side := float(arm.side)
		var width := clampf(reach * 0.36, 0.20, 0.28) * (1.0 - 0.16 * squeeze)
		var pinch := center + across * side * width * 0.5 + Vector3.UP * side * 0.013 * squeeze
		var fingers := (forward * 0.58 - across * side * 0.78 - Vector3.UP * 0.14).normalized()
		var palm := (Vector3.DOWN + forward * 0.14).slide(fingers).normalized()
		var z := palm * side
		var wrist := Basis(across, side * squeeze * 0.56) * Basis(fingers.cross(z), fingers, z) * (arm.frame as Basis)
		var hand_scale := (rig.global_basis * rig.get_bone_global_pose(arm.hand).basis).get_scale().abs()
		var target := pinch - wrist * (hand_scale * (arm.palm as Vector3))
		var pole := across * side * 0.70 - Vector3.UP * 0.65
		var solved := IK.solve(rig, arm, target, across, wrist, pole, 1.0)
		if not solved.is_finite():
			_lose_contact()
			return
		for finger: Dictionary in arm.fingers:
			rig.set_bone_pose_rotation(finger.bone, (finger.rest as Quaternion) * Quaternion(finger.axis, float(finger.angle) + 0.16 * squeeze))
		contacts.append(rig.global_transform * rig.get_bone_global_pose(arm.hand) * (arm.palm as Vector3))
	var span := contacts[1] - contacts[0]
	var x := span.normalized()
	var up := Vector3.UP.slide(x).normalized()
	if span.length() < 0.06 or up.is_zero_approx():
		_lose_contact()
		return
	linen.global_transform = Transform3D(Basis(x * span.length() / 0.20, up, x.cross(up)), contacts[0].lerp(contacts[1], 0.5))
	linen.show()


func _lose_contact() -> void:
	_lost_contact = true
	linen.hide()
	contact_lost.emit()
