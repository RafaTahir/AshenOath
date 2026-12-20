extends Marker3D
## A witnessed dressing belongs to the named P01 body. Its original wrap and
## subsequent clean strip share one mesh; only the story owner selects a stage.

const MODEL := "res://assets/characters/kael_mira_dressing.res"
const BODY := "P01_MotionFittedAssembly"
const PIECE := ^"MirasLeftForearmLinen"
const MARK := ^"KaelForearmDressing"
const BASE_MATERIAL := "P01 cut sleeve and folded dressing"
const HIDDEN_MATERIAL := "P01 inactive dressing surface"
static var _hidden_surface: ShaderMaterial

var _rig: Skeleton3D
var _body: MeshInstance3D
var _cloth: MeshInstance3D
var _bones := PackedInt32Array()
var _positions := PackedVector3Array()
var _normals := PackedVector3Array()
var _weights := PackedFloat32Array()


static func set_stage(owner: Node3D, stage: int) -> void:
	var body := _original_body(owner)
	if body == null or body.skin == null: return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null: return
	var cloth := body.get_node_or_null(PIECE) as MeshInstance3D
	stage = clampi(stage, 0, 2)
	if cloth == null:
		if stage == 0 or not ResourceLoader.exists(MODEL, "ArrayMesh"): return
		var mesh := load(MODEL) as ArrayMesh
		if mesh == null: return
		cloth = MeshInstance3D.new()
		cloth.name = PIECE.get_name(0)
		cloth.mesh = mesh
		cloth.skin = body.skin
		cloth.layers = body.layers
		cloth.lod_bias = body.lod_bias
		cloth.visibility_range_begin = body.visibility_range_begin
		cloth.visibility_range_end = body.visibility_range_end
		cloth.visibility_range_begin_margin = body.visibility_range_begin_margin
		cloth.visibility_range_end_margin = body.visibility_range_end_margin
		cloth.visibility_range_fade_mode = body.visibility_range_fade_mode
		cloth.custom_aabb = body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
		body.add_child(cloth)
		cloth.skeleton = cloth.get_path_to(rig)
		var mark := new()
		mark.name = MARK.get_name(0)
		mark._rig = rig
		mark._body = body
		mark._cloth = cloth
		cloth.add_child(mark)
		rig.skeleton_updated.connect(mark._follow)
	var old := int(cloth.get_meta("dressing_stage", -1))
	if old == stage: return
	cloth.set_meta("dressing_stage", stage)
	cloth.visible = stage > 0
	cloth.cast_shadow = body.cast_shadow
	_project_surfaces(cloth, cloth.mesh, stage)
	if stage > 0:
		var mark = cloth.get_node(MARK)
		mark._bind_target("fresh" if stage == 2 else "original")
		mark._follow()
	_sync_bow_view(rig, body, cloth, stage)


static func current_stage(owner: Node3D) -> int:
	var body := _original_body(owner)
	if body == null: return 0
	var cloth := body.get_node_or_null(PIECE)
	return int(cloth.get_meta("dressing_stage", 0)) if cloth != null else 0


static func marker(owner: Node3D, minimum_stage: int = 1) -> Marker3D:
	var body := _original_body(owner)
	if body == null: return null
	var cloth := body.get_node_or_null(PIECE) as MeshInstance3D
	if cloth == null or int(cloth.get_meta("dressing_stage", 0)) < maxi(minimum_stage, 1): return null
	if not cloth.is_inside_tree() or not cloth.is_visible_in_tree(): return null
	if cloth.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and fitted_mesh(owner, true) == null: return null
	var mark = cloth.get_node_or_null(MARK)
	if mark == null or mark._bones.is_empty(): return null
	mark._follow()
	return mark


static func fitted_mesh(owner: Node3D, first_person: bool = false) -> MeshInstance3D:
	var body := _original_body(owner)
	if body == null: return null
	var cloth := body.get_node_or_null(PIECE) as MeshInstance3D
	if cloth == null or int(cloth.get_meta("dressing_stage", 0)) <= 0: return null
	if not first_person:
		if cloth.is_visible_in_tree() and cloth.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: return cloth
		return null
	var rig := body.get_node_or_null(body.skeleton)
	if rig == null: return null
	for raw in rig.find_children("*", "MeshInstance3D", true, false):
		var candidate := raw as MeshInstance3D
		if candidate.is_visible_in_tree() and candidate.skin == body.skin and _is_bow_dressing(candidate): return candidate
	return null


