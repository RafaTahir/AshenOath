extends MeshInstance3D

const HAIR := "res://assets/characters/kael_hunter_hair.res"
var rain_shape := -1
var fibre: StandardMaterial3D
var dampness := 0.0
var last_sample := -1.0
var settling: Tween

static func attach(owner: Node3D) -> void:
	var body := owner.find_child("P01_MotionFittedAssembly", true, false) as MeshInstance3D
	if body == null or body.skin == null or body.get_parent().has_node("KaelCrownAndNape"):
		return
	var skeleton := body.get_node_or_null(body.skeleton) as Skeleton3D
	if skeleton == null or not ResourceLoader.exists(HAIR, "ArrayMesh"): return
	var mesh := load(HAIR) as ArrayMesh
	if mesh == null: return
	var hair := new()
	hair.name = "KaelCrownAndNape"
	hair.mesh = mesh
	hair.rain_shape = hair.find_blend_shape_by_name(&"RainOnTheRoad")
	hair.skin = body.skin
	hair.transform = body.transform
	hair.layers = body.layers
	hair.cast_shadow = body.cast_shadow
	hair.lod_bias = body.lod_bias
	hair.visibility_range_begin = body.visibility_range_begin
	hair.visibility_range_end = body.visibility_range_end
	hair.visibility_range_begin_margin = body.visibility_range_begin_margin
	hair.visibility_range_end_margin = body.visibility_range_end_margin
	hair.visibility_range_fade_mode = body.visibility_range_fade_mode
	var body_bounds := body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	hair.custom_aabb = body_bounds.merge(mesh.get_aabb())
	body.get_parent().add_child(hair)
	hair.skeleton = hair.get_path_to(skeleton)

func set_road_wetness(wetness: float) -> void:
	var amount := smoothstep(.14, .91, wetness)
	if rain_shape < 0 or is_equal_approx(amount, last_sample): return
	var first_sample := last_sample < 0.0
	last_sample = amount
	if settling != null:
		settling.kill()
		settling = null
	if is_equal_approx(amount, dampness): return
	if first_sample or not is_visible_in_tree():
		_settle_locks(amount)
	else:
		settling = create_tween()
		settling.tween_method(_settle_locks, dampness, amount, .85).set_trans(Tween.TRANS_SINE)

func _settle_locks(amount: float) -> void:
	dampness = amount
	set_blend_shape_value(rain_shape, amount)
	if fibre == null:
		var dry := mesh.surface_get_material(0) as StandardMaterial3D
		if dry == null: return
		fibre = dry.duplicate() as StandardMaterial3D
		set_surface_override_material(0, fibre)
	# Keep the ash-brown ends visible even when the umber roots are soaked.
	fibre.albedo_color = Color.WHITE.lerp(Color(.69, .70, .73), amount)
	fibre.roughness = lerpf(.76, .46, amount)
