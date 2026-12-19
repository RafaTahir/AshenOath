extends RefCounted

const MEND := "res://assets_external/characters_prepared/opening/anwen_shawl_mend.res"

static func attach(owner: Node3D) -> void:
	var body := owner.find_child("Anwen_Review_body", true, false) as MeshInstance3D
	if body == null or body.skin == null or body.has_node("AnwenShawlMend"):
		return
	var skeleton := body.get_node_or_null(body.skeleton) as Skeleton3D
	if skeleton == null or not ResourceLoader.exists(MEND, "ArrayMesh"):
		return
	var mend := load(MEND) as ArrayMesh
	if mend == null:
		return
	var patch := MeshInstance3D.new()
	patch.name = "AnwenShawlMend"
	patch.mesh = mend
	preload("res://scripts/views/fitted_finish.gd").dress(patch,"c01")
	patch.skin = body.skin
	patch.layers = body.layers
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch.visibility_range_end = body.visibility_range_end
	patch.lod_bias = body.lod_bias
	patch.custom_aabb = body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	body.add_child(patch)
	patch.skeleton = patch.get_path_to(skeleton)
