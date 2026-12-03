extends RefCounted

const FORELOCK := "res://assets/characters/toma_field_forelock.res"

static func attach(owner: Node3D, path: String = FORELOCK, piece_name: StringName = &"TomaFieldForelock") -> void:
	var body := owner.find_child("C06_MotionFittedAssembly", true, false) as MeshInstance3D
	if body == null or body.skin == null or body.get_parent().has_node(NodePath(piece_name)): return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null or not ResourceLoader.exists(path, "ArrayMesh"): return
	var mesh := load(path) as ArrayMesh
	if mesh == null: return
	var piece := MeshInstance3D.new()
	piece.name = piece_name
	piece.mesh = mesh
	piece.skin = body.skin
	piece.transform = body.transform
	piece.layers = body.layers
	piece.cast_shadow = body.cast_shadow
	piece.lod_bias = body.lod_bias
	piece.visibility_range_begin = body.visibility_range_begin
	piece.visibility_range_end = body.visibility_range_end
	piece.visibility_range_begin_margin = body.visibility_range_begin_margin
	piece.visibility_range_end_margin = body.visibility_range_end_margin
	piece.visibility_range_fade_mode = body.visibility_range_fade_mode
	var bounds := body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	piece.custom_aabb = bounds.merge(mesh.get_aabb())
	body.get_parent().add_child(piece)
	piece.skeleton = piece.get_path_to(rig)
