extends RefCounted

const GROOM := "res://assets/characters/wychwood_hunters/m01_forearm_nap.res"


static func dress(body: MeshInstance3D, rig: Skeleton3D) -> void:
	if body.name != &"M01_Connected_Anatomy_SkinnedAssembly" or body.skin == null or body.has_node("CoarseForearmHair"):
		return
	if not ResourceLoader.exists(GROOM,"ArrayMesh"): return
	var fitted := load(GROOM) as ArrayMesh
	if fitted == null: return
	var nap := MeshInstance3D.new()
	nap.name="CoarseForearmHair"
	nap.mesh=fitted
	nap.skin=body.skin
	nap.layers=body.layers
	nap.lod_bias=body.lod_bias
	nap.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	nap.visibility_range_begin=body.visibility_range_begin
	nap.visibility_range_end=body.visibility_range_end
	nap.visibility_range_begin_margin=body.visibility_range_begin_margin
	nap.visibility_range_end_margin=body.visibility_range_end_margin
	nap.visibility_range_fade_mode=body.visibility_range_fade_mode
	nap.custom_aabb=body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	body.add_child(nap)
	nap.skeleton=nap.get_path_to(rig)
