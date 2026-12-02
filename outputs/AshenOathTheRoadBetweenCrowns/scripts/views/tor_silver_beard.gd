extends RefCounted

const GROOM := "res://assets/characters/tor_silver_beard.res"


static func attach(owner: Node3D) -> void:
	var body := owner.find_child("C04_MotionFittedAssembly", true, false) as MeshInstance3D
	if body == null or body.skin == null or body.has_node("TorClippedBeard"):
		return
	var skeleton := body.get_node_or_null(body.skeleton) as Skeleton3D
	if skeleton == null or not ResourceLoader.exists(GROOM, "ArrayMesh"):
		return
	var cut := load(GROOM) as ArrayMesh
	if cut == null:
		return
	var hair := MeshInstance3D.new()
	hair.name = "TorClippedBeard"
	hair.mesh = cut
	hair.skin = body.skin
	hair.layers = body.layers
	hair.lod_bias = body.lod_bias
	hair.visibility_range_begin = body.visibility_range_begin
	hair.visibility_range_end = body.visibility_range_end
	hair.visibility_range_begin_margin = body.visibility_range_begin_margin
	hair.visibility_range_end_margin = body.visibility_range_end_margin
	hair.visibility_range_fade_mode = body.visibility_range_fade_mode
	hair.custom_aabb = body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	# The native chin already casts the beard's silhouette. Its clipped fibres
	# sit within a millimetre of it and do not need a second shadow pass.
	hair.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(hair)
	hair.skeleton = hair.get_path_to(skeleton)
