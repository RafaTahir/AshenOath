extends RefCounted

const WINDOWS := "res://assets/characters/glassmoth_wing_windows.res"
const MEMBRANE := "M11_BoundedWingMembrane"
const RUFF := "res://assets/characters/glassmoth_thoracic_ruff.res"


static func dress(actor: Node3D) -> void:
	var body := actor.find_child("M11_RuntimeAssembly", true, false) as MeshInstance3D
	if body == null or body.mesh == null: return
	_dress_thorax(body)
	if not ResourceLoader.exists(WINDOWS): return
	for surface in body.mesh.get_surface_count():
		var native := body.get_active_material(surface) as BaseMaterial3D
		if native == null or native.resource_name != MEMBRANE: continue
		if native.resource_path == WINDOWS: return
		var windows := load(WINDOWS) as BaseMaterial3D
		if windows != null: body.set_surface_override_material(surface, windows)
		return

static func _dress_thorax(body: MeshInstance3D) -> void:
	if body.skin == null or body.has_node(^"ThoracicRuff"): return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null or not ResourceLoader.exists(RUFF, "ArrayMesh"): return
	var original: BaseMaterial3D
	for i in body.mesh.get_surface_count():
		var material := body.get_active_material(i) as BaseMaterial3D
		if material != null and material.resource_name == &"M11_RecoveryAtlas":
			original = material
			break
	if original == null: return
	var cut := load(RUFF) as ArrayMesh
	if cut == null or cut.get_surface_count() != 2: return
	var underfur := original.duplicate(false) as BaseMaterial3D
	underfur.vertex_color_use_as_albedo = true
	underfur.vertex_color_is_srgb = true
	var ruff := MeshInstance3D.new()
	ruff.name = &"ThoracicRuff"
	ruff.mesh = cut
	ruff.set_surface_override_material(0,underfur)
	ruff.skin = body.skin
	ruff.layers = body.layers
	ruff.cast_shadow = body.cast_shadow
	ruff.visibility_range_begin = body.visibility_range_begin
	ruff.visibility_range_end = body.visibility_range_end
	ruff.visibility_range_begin_margin = body.visibility_range_begin_margin
	ruff.visibility_range_end_margin = body.visibility_range_end_margin
	ruff.visibility_range_fade_mode = body.visibility_range_fade_mode
	ruff.lod_bias = body.lod_bias
	ruff.custom_aabb = body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	body.add_child(ruff)
	ruff.skeleton = ruff.get_path_to(rig)
