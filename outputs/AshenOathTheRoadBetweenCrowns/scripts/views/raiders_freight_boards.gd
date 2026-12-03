extends RefCounted
## The cart Raider wears these three freight boards beneath its separate
## forearm shield. The finished mesh follows only its existing head and spine.
const ART := "res://assets/characters/wychwood_raider_freight_boards.res"
const NAME := &"RaidersBrokenFreightBoards"
const FOOT := "res://assets/characters/wychwood_raider_bound_foot.res"

static func install(enemy: CharacterBody3D, settings: Node = null) -> void:
	if not is_instance_valid(enemy) or enemy.get("enemy_id") != "wychwood_raider" or enemy.get_meta("wychwood_wave",-1) != 3: return
	var body:=enemy.find_child("M19_Connected_Anatomy_SkinnedAssembly",true,false) as MeshInstance3D
	if body==null or body.mesh==null or body.skin==null: return
	var rig:=body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig==null or rig.find_bone(&"Head")<0 or rig.find_bone(&"spine_03")<0: return
	var gear := _wear(body, rig, ART, NAME)
	if gear != null:
		preload("res://scripts/views/raider_shadowed_cheek.gd").install(gear,rig,enemy,settings)
	_wear(body, rig, FOOT, &"HideAroundTheLeftFoot")

static func _wear(body: MeshInstance3D, rig: Skeleton3D, path: String, piece: StringName) -> MeshInstance3D:
	if body.has_node(NodePath(piece)) or not ResourceLoader.exists(path,"ArrayMesh"): return null
	var fitted := load(path) as ArrayMesh
	if fitted == null: return null
	var gear:=MeshInstance3D.new()
	gear.name=piece
	gear.mesh=fitted
	gear.skin=body.skin
	gear.layers=body.layers
	gear.cast_shadow=body.cast_shadow
	gear.lod_bias=body.lod_bias
	gear.custom_aabb=body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb().grow(.05)
	gear.visibility_range_begin=body.visibility_range_begin
	gear.visibility_range_end=body.visibility_range_end
	gear.visibility_range_begin_margin=body.visibility_range_begin_margin
	gear.visibility_range_end_margin=body.visibility_range_end_margin
	gear.visibility_range_fade_mode=body.visibility_range_fade_mode
	body.add_child(gear)
	gear.skeleton=gear.get_path_to(rig)
	return gear