static func _is_bow_dressing(view: MeshInstance3D) -> bool:
	if not bool(view.get_meta("bow_view_arms", false)) or view.mesh == null or view.mesh.get_surface_count() != 2: return false
	var first := view.mesh.surface_get_material(0)
	return first != null and first.resource_name in [BASE_MATERIAL, HIDDEN_MATERIAL]


static func _original_body(owner: Node3D) -> MeshInstance3D:
	if not is_instance_valid(owner): return null
	if owner.name == BODY: return owner as MeshInstance3D
	return owner.find_child(BODY, true, false) as MeshInstance3D


static func _off() -> Material:
	if _hidden_surface == null:
		var shader := Shader.new()
		# A constant discard loses its fragment output on WebGL. Keep the covered surface invisible.
		shader.code = "shader_type spatial; render_mode unshaded, depth_draw_never; uniform bool covered = true; void fragment() { if (covered) { discard; } }"
		_hidden_surface = ShaderMaterial.new()
		_hidden_surface.resource_name = HIDDEN_MATERIAL
		_hidden_surface.shader = shader
	return _hidden_surface


static func _project_surfaces(instance: MeshInstance3D, original: Mesh, stage: int) -> void:
	for i in original.get_surface_count():
		var material := original.surface_get_material(i) if stage > i else _off()
		instance.set_surface_override_material(i, material)


static func _sync_bow_view(rig: Skeleton3D, body: MeshInstance3D, cloth: MeshInstance3D, stage: int) -> void:
	# Bow setup clips native arm triangles and copies their active materials.
	# Recover its existing copy on a stage change, or mount the same bound
	# forearm mesh on an established bow view if the first dressing came later.
	var anchor: MeshInstance3D
	var found := false
	for raw in rig.find_children("*", "MeshInstance3D", true, false):
		var view := raw as MeshInstance3D
		if not bool(view.get_meta("bow_view_arms", false)) or view.skin != body.skin or view.mesh == null: continue
		if _is_bow_dressing(view):
			_project_surfaces(view, cloth.mesh, stage)
			found = true
			continue
		if anchor == null: anchor = view
	if found or anchor == null or stage == 0: return
	var view := MeshInstance3D.new()
	view.name = "KaelBowViewDressing"
	view.mesh = cloth.mesh
	view.skin = body.skin
	view.layers = anchor.layers
	view.custom_aabb = cloth.custom_aabb
	view.lod_bias = cloth.lod_bias
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.set_meta("bow_view_arms", true)
	anchor.add_child(view)
	if anchor.is_inside_tree(): view.global_transform = body.global_transform
	view.skeleton = view.get_path_to(rig)
	_project_surfaces(view, cloth.mesh, stage)


func _bind_target(key: String) -> void:
	var target: Dictionary = _cloth.mesh.get_meta(key)
	var indices: PackedInt32Array = target.binds
	_bones.clear()
	_positions.clear()
	_normals.clear()
	_weights = target.weights
	for bind in indices:
		var bone := _rig.find_bone(_body.skin.get_bind_name(bind))
		if bone < 0:
			_bones.clear()
			return
		var rest_to_bone := _body.skin.get_bind_pose(bind)
		_bones.append(bone)
		_positions.append(rest_to_bone * Vector3(target.point))
		_normals.append(rest_to_bone.basis.inverse().transposed() * Vector3(target.normal))


func _follow() -> void:
	if not is_inside_tree() or not is_visible_in_tree() or _bones.is_empty(): return
	# If acquired while a close camera already owns the body's shadow mode,
	# follow that body both into the close view and when it becomes visible again.
	if _cloth.cast_shadow != _body.cast_shadow: _cloth.cast_shadow = _body.cast_shadow
	var point := Vector3.ZERO
	var outward := Vector3.ZERO
	for i in _bones.size():
		var pose := _rig.get_bone_global_pose(_bones[i])
		point += (pose * _positions[i]) * _weights[i]
		outward += (pose.basis.inverse().transposed() * _normals[i]) * _weights[i]
	outward = (_rig.global_basis.inverse().transposed() * outward).normalized()
	var up := Vector3.UP if absf(outward.dot(Vector3.UP)) < .96 else Vector3.FORWARD
	global_transform = Transform3D(Basis.looking_at(-outward, up), _rig.to_global(point))
