extends RefCounted

const GARMENT := "res://assets/characters/rook_cart_coat.res"
const BODY := "C02_MotionFittedAssembly"
const PIECE := "RookReedCartCoat"


static func attach(owner: Node3D) -> void:
	var body := owner.find_child(BODY, true, false) as MeshInstance3D
	if body == null or body.skin == null or body.has_node(PIECE): return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null or not ResourceLoader.exists(GARMENT): return
	var pattern := load(GARMENT) as ArrayMesh
	if pattern == null: return
	var cloth := MeshInstance3D.new()
	cloth.name = PIECE
	cloth.mesh = pattern
	cloth.skin = body.skin
	cloth.layers = body.layers
	cloth.cast_shadow = body.cast_shadow
	cloth.custom_aabb = body.get_aabb()
	body.add_child(cloth)
	cloth.skeleton = cloth.get_path_to(rig)
