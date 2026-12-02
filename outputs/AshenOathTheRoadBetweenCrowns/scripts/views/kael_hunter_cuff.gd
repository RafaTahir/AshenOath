extends RefCounted

const CUFF := "res://assets_external/characters_prepared/opening/kael_hunter_cuff.res"

static func attach(owner: Node3D) -> void:
	var body := owner.find_child("P01_MotionFittedAssembly", true, false) as MeshInstance3D
	if body == null or body.skin == null:
		return
	var skeleton := body.get_node_or_null(body.skeleton) as Skeleton3D
	if skeleton == null or body.get_parent().has_node("KaelHunterCuff"):
		return
	if not ResourceLoader.exists(CUFF, "ArrayMesh"):
		return
	var mesh := load(CUFF) as ArrayMesh
	if mesh == null:
		return
	var cuff := MeshInstance3D.new()
	cuff.name = "KaelHunterCuff"
	cuff.mesh = mesh
	cuff.skin = body.skin
	cuff.transform = body.transform
	cuff.layers = body.layers
	cuff.visibility_range_end = body.visibility_range_end
	cuff.visibility_range_end_margin = body.visibility_range_end_margin
	cuff.visibility_range_fade_mode = body.visibility_range_fade_mode
	cuff.lod_bias = body.lod_bias
	cuff.custom_aabb = body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	body.get_parent().add_child(cuff)
	cuff.skeleton = cuff.get_path_to(skeleton)
