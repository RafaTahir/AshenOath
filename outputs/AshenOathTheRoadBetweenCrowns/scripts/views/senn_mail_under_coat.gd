extends RefCounted

const ART := "res://assets/characters/senn_mail_under_coat.res"
const GARMENT := ^"SennsBuckledCoatAndMail"

static func attach(owner: Node3D) -> void:
	var body := owner.find_child("C07_MotionFittedAssembly",true,false) as MeshInstance3D
	if body == null or body.skin == null or body.has_node(GARMENT): return
	var source := body.mesh as ArrayMesh
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if source == null or rig == null or not ResourceLoader.exists(ART,"ArrayMesh"): return
	# Surface two is the native coat, sleeves and their short buckled strap.
	# Match its current material, including the actor's original colour maps.
	var coat_slot := 2
	if source.get_surface_count() <= coat_slot: return
	var cloth := body.get_active_material(coat_slot)
	var fitted := load(ART) as ArrayMesh
	if cloth == null or fitted == null or not fitted.has_meta("c07_bones"): return
	var bindings := Skin.new()
	var bones: PackedStringArray = fitted.get_meta("c07_bones")
	for key: String in bones:
		var bone := rig.find_bone(key)
		if bone < 0: return
		var slot := -1
		for i in body.skin.get_bind_count():
			var named := body.skin.get_bind_name(i)
			if named == StringName(key) or (named == &"" and body.skin.get_bind_bone(i) == bone):
				slot = i
				break
		if slot < 0: return
		bindings.add_named_bind(StringName(key),body.skin.get_bind_pose(slot))
	var coat := MeshInstance3D.new()
	coat.name = "SennsBuckledCoatAndMail"
	coat.mesh = fitted
	coat.skin = bindings
	coat.set_surface_override_material(1,cloth)
	coat.layers = body.layers
	coat.cast_shadow = body.cast_shadow
	coat.lod_bias = body.lod_bias
	coat.visibility_range_begin = body.visibility_range_begin
	coat.visibility_range_end = body.visibility_range_end
	coat.visibility_range_begin_margin = body.visibility_range_begin_margin
	coat.visibility_range_end_margin = body.visibility_range_end_margin
	coat.visibility_range_fade_mode = body.visibility_range_fade_mode
	coat.custom_aabb = body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	body.add_child(coat)
	coat.skeleton = coat.get_path_to(rig)
