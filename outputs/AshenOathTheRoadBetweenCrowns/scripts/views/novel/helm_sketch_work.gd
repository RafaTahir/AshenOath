extends RefCounted

## A temporary presentation of the real drawing work. The station still owns
## its board and charcoal, and only the completed beat can earn the full sketch.
const DRAWING_MASK := """
shader_type spatial;

uniform sampler2D picture : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 paper_tint : source_color = vec4(1.0);
uniform float frontier;
uniform float paper_roughness = 0.94;
varying vec2 on_leaf;

void vertex() {
	on_leaf = VERTEX.xz;
}

void fragment() {
	float edge = frontier - 0.003 * (1.0 + cos(on_leaf.y * 84.0));
	if (on_leaf.x > edge) {
		discard;
	}
	ALBEDO = texture(picture, UV).rgb * paper_tint.rgb;
	ROUGHNESS = paper_roughness;
}
"""

static var mask_shader: Shader

var _drawing: MeshInstance3D
var _charcoal: MeshInstance3D
var _original_material: Material
var _original_visibility := false
var _rest := Transform3D.IDENTITY
var _leaf_in_board := Transform3D.IDENTITY
var _bounds := AABB()
var _half_length := 0.0
var _ink: ShaderMaterial
var _reduced := false

static func begin(station: Node3D, reduced_motion: bool):
	if not is_instance_valid(station) or station.get("interaction_id") != "novel_under_the_bracket_0":
		return null
	var board := station.get_node_or_null("Workpiece/SketchBoard/WritingBoard") as Node3D
	if board == null: return null
	var charcoal := board.get_node_or_null("Charcoal") as MeshInstance3D
	var drawing := board.get_node_or_null("Paper/Drawing") as MeshInstance3D
	if charcoal == null or drawing == null or drawing.mesh == null or drawing.visible: return null
	var stick := charcoal.mesh as CylinderMesh
	if stick == null or drawing.mesh.get_surface_count() == 0: return null
	var work := new()
	work._drawing = drawing
	work._charcoal = charcoal
	work._original_material = drawing.material_override
	work._original_visibility = drawing.visible
	work._rest = charcoal.transform
	work._leaf_in_board = board.global_transform.affine_inverse() * drawing.global_transform
	work._bounds = drawing.mesh.get_aabb()
	work._half_length = stick.height * 0.5
	work._reduced = reduced_motion
	if reduced_motion:
		# One quiet contact pose on blank paper until the real work finishes.
		work._put_charcoal(0.14, 0.70)
	else:
		var surface := drawing.get_active_material(0) as StandardMaterial3D
		if surface != null and surface.albedo_texture != null:
			work._begin_ink(surface)
		work.set_progress(0.0)
	return work

func _begin_ink(surface: StandardMaterial3D) -> void:
	if mask_shader == null:
		mask_shader = Shader.new()
		mask_shader.code = DRAWING_MASK
	_ink = ShaderMaterial.new()
	_ink.shader = mask_shader
	_ink.set_shader_parameter("picture", surface.albedo_texture)
	_ink.set_shader_parameter("paper_tint", surface.albedo_color)
	_ink.set_shader_parameter("paper_roughness", surface.roughness)
	_ink.set_shader_parameter("frontier", _bounds.position.x - 0.001)
	_drawing.material_override = _ink
	_drawing.show()

func set_progress(fraction: float) -> void:
	if _reduced or not is_instance_valid(_charcoal): return
	var drawn := smoothstep(0.0, 1.0, clampf(fraction, 0.0, 1.0))
	var across := lerpf(0.045, 0.94, drawn)
	var stroke := 0.50 + 0.255 * cos(drawn * TAU * 2.65) + 0.055 * sin(drawn * TAU * 5.30)
	_put_charcoal(across, stroke)
	if _ink != null:
		var edge := lerpf(_bounds.position.x - 0.001, _bounds.position.x + _bounds.size.x * 0.94, drawn)
		_ink.set_shader_parameter("frontier", edge)

func _put_charcoal(across: float, down: float) -> void:
	var on_leaf := _bounds.position + Vector3(_bounds.size.x * across, 0.0005, _bounds.size.z * down)
	var point := _leaf_in_board * on_leaf
	# The narrow end is the cylinder's positive-Y cap. Keep that end against
	# the paper, including the authored offset and rotation of the writing board.
	var up_to_tip := -Vector3(0.52, 0.76, 0.39).normalized()
	var angle := Basis(Quaternion(Vector3.UP, up_to_tip)) * Basis.from_scale(_rest.basis.get_scale())
	_charcoal.transform = Transform3D(angle, point - angle.y * _half_length)

func reset() -> void:
	if is_instance_valid(_drawing):
		_drawing.material_override = _original_material
		_drawing.visible = _original_visibility
	if is_instance_valid(_charcoal):
		_charcoal.transform = _rest
	_drawing = null
	_charcoal = null
	_ink = null
