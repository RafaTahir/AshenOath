extends MeshInstance3D

const CLOAK := "res://assets/characters/kael_travel_cloak.res"
const ROAD_WEAR := preload("res://shaders/everyday_wear.gdshader")
var traveller: CharacterBody3D
var last_forward := Vector3.ZERO
var raised := 0.0
var turned := 0.0
var dampness := 0.0
var next_fabric_sample := 0.0

static func attach(owner: Node3D) -> void:
	var body := owner.find_child("P01_MotionFittedAssembly",true,false) as MeshInstance3D
	if body == null or body.skin == null or body.has_node("TravellingCloak"): return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null or not ResourceLoader.exists(CLOAK,"ArrayMesh"): return
	var fabric := load(CLOAK) as ArrayMesh
	if fabric == null or fabric.get_blend_shape_count() != 2: return
	var worn := new()
	worn.name = "TravellingCloak"
	worn.mesh = fabric
	worn.skin = body.skin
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
	var lifted := smoothstep(.28,traveller.run_speed,speed)*lerpf(1.0,.57,dampness)
	var swing := 0.0
	if delta > .0001 and not last_forward.is_zero_approx():
		swing = clampf(-last_forward.signed_angle_to(forward,Vector3.UP)/delta*.21,-1.,1.)*lerpf(1.0,.69,dampness)
	last_forward = forward
	var router: Node = traveller.input_source
	var settings: Node = router.get("settings_manager") if router != null else null
	if settings != null and settings.settings.get("reduced_motion",false):
		if raised != 0.0: set_blend_shape_value(0,0.0)
		if turned != 0.0: set_blend_shape_value(1,0.0)
		raised = 0.0
		turned = 0.0
		return
	if not traveller.can_control:
		lifted = 0.0
		swing = 0.0
	var lift := lerpf(raised,lifted,1.-exp(-6.2*delta))
	var turn := lerpf(turned,swing,1.-exp(-lerpf(4.8,3.85,dampness)*delta))
	if absf(lift-raised) > .0001 or (lifted == 0.0 and raised != 0.0):
		raised = 0.0 if lifted == 0.0 and lift < .001 else lift
		set_blend_shape_value(0,raised)
	if absf(turn-turned) > .0001 or (swing == 0.0 and turned != 0.0):
		turned = 0.0 if swing == 0.0 and absf(turn) < .001 else turn
		set_blend_shape_value(1,turned)
