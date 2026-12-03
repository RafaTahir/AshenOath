extends RefCounted

const COAT := "res://assets/characters/merrows_office_coat.res"
const CLOTH := "res://assets/characters/merrow_counting_cuffs.res"


static func attach(owner: Node3D) -> void:
	var body := owner.find_child("C10_MotionFittedAssembly", true, false) as MeshInstance3D
	if body == null or body.skin == null:
		return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null: return
	_fit(body, rig, CLOTH, &"MerrowCountingCuffs")
	_fit(body, rig, COAT, &"MerrowsOfficeCoat")

static func _fit(body: MeshInstance3D, rig: Skeleton3D, path: String, part_name: StringName) -> void:
	if body.get_node_or_null(NodePath(str(part_name))) != null or not ResourceLoader.exists(path): return
	var cut := load(path) as ArrayMesh
	if cut == null:
		return
	var garment := MeshInstance3D.new()
	garment.name = part_name
	garment.mesh = cut
	garment.skin = body.skin
	garment.layers = body.layers
	garment.cast_shadow = body.cast_shadow
	garment.lod_bias = body.lod_bias
	garment.visibility_range_begin = body.visibility_range_begin
	garment.visibility_range_end = body.visibility_range_end
	garment.visibility_range_begin_margin = body.visibility_range_begin_margin
	garment.visibility_range_end_margin = body.visibility_range_end_margin
	garment.visibility_range_fade_mode = body.visibility_range_fade_mode
	garment.custom_aabb = body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	body.add_child(garment)
	garment.skeleton = garment.get_path_to(rig)
