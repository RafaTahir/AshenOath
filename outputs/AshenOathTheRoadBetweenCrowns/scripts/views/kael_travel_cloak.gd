extends MeshInstance3D

const CLOAK := "res://assets/characters/kael_travel_cloak.res"
const ROAD_WEAR := preload("res://shaders/everyday_wear.gdshader")
var traveller: CharacterBody3D
var last_forward := Vector3.ZERO
var raised := 0.0
var turned := 0.0
var dampness := 0.0
var next_fabric_sample := 0.0
var armature: Skeleton3D
var left_foot := -1
var right_foot := -1
var footfall := Vector2.ZERO
var forward_fold := -1
var rear_fold := -1
var shoulder_weight := Vector2.ZERO

static func attach(owner: Node3D) -> void:
	var body := owner.find_child("P01_MotionFittedAssembly",true,false) as MeshInstance3D
	if body == null or body.skin == null or body.has_node("TravellingCloak"): return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null or not ResourceLoader.exists(CLOAK,"ArrayMesh"): return
	var fabric := load(CLOAK) as ArrayMesh
	if fabric == null or fabric.get_blend_shape_count() < 2: return
	var worn := new()
	worn.name = "TravellingCloak"
	worn.mesh = fabric
	preload("res://scripts/views/fitted_finish.gd").dress(worn,"cloak")
	worn.skin = body.skin
	worn.forward_fold = worn.find_blend_shape_by_name("ForwardShoulder")
	worn.rear_fold = worn.find_blend_shape_by_name("GatheredShoulder")
	worn.layers = body.layers
	worn.lod_bias = body.lod_bias
	worn.visibility_range_begin = body.visibility_range_begin
	worn.visibility_range_end = body.visibility_range_end
	worn.visibility_range_begin_margin = body.visibility_range_begin_margin
	worn.visibility_range_end_margin = body.visibility_range_end_margin
	worn.visibility_range_fade_mode = body.visibility_range_fade_mode
	worn.cast_shadow = body.cast_shadow
	worn.custom_aabb = body.get_aabb().merge(fabric.get_aabb()).grow(.055)
	worn.traveller = owner.get_parent() as CharacterBody3D
	if fabric.get_blend_shape_count() >= 4:
		worn.armature = rig
		worn.left_foot = rig.find_bone("foot_l")
		worn.right_foot = rig.find_bone("foot_r")
	body.add_child(worn)
	worn.skeleton = worn.get_path_to(rig)
	worn.set_physics_process(worn.traveller != null)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(traveller) or not is_visible_in_tree(): return
	var driver: Node = traveller.animation_driver
	if driver == null: return
	var forward: Vector3 = driver.get_visible_forward()
	if forward.is_zero_approx(): return
	next_fabric_sample -= delta
	if next_fabric_sample <= 0.0:
		next_fabric_sample = .50
		var wear := material_overlay as ShaderMaterial
		dampness = clampf(float(wear.get_shader_parameter("wetness")),0.0,1.0) if wear != null and wear.shader == ROAD_WEAR else 0.0
	var speed := traveller.get_real_velocity().slide(Vector3.UP).length()
	# The wear overlay already knows about rain, shelter, washing and drying.
	# The soaked hem hangs nearer the back even as Kael keeps the same pace.
	# Only forward motion billows the whole back panel. Side/back steps
	# fold the trailing corner independently, leaving the pack in place.
	var ground := traveller.get_real_velocity().slide(Vector3.UP)
	var heading := forward.slide(Vector3.UP).normalized()
	var advance := ground.dot(heading)
	var drift := ground.dot(heading.cross(Vector3.UP))
	var lifted := smoothstep(.28,traveller.run_speed,maxf(0.,advance)+.30*absf(drift))*lerpf(1.0,.57,dampness)
	var swing := 0.0
	if delta > .0001 and not last_forward.is_zero_approx():
		swing = clampf(-last_forward.signed_angle_to(forward,Vector3.UP)/delta*.21,-1.,1.)*lerpf(1.0,.69,dampness)
	# Let the outside edge travel on strafes. Damp sudden direction changes
	# and leave space for the raised shoulder and boot folds.
	swing = clampf(swing-.38*clampf(drift/maxf(.1,traveller.run_speed),-1.,1.)*(1.-.45*dampness),-1.,1.)
	last_forward = forward
	var router: Node = traveller.input_source
	var settings: Node = router.get("settings_manager") if router != null else null
	var still := settings != null and bool(settings.settings.get("reduced_motion",false))
	_shoulder_folds(delta, still)
	if still:
		if raised != 0.0: set_blend_shape_value(0,0.0)
		if turned != 0.0: set_blend_shape_value(1,0.0)
		raised = 0.0
		turned = 0.0
		if not footfall.is_zero_approx():
			footfall = Vector2.ZERO
			set_blend_shape_value(2, 0.0)
			set_blend_shape_value(3, 0.0)
		return
	if not traveller.can_control:
		lifted = 0.0
		swing = 0.0
	var gathered := maxf(shoulder_weight.x,shoulder_weight.y)
	swing *= 1.-.38*gathered
	lifted *= 1.-.27*gathered
	var lift := lerpf(raised,lifted,1.-exp(-6.2*delta))
	var turn := lerpf(turned,swing,1.-exp(-lerpf(4.8,3.85,dampness)*delta))
	if absf(lift-raised) > .0001 or (lifted == 0.0 and raised != 0.0):
		raised = 0.0 if lifted == 0.0 and lift < .001 else lift
		set_blend_shape_value(0,raised)
	if absf(turn-turned) > .0001 or (swing == 0.0 and turned != 0.0):
		turned = 0.0 if swing == 0.0 and absf(turn) < .001 else turn
		set_blend_shape_value(1,turned)
	_step_fold(speed, delta)

