extends RefCounted

const POCKETS := "res://assets/characters/elna_dress_pockets.res"

static func attach(owner: Node3D) -> void:
	var body := owner.find_child("C05_MotionFittedAssembly", true, false) as MeshInstance3D
	if body == null or body.skin == null or body.has_node(^"ElnasDressPockets"): return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null or not ResourceLoader.exists(POCKETS, "ArrayMesh"): return
	var cloth := load(POCKETS) as ArrayMesh
	if cloth == null: return
	var pockets := MeshInstance3D.new()
	pockets.name = "ElnasDressPockets"
	pockets.mesh = cloth
	pockets.skin = body.skin
	pockets.layers = body.layers
	pockets.lod_bias = body.lod_bias
	pockets.cast_shadow = body.cast_shadow
	pockets.visibility_range_begin = body.visibility_range_begin
	pockets.visibility_range_end = body.visibility_range_end
	pockets.visibility_range_begin_margin = body.visibility_range_begin_margin
	pockets.visibility_range_end_margin = body.visibility_range_end_margin
	pockets.visibility_range_fade_mode = body.visibility_range_fade_mode
	pockets.custom_aabb = body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	body.add_child(pockets)
	pockets.skeleton = pockets.get_path_to(rig)
