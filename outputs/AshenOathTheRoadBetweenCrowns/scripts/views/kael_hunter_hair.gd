extends RefCounted

const HAIR := "res://assets/characters/kael_hunter_hair.res"

static func attach(owner: Node3D) -> void:
	var body := owner.find_child("P01_MotionFittedAssembly", true, false) as MeshInstance3D
	if body == null or body.skin == null or body.get_parent().has_node("KaelCrownAndNape"):
		return
	var skeleton := body.get_node_or_null(body.skeleton) as Skeleton3D
	if skeleton == null or not ResourceLoader.exists(HAIR, "ArrayMesh"): return
	var mesh := load(HAIR) as ArrayMesh
	if mesh == null: return
	var hair := MeshInstance3D.new()
	hair.name = "KaelCrownAndNape"
	hair.mesh = mesh
	hair.skin = body.skin
	hair.transform = body.transform
	hair.layers = body.layers
	hair.cast_shadow = body.cast_shadow
	hair.lod_bias = body.lod_bias
	hair.visibility_range_begin = body.visibility_range_begin
	hair.visibility_range_end = body.visibility_range_end
	hair.visibility_range_begin_margin = body.visibility_range_begin_margin
	hair.visibility_range_end_margin = body.visibility_range_end_margin
	hair.visibility_range_fade_mode = body.visibility_range_fade_mode
	var body_bounds := body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	hair.custom_aabb = body_bounds.merge(mesh.get_aabb())
	body.get_parent().add_child(hair)
	hair.skeleton = hair.get_path_to(skeleton)
