extends RefCounted

const COAT := "res://assets/characters/edric_court_coat.res"


static func attach(owner: Node3D) -> void:
	var body := owner.find_child("C08_MotionFittedAssembly", true, false) as MeshInstance3D
	if body == null or body.skin == null or body.has_node("CourtBroadcloth"):
		return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null or not ResourceLoader.exists(COAT):
		return
	var fabric := load(COAT) as ArrayMesh
	if fabric == null:
		return
	var coat := MeshInstance3D.new()
	coat.name = "CourtBroadcloth"
	coat.mesh = fabric
	coat.skin = body.skin
	coat.layers = body.layers
	coat.cast_shadow = body.cast_shadow
	coat.lod_bias = body.lod_bias
	coat.visibility_range_end = body.visibility_range_end
	var bounds := body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	coat.custom_aabb = bounds.grow(0.045)
	body.add_child(coat)
	coat.skeleton = coat.get_path_to(rig)
