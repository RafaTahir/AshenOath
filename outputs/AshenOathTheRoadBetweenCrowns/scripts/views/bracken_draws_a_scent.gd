extends MeshInstance3D

const ART := "res://assets/companions/brackens_scenting_nostrils.res"

static func fit(visual: Node3D) -> MeshInstance3D:
	if not is_instance_valid(visual) or not visual.has_meta("companion_contract"): return null
	var body := visual.find_child("M13_CompiledPrivateBody", true, false) as MeshInstance3D
	if body == null or body.skin == null or body.mesh == null: return null
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null or not ResourceLoader.exists(ART,"ArrayMesh"): return null
	var shape := load(ART) as ArrayMesh
	if shape == null or shape.get_blend_shape_count() != 1: return null
	var muzzle := new()
	muzzle.name = "BrackensScentingNostrils"
	muzzle.mesh = shape
	muzzle.skin = body.skin
	muzzle.layers = body.layers
	muzzle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	muzzle.custom_aabb = body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	muzzle.visibility_range_begin = body.visibility_range_begin
	muzzle.visibility_range_end = body.visibility_range_end
	muzzle.visibility_range_begin_margin = body.visibility_range_begin_margin
	muzzle.visibility_range_end_margin = body.visibility_range_end_margin
	muzzle.visibility_range_fade_mode = body.visibility_range_fade_mode
	muzzle.hide()
	body.add_child(muzzle)
	muzzle.skeleton = muzzle.get_path_to(rig)
	return muzzle

func begin() -> void:
	var body := get_parent() as MeshInstance3D
	set_surface_override_material(0,body.get_active_material(0))
	layers = body.layers

func breathe(t: float, reduced: bool) -> void:
	# Two short draws before he turns from the clue toward Kael.
	var air := smoothstep(.09,.30,t)*(1.-smoothstep(.32,.56,t))
	air += .77*smoothstep(.56,.73,t)*(1.-smoothstep(.78,1.05,t))
	if reduced: air = .44 if t <= 1.05 else 0.
	set_blend_shape_value(0,air)
	visible = air > .001