func _shoulder_folds(delta: float, still: bool) -> void:
	if forward_fold < 0 or rear_fold < 0: return
	var target := Vector2.ZERO
	if traveller.bow_pose_aim > 0. and traveller.is_bow_pose_active():
		var lift := clampf(float(traveller.bow_pose_aim), 0., 1.)
		var draw := clampf(float(traveller.bow_draw_time) / maxf(.001, traveller.get_bow_draw_duration()), 0., 1.)
		target = Vector2(lift, lift * lerpf(.31, 1., draw))
	if target == Vector2.ZERO and shoulder_weight == Vector2.ZERO: return
	# The projected silhouette follows the held pose directly in Reduced Motion.
	# With motion enabled the loose edge falls a little later than the arm.
	var rate := 15. if target.length_squared() > shoulder_weight.length_squared() else lerpf(8., 5.8, dampness)
	shoulder_weight = target if still else shoulder_weight.lerp(target, 1.-exp(-rate*delta))
	if shoulder_weight.distance_squared_to(target) < .000001: shoulder_weight = target
	set_blend_shape_value(forward_fold, shoulder_weight.x)
	set_blend_shape_value(rear_fold, shoulder_weight.y)

func _step_fold(speed: float, delta: float) -> void:
	if left_foot < 0 or right_foot < 0 or not is_instance_valid(armature): return
	var target := Vector2.ZERO
	if traveller.can_control and traveller.is_on_floor() and speed > .25:
		# Measure which foot trails Kael in his actual direction of travel.
		# Backsteps and strafes keep the same relationship to the cloth.
		var travel := traveller.get_real_velocity().slide(Vector3.UP).normalized()
		var feet := armature.get_bone_global_pose(right_foot).origin - armature.get_bone_global_pose(left_foot).origin
		var stride := (armature.global_basis * feet).dot(travel)
		var fullness := smoothstep(.04, .43, absf(stride)) * smoothstep(.25, 1.65, speed)
		fullness *= lerpf(1.0, .46, dampness) * (1.-.29*raised-.19*absf(turned))
		target = Vector2(fullness, 0.0) if stride > 0.0 else Vector2(0.0, fullness)
	if target == Vector2.ZERO and footfall == Vector2.ZERO: return
	footfall = footfall.lerp(target, 1.0 - exp(-lerpf(9.6, 6.4, dampness) * delta))
	if footfall.length_squared() < .000001 and target == Vector2.ZERO: footfall = Vector2.ZERO
	set_blend_shape_value(2, footfall.x)
	set_blend_shape_value(3, footfall.y)
