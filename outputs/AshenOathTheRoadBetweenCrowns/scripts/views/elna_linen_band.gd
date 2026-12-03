extends RefCounted

const BAND := "res://assets_external/characters_prepared/opening/elna_linen_band.res"
const COIL := "res://assets/characters/elna_iron_grey_coil.res"

static func attach(owner: Node3D) -> void:
	var body := owner.find_child("C05_MotionFittedAssembly", true, false) as MeshInstance3D
	if body == null or body.skin == null: return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null: return
	_fit(body, rig, BAND, &"ElnaLinenBand")
	_fit(body, rig, COIL, &"ElnaCombedCoil")

static func _fit(body: MeshInstance3D, rig: Skeleton3D, path: String, label: StringName) -> void:
	if body.has_node(NodePath(label)) or not ResourceLoader.exists(path, "ArrayMesh"): return
	var mesh := load(path) as ArrayMesh
	if mesh == null: return
	var piece := MeshInstance3D.new()
	piece.name = label
	piece.mesh = mesh
	piece.skin = body.skin
	piece.layers = body.layers
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.visibility_range_begin = body.visibility_range_begin
	piece.visibility_range_end = body.visibility_range_end
	piece.visibility_range_begin_margin = body.visibility_range_begin_margin
	piece.visibility_range_end_margin = body.visibility_range_end_margin
	piece.visibility_range_fade_mode = body.visibility_range_fade_mode
	piece.lod_bias = body.lod_bias
	piece.custom_aabb = body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	body.add_child(piece)
	piece.skeleton = piece.get_path_to(rig)
