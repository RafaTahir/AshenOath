extends RefCounted

const HEALED_SHIN := "res://assets/characters/wychwood_hunters/m02_healed_shin.res"


static func dress(body: MeshInstance3D, rig: Skeleton3D) -> void:
	if body.name != &"Body_lod0" or body.skin == null or body.has_node("HealedLeftShin"):
		return
	if rig.find_bone("Leg2.L") < 0 or rig.find_bone("Leg3.L") < 0:
		return
	if not ResourceLoader.exists(HEALED_SHIN, "ArrayMesh"):
		return
	var surface := load(HEALED_SHIN) as ArrayMesh
	if surface == null:
		return
	var scar := MeshInstance3D.new()
	scar.name = "HealedLeftShin"
	scar.mesh = surface
	scar.skin = body.skin
	scar.layers = body.layers
	scar.lod_bias = body.lod_bias
	scar.visibility_range_begin = body.visibility_range_begin
	scar.visibility_range_end = body.visibility_range_end
	scar.visibility_range_begin_margin = body.visibility_range_begin_margin
	scar.visibility_range_end_margin = body.visibility_range_end_margin
	scar.visibility_range_fade_mode = body.visibility_range_fade_mode
	scar.custom_aabb = body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	scar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(scar)
	scar.skeleton = scar.get_path_to(rig)
