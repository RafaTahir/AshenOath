extends RefCounted

const GARMENT := "res://assets/characters/rook_cart_coat.res"
const CURLS := "res://assets/characters/rook_travel_curls.res"
const BODY := "C02_MotionFittedAssembly"
const PIECE := "RookReedCartCoat"


static func attach(owner: Node3D) -> void:
	var body := owner.find_child(BODY, true, false) as MeshInstance3D
	if body == null or body.skin == null: return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null: return
	_fit(body, rig, GARMENT, PIECE, body.visibility_range_end, body.cast_shadow)
	# The original groom carries the distant silhouette after these small
	# close curls lose their shape on screen.
	var far := minf(body.visibility_range_end, 9.0) if body.visibility_range_end > 0.0 else 9.0
	_fit(body, rig, CURLS, "RookTravelCurls", far, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

static func _fit(body: MeshInstance3D, rig: Skeleton3D, asset: String, part_name: String, far: float, cast_shadows: int) -> void:
	if body.has_node(NodePath(part_name)) or not ResourceLoader.exists(asset, "ArrayMesh"): return
	var pattern := load(asset) as ArrayMesh
	if pattern == null: return
	var part := MeshInstance3D.new()
	part.name = part_name
	part.mesh = pattern
	part.skin = body.skin
	part.layers = body.layers
	part.cast_shadow = cast_shadows
	part.visibility_range_end = far
	part.lod_bias = body.lod_bias
	part.custom_aabb = body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	body.add_child(part)
	part.skeleton = part.get_path_to(rig)
