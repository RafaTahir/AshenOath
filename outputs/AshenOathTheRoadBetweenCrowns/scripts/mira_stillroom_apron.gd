extends RefCounted

const APRON_PATH := "res://assets/characters/mira_stillroom_apron.res"
const BRAID_PATH := "res://assets/characters/mira_work_braid.res"
const POT_MARK_PATH := "res://assets/characters/mira_pot_mark.res"
const FLOUR_PATH := "res://assets/characters/mira_collar_flour.res"

static func attach(owner: Node3D) -> void:
	var body := owner.find_child("C03_MotionFittedAssembly", true, false) as MeshInstance3D
	if body == null or body.skin == null:
		return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null:
		return
	_fit(body, rig, APRON_PATH, &"MiraSortingPockets")
	_fit(body, rig, BRAID_PATH, &"MiraPinnedBraid")
	_fit(body, rig, POT_MARK_PATH, &"MirasOldPotMark", false)

static func collar_flour(owner: Node3D, make: bool) -> MeshInstance3D:
	if not is_instance_valid(owner): return null
	var body := owner.find_child("C03_MotionFittedAssembly",true,false) as MeshInstance3D
	if body == null or body.skin == null: return null
	var dust := body.get_node_or_null(^"FlourInMirasCollar") as MeshInstance3D
	if dust != null or not make: return dust
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null: return null
	_fit(body,rig,FLOUR_PATH,&"FlourInMirasCollar",false)
	dust = body.get_node_or_null(^"FlourInMirasCollar") as MeshInstance3D
	if dust != null: dust.hide()
	return dust

static func _fit(body: MeshInstance3D, rig: Skeleton3D, path: String, part: StringName, casts_shadow: bool = true) -> void:
	if body.has_node(NodePath(part)) or not ResourceLoader.exists(path, "ArrayMesh"):
		return
	var mesh := load(path) as ArrayMesh
	if mesh == null:
		return
	var piece := MeshInstance3D.new()
	piece.name = part
	piece.mesh = mesh
	piece.skin = body.skin
	piece.layers = body.layers
	piece.cast_shadow = body.cast_shadow if casts_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.visibility_range_begin = body.visibility_range_begin
	piece.visibility_range_end = body.visibility_range_end
	piece.visibility_range_begin_margin = body.visibility_range_begin_margin
	piece.visibility_range_end_margin = body.visibility_range_end_margin
	piece.visibility_range_fade_mode = body.visibility_range_fade_mode
	piece.lod_bias = body.lod_bias
	var bounds := body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	piece.custom_aabb = bounds.merge(mesh.get_aabb())
	body.add_child(piece)
	piece.skeleton = piece.get_path_to(rig)
