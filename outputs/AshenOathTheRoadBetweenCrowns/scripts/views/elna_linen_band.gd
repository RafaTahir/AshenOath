extends RefCounted

const BAND := "res://assets_external/characters_prepared/opening/elna_linen_band.res"

static func attach(owner: Node3D) -> void:
	var body := owner.find_child("C05_MotionFittedAssembly", true, false) as MeshInstance3D
	if body == null or body.skin == null or body.has_node("ElnaLinenBand"):
		return
	var skeleton := body.get_node_or_null(body.skeleton) as Skeleton3D
	if skeleton == null or not ResourceLoader.exists(BAND, "ArrayMesh"):
		return
	var mesh := load(BAND) as ArrayMesh
	if mesh == null:
		return
	var band := MeshInstance3D.new()
	band.name = "ElnaLinenBand"
	band.mesh = mesh
	band.skin = body.skin
	band.layers = body.layers
	band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	band.visibility_range_end = body.visibility_range_end
	band.lod_bias = body.lod_bias
	band.custom_aabb = body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	body.add_child(band)
	band.skeleton = band.get_path_to(skeleton)
