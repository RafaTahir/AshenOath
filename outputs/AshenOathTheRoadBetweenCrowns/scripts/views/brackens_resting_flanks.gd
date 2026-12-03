extends MeshInstance3D

const ART := "res://assets/companions/brackens_resting_flanks.res"

static func fit(visual: Node3D):
	if not is_instance_valid(visual) or not visual.has_meta("companion_contract"): return null
	var body := visual.find_child("M13_CompiledPrivateBody",true,false) as MeshInstance3D
	if body == null or body.skin == null: return null
	var existing := body.get_node_or_null("BrackensRestingFlanks")
	if existing != null: return existing
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null or not ResourceLoader.exists(ART,"ArrayMesh"): return null
	var shape := load(ART) as ArrayMesh
	if shape == null or shape.get_blend_shape_count() != 1: return null
	var flank := new()
	flank.name = &"BrackensRestingFlanks"
	flank.mesh = shape
	flank.skin = body.skin
	flank.layers = body.layers
	flank.lod_bias = body.lod_bias
	flank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flank.visibility_range_begin = body.visibility_range_begin
	flank.visibility_range_end = body.visibility_range_end
	flank.visibility_range_begin_margin = body.visibility_range_begin_margin
	flank.visibility_range_end_margin = body.visibility_range_end_margin
	flank.visibility_range_fade_mode = body.visibility_range_fade_mode
	flank.custom_aabb = body.get_aabb().grow(.04)
	flank.set_surface_override_material(0,body.get_active_material(0))
	flank.hide()
	body.add_child(flank)
	flank.skeleton = flank.get_path_to(rig)
	return flank

func rest(progress: float, quiet: bool) -> void:
	var pressure := .53 if quiet else smoothstep(.21,.39,progress)*(1.-smoothstep(.39,.60,progress))
	if not quiet: pressure += .72*smoothstep(.60,.73,progress)*(1.-smoothstep(.74,.89,progress))
	set_blend_shape_value(0,pressure)
	visible = pressure > .018
