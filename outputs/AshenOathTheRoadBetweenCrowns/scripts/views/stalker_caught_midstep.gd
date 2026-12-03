extends SkeletonModifier3D

const POSE := "res://assets/characters/wychwood_hunters/m02_interrupted_step.res"
var creature: CharacterBody3D
var settings: Node
var story: Node
var held_in_sight := 0.
var recorded := false
var clip: Animation
var joints := PackedInt32Array()
var shoulder := -1
var arm := -1
var clock := 0.

static func install(enemy: CharacterBody3D, body: MeshInstance3D, preferences: Node, state: Node) -> void:
	if body == null or not ResourceLoader.exists(POSE,"Animation"): return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null or rig.has_node(^"TheStepBesideTheCart"): return
	var take := load(POSE) as Animation
	if take == null: return
	var actor := new()
	actor.name = "TheStepBesideTheCart"
	actor.creature = enemy
	actor.settings = preferences
	actor.story = state
	actor.recorded = not is_instance_valid(state) or bool(state.get_flag("wychwood_stalker_held_step",false))
	actor.clip = take
	actor.shoulder = rig.find_bone("Shoulder.R")
	actor.arm = rig.find_bone("Arm1.R")
	for i in take.get_track_count():
		var bone := rig.find_bone(take.track_get_path(i).get_subname(0))
		if bone < 0:
			actor.free()
			return
		actor.joints.append(bone)
	rig.add_child(actor)

func _process_modification_with_delta(delta: float) -> void:
	if not is_instance_valid(creature) or creature.dead or not creature.encounter_active or not is_instance_valid(creature.player):
		clock = 0.
		held_in_sight = 0.
		return
	# Yield to the committed shoulder charge, weapon impacts and close strikes.
	# This is the narrow, quiet silhouette of the approach at the cart.
	if creature.pending_attack_time > 0. or creature.stagger_time > 0. or creature.attack_recovery_time > 0. or creature.enemy_navigation_view.rush_phase() != &"":
		clock = 0.
		held_in_sight = 0.
		return
	if not creature.can_see_player or creature.player.global_position.distance_squared_to(creature.global_position)>225.:
		clock = 0.
		held_in_sight = 0.
		return
	var rig := get_skeleton()
	var camera := get_viewport().get_camera_3d()
	if camera == null: return
	var ridge := rig.to_global(rig.get_bone_global_pose(arm).origin.lerp(rig.get_bone_global_pose(shoulder).origin,.24))
	var watched := _in_the_middle(camera,ridge)
	if is_instance_valid(settings) and bool(settings.settings.get("reduced_motion",false)):
		clock = .61
	elif not watched:
		clock = minf(clip.length,clock+maxf(0.,delta))
	if not recorded:
		held_in_sight = held_in_sight + delta if watched and clock >= .37 else 0.
		if held_in_sight >= .25 and is_instance_valid(story):
			recorded = true
			story.call_deferred("set_flag","wychwood_stalker_held_step",true)
	if clock <= 0.: return
	for i in joints.size():
		var joint := joints[i]
		var change := clip.rotation_track_interpolate(i,clock)
		rig.set_bone_pose_rotation(joint,(rig.get_bone_pose_rotation(joint)*change).normalized())

func _in_the_middle(camera: Camera3D, ridge: Vector3) -> bool:
	if not camera.is_position_in_frustum(ridge): return false
	var viewport := camera.get_viewport().get_visible_rect()
	var offset := (camera.unproject_position(ridge)-viewport.get_center()).abs()
	# Use the short dimension so turning to a landscape or portrait display
	# doesn't let the shoulder keep moving under the center of the player's gaze.
	var span := minf(viewport.size.x,viewport.size.y)
	return offset.x <= span*.23 and offset.y <= span*.29
