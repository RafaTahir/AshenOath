extends RefCounted

const COILS := "res://assets/characters/vale_silver_coils.res"

static func attach(owner: Node3D) -> void:
	var body := owner.find_child("C09_MotionFittedAssembly", true, false) as MeshInstance3D
	if body == null or body.skin == null or body.has_node("ValeCloseCoils"):
		return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null or not ResourceLoader.exists(COILS):
		return
	var hair := MeshInstance3D.new()
	hair.name = "ValeCloseCoils"
	hair.mesh = load(COILS) as ArrayMesh
	hair.skin = body.skin
	hair.layers = body.layers
	hair.lod_bias = body.lod_bias
	hair.visibility_range_end = body.visibility_range_end
	hair.cast_shadow = body.cast_shadow
	hair.custom_aabb = body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	body.add_child(hair)
	hair.skeleton = hair.get_path_to(rig)
