extends RefCounted

const SCARF := "res://assets/characters/nera_crossing_scarf.res"


static func attach(owner: Node3D) -> void:
	var body := owner.find_child("C12_MotionFittedAssembly", true, false) as MeshInstance3D
	if body == null or body.skin == null or body.has_node("CrossingScarfFold"):
		return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null or not ResourceLoader.exists(SCARF):
		return
	var cloth := load(SCARF) as ArrayMesh
	if cloth == null:
		return
	var fold := MeshInstance3D.new()
	fold.name = "CrossingScarfFold"
	fold.mesh = cloth
	fold.skin = body.skin
	fold.layers = body.layers
	fold.cast_shadow = body.cast_shadow
	fold.lod_bias = body.lod_bias
	fold.visibility_range_end = body.visibility_range_end
	fold.custom_aabb = body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	body.add_child(fold)
	fold.skeleton = fold.get_path_to(rig)
