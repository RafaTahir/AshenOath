extends RefCounted

const CUFF := "res://assets_external/characters_prepared/opening/kael_hunter_cuff.res"

static func attach(owner: Node3D, path: String = CUFF, piece_name: StringName = &"KaelHunterCuff") -> void:
	var body := owner.find_child("P01_MotionFittedAssembly", true, false) as MeshInstance3D
	if body == null or body.skin == null:
		return
	var skeleton := body.get_node_or_null(body.skeleton) as Skeleton3D
	if skeleton == null or body.get_parent().has_node(NodePath(piece_name)):
		return
	if not ResourceLoader.exists(path, "ArrayMesh"):
		return
	var mesh := load(path) as ArrayMesh
	if mesh == null:
		return
	var piece := MeshInstance3D.new()
	piece.name = piece_name
	piece.mesh = mesh
	piece.skin = body.skin
	piece.transform = body.transform
	piece.layers = body.layers
	piece.cast_shadow = body.cast_shadow
	piece.visibility_range_begin = body.visibility_range_begin
	piece.visibility_range_end = body.visibility_range_end
	piece.visibility_range_begin_margin = body.visibility_range_begin_margin
	piece.visibility_range_end_margin = body.visibility_range_end_margin
	piece.visibility_range_fade_mode = body.visibility_range_fade_mode
	piece.lod_bias = body.lod_bias
	piece.custom_aabb = body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	body.get_parent().add_child(piece)
	piece.skeleton = piece.get_path_to(skeleton)
