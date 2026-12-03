extends RefCounted

const FORELOCK := "res://assets/characters/toma_field_forelock.res"

static func attach(owner: Node3D) -> void:
	var body := owner.find_child("C06_MotionFittedAssembly", true, false) as MeshInstance3D
	if body == null or body.skin == null or body.get_parent().has_node(^"TomaFieldForelock"): return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null or not ResourceLoader.exists(FORELOCK, "ArrayMesh"): return
	var mesh := load(FORELOCK) as ArrayMesh
	if mesh == null: return
	var hair := MeshInstance3D.new()
	hair.name = "TomaFieldForelock"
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
	var bounds := body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	hair.custom_aabb = bounds.merge(mesh.get_aabb())
	body.get_parent().add_child(hair)
	hair.skeleton = hair.get_path_to(rig)
