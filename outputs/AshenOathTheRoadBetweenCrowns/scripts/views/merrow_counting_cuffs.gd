extends RefCounted

const CLOTH := "res://assets/characters/merrow_counting_cuffs.res"


static func attach(owner: Node3D) -> void:
	var body := owner.find_child("C10_MotionFittedAssembly", true, false) as MeshInstance3D
	if body == null or body.skin == null or body.has_node("MerrowCountingCuffs"):
		return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null or not ResourceLoader.exists(CLOTH):
		return
	var cut := load(CLOTH) as ArrayMesh
	if cut == null:
		return
	var sleeves := MeshInstance3D.new()
	sleeves.name = "MerrowCountingCuffs"
	sleeves.mesh = cut
	sleeves.skin = body.skin
	sleeves.layers = body.layers
	sleeves.cast_shadow = body.cast_shadow
	sleeves.lod_bias = body.lod_bias
	sleeves.visibility_range_begin = body.visibility_range_begin
	sleeves.visibility_range_end = body.visibility_range_end
	sleeves.visibility_range_begin_margin = body.visibility_range_begin_margin
	sleeves.visibility_range_end_margin = body.visibility_range_end_margin
	sleeves.visibility_range_fade_mode = body.visibility_range_fade_mode
	sleeves.custom_aabb = body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	body.add_child(sleeves)
	sleeves.skeleton = sleeves.get_path_to(rig)
