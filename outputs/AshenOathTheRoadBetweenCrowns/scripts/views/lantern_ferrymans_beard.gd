extends RefCounted
## The mill hand who knows the summer grain boats. Only the ferry's casting
## sites opt in. Other men using this same C06 base retain their own face.

const MODEL := "res://assets/characters/lantern_ferrymans_beard.res"
const GROOM := ^"SummerGrainBoatBeard"
const SILT := ^"HullSilt"

static func attach(actor: Node3D, under_hull: bool = false) -> void:
	if not is_instance_valid(actor): return
	var skin := actor.find_child("C06_MotionFittedAssembly", true, false) as MeshInstance3D
	if skin == null or skin.skin == null: return
	var beard := skin.get_node_or_null(GROOM) as MeshInstance3D
	if beard == null:
		var rig := skin.get_node_or_null(skin.skeleton) as Skeleton3D
		if rig == null or not ResourceLoader.exists(MODEL, "ArrayMesh"): return
		var native := load(MODEL) as ArrayMesh
		if native == null: return
		beard = _fit(skin, rig, native, &"SummerGrainBoatBeard")
	var silt := beard.get_node_or_null(SILT) as MeshInstance3D
	if under_hull and silt == null:
		var fitted_rig := beard.get_node_or_null(beard.skeleton) as Skeleton3D
		var clumps := beard.mesh.get_meta(&"hull_silt", null) as ArrayMesh
		if fitted_rig != null and clumps != null: silt = _fit(beard, fitted_rig, clumps, &"HullSilt")
	if silt != null: silt.visible = under_hull

static func _fit(skin: MeshInstance3D, rig: Skeleton3D, cut: ArrayMesh, part_name: StringName) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = part_name
	part.mesh = cut
	part.skin = skin.skin
	part.layers = skin.layers
	part.cast_shadow = skin.cast_shadow
	part.visibility_range_begin = skin.visibility_range_begin
	part.visibility_range_end = skin.visibility_range_end
	part.visibility_range_begin_margin = skin.visibility_range_begin_margin
	part.visibility_range_end_margin = skin.visibility_range_end_margin
	part.visibility_range_fade_mode = skin.visibility_range_fade_mode
	part.lod_bias = skin.lod_bias
	part.custom_aabb = skin.custom_aabb if skin.custom_aabb.has_volume() else skin.get_aabb()
	skin.add_child(part)
	part.skeleton = part.get_path_to(rig)
	return part

static func wait_at_lighter(game, boat: Node3D, preparing: bool) -> Node3D:
	# Behind the west boarding mark on dry ground. The actual moored hull
	# supplies the bearing; this figure is outside the board and post.
	var actor: Node3D = game._make_role_visual("villager_human", "characters", Vector3.ONE)
	if actor == null: return null
	var stance := Node3D.new()
	stance.name = "GrainBoatHandAtTheLighter"
	boat.get_parent().add_child(stance)
	stance.position = Vector3(2.05, 0.0, 0.96)
	stance.add_child(actor)
	game._configure_npc_animation(actor, "grain_boat_volunteer")
	var driver = actor.get_node_or_null("CharacterAnimationDriver")
	if driver == null or not driver.is_valid():
		stance.free()
		return null
	driver.sample_pose()
	var forward: Vector3 = driver.get_visible_forward().slide(Vector3.UP).normalized()
	var near_corner := boat.to_global(Vector3(-1.0, 0.0, 0.68))
	var bearing := stance.global_position.direction_to(near_corner).slide(Vector3.UP).normalized()
	if not forward.is_zero_approx() and not bearing.is_zero_approx():
		stance.rotate_y(forward.signed_angle_to(bearing, Vector3.UP))
	attach(actor, preparing)
	return stance
