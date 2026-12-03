extends RefCounted
## Called only for the native Wychwood Brute. Other M20 roles keep their
## original pair of hands. A missing streamed part leaves that body intact.

const BODY := "res://assets/characters/wychwood_brute_root_body.res"
const GRIP := "res://assets/characters/wychwood_brute_root_grip.res"


static func install(body: MeshInstance3D,rig: Skeleton3D) -> void:
	if body == null or body.mesh == null or body.skin == null or rig == null or body.has_node("WychwoodRootHand"): return
	if not ResourceLoader.exists(BODY,"ArrayMesh") or not ResourceLoader.exists(GRIP,"ArrayMesh"): return
	var variant := load(BODY) as ArrayMesh
	var hand := load(GRIP) as ArrayMesh
	if variant == null or hand == null or variant.get_surface_count() != body.mesh.get_surface_count(): return
	var materials: Array[Material] = []
	for i in body.mesh.get_surface_count(): materials.append(body.get_active_material(i))
	var addition := MeshInstance3D.new()
	addition.name="WychwoodRootHand"
	addition.mesh=hand
	addition.skin=body.skin
	addition.layers=body.layers
	addition.cast_shadow=body.cast_shadow
	addition.visibility_range_begin=body.visibility_range_begin
	addition.visibility_range_end=body.visibility_range_end
	addition.visibility_range_begin_margin=body.visibility_range_begin_margin
	addition.visibility_range_end_margin=body.visibility_range_end_margin
	addition.visibility_range_fade_mode=body.visibility_range_fade_mode
	addition.lod_bias=body.lod_bias
	addition.custom_aabb=body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	body.add_child(addition)
	addition.skeleton=addition.get_path_to(rig)
	body.mesh=variant
	for i in materials.size(): body.set_surface_override_material(i,materials[i])
