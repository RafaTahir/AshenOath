extends "res://scripts/views/mira_hand_fit.gd"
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
var linen: MeshInstance3D
var material: ShaderMaterial
var squeeze := 0.0
static var linen_shader: Shader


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
