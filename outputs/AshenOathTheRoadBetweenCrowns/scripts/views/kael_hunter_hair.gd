extends MeshInstance3D

const HAIR := "res://assets/characters/kael_hunter_hair.res"
var rain_shape := -1
var fibre: StandardMaterial3D
var dampness := 0.0
var last_sample := -1.0
var settling: Tween
var turn_shape := -1
var rig: Skeleton3D
var head := -1
var wearer: CharacterBody3D
var face_axis := Vector3.BACK
var last_heading := Vector3.ZERO
var turn_amount := 0.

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
	hair.turn_shape = hair.find_blend_shape_by_name(&"TurnAtTheNape")
	hair.head = skeleton.find_bone(&"Head")
	hair.rig = skeleton
	hair.wearer = owner.get_parent() as CharacterBody3D
	if hair.head >= 0:
		hair.face_axis = (skeleton.get_bone_global_rest(hair.head).basis.inverse()*Vector3.BACK).normalized()
	hair.set_physics_process(hair.turn_shape >= 0 and hair.head >= 0 and hair.wearer != null)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(rig) or not is_instance_valid(wearer): return
	var input: Node = wearer.get("input_source")
	var settings: Node = input.get("settings_manager") if input != null else null
	var quiet := is_instance_valid(settings) and bool(settings.settings.get("reduced_motion",false))
	var facing := (rig.global_basis*rig.get_bone_global_pose(head).basis*face_axis).slide(Vector3.UP).normalized()
	if not is_visible_in_tree() or layers == 0 or quiet or facing.is_zero_approx() or delta <= 0. or delta > .14:
		last_heading = Vector3.ZERO
		if turn_amount != 0.:
			turn_amount = 0.
			set_blend_shape_value(turn_shape,0.)
		return
	var angle := 0. if last_heading.is_zero_approx() else last_heading.signed_angle_to(facing,Vector3.UP)
	last_heading = facing
	# A spawn or cut can change the whole body's orientation in one frame.
	# Follow only continuous turns and let damp ends stay in their heavier groups.
	var lag := -clampf(angle/(delta*4.7),-1.,1.) if absf(angle) < .72 else 0.
	lag *= lerpf(1.,.14,dampness)
	var new_amount := lerpf(turn_amount,lag,1.-exp(-delta*lerpf(9.,12.,dampness)))
	if absf(new_amount) < .003: new_amount = 0.
	if not is_equal_approx(turn_amount,new_amount):
		turn_amount = new_amount
		set_blend_shape_value(turn_shape,turn_amount)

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
