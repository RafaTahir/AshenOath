extends RefCounted

const FITTED := "res://assets_external/characters_prepared/opening/tor_forge_apron.res"
const CLOTHING_SURFACE := 1

static func attach(owner: Node3D) -> void:
	var body := owner.find_child("C04_MotionFittedAssembly", true, false) as MeshInstance3D
	if body == null or body.skin == null or body.mesh == null or body.mesh.resource_path == FITTED:
		return
	if not ResourceLoader.exists(FITTED, "ArrayMesh"):
		return
	var fitted := load(FITTED) as ArrayMesh
	if fitted == null or fitted.get_surface_count() != body.mesh.get_surface_count():
		return
	body.mesh = fitted
	body.set_surface_override_material(CLOTHING_SURFACE, fitted.surface_get_material(CLOTHING_SURFACE))


static func hang_wedges(smith: Node3D) -> void:
	const WORK_BAG := "res://assets/characters/tors_wedge_bag.res"
	var body := smith.find_child("C04_MotionFittedAssembly", true, false) as MeshInstance3D
	if body == null or body.skin == null or body.has_node("BagOfIronWedges"):
		return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null or not ResourceLoader.exists(WORK_BAG, "ArrayMesh"):
		return
	var bag := load(WORK_BAG) as ArrayMesh
	if bag == null:
		return
	var part := MeshInstance3D.new()
	part.name = "BagOfIronWedges"
	part.mesh = bag
	part.skin = body.skin
	part.layers = body.layers
	part.lod_bias = body.lod_bias
	part.cast_shadow = body.cast_shadow
	part.visibility_range_begin = body.visibility_range_begin
	part.visibility_range_end = body.visibility_range_end
	part.visibility_range_begin_margin = body.visibility_range_begin_margin
	part.visibility_range_end_margin = body.visibility_range_end_margin
	part.visibility_range_fade_mode = body.visibility_range_fade_mode
	var bounds := body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	part.custom_aabb = bounds.merge(bag.get_aabb())
	body.add_child(part)
	part.skeleton = part.get_path_to(rig)
