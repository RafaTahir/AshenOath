extends SkeletonModifier3D

## The restored name buys one reading of the real first reach. Sample that
## reach's clock. The original striking arm, foot plants and core exposure
## continue to belong to the prepared M03 and the encounter.
const BODY_NAME := &"M03_Connected_Anatomy_SkinnedAssembly"
var enemy: CharacterBody3D
var driver: Node
var rig: Skeleton3D
var belly := -1
var chest := -1
var neck := -1
var head := -1
var across := Vector3.ZERO
var reduced := false


static func first_reading(actor: CharacterBody3D, game: Node) -> void:
	if not is_instance_valid(actor) or not is_instance_valid(game) or str(actor.enemy_id) != "bog_wretch": return
	if int(actor.boss_phase) != 1 or actor.dead or not actor.encounter_active or actor.pending_attack_time <= 0.: return
	if not is_instance_valid(actor.visual_root) or not is_instance_valid(actor.animation_driver): return
	var skin := actor.visual_root.find_child(str(BODY_NAME), true, false) as MeshInstance3D
	if skin == null or skin.skin == null or not skin.is_visible_in_tree(): return
	var skeleton := skin.get_node_or_null(skin.skeleton) as Skeleton3D
	if skeleton == null or skeleton != actor.animation_driver.skeleton or skeleton.has_node("BogWretchReadsTheMarsh"): return
	var motion := new()
	motion.name = &"BogWretchReadsTheMarsh"
	motion.enemy = actor
	motion.driver = actor.animation_driver
	motion.rig = skeleton
	var settings: Node = game.input_router.settings_manager
	motion.reduced = is_instance_valid(settings) and bool(settings.settings.get("reduced_motion", false))
	if not motion._fit():
		motion.free()
		return
	skeleton.add_child(motion)
	# Any new action supersedes this single, already running attack packet.
	motion.driver.action_started.connect(motion._action_replaced, CONNECT_ONE_SHOT)


func _fit() -> bool:
	belly = rig.find_bone(&"spine_01")
	chest = rig.find_bone(&"spine_02")
	neck = rig.find_bone(&"neck_01")
	head = rig.find_bone(&"Head")
	var left := rig.find_bone(&"clavicle_l")
	var right := rig.find_bone(&"clavicle_r")
	if mini(mini(belly, chest), mini(neck, head)) < 0 or mini(left, right) < 0: return false
	if rig.get_bone_parent(chest) != belly or rig.get_bone_parent(head) != neck: return false
	var side := rig.get_bone_global_rest(left).origin - rig.get_bone_global_rest(right).origin
	var up := (rig.global_basis.inverse() * Vector3.UP).normalized()
	across = side.slide(up).normalized()
	return not across.is_zero_approx()


func _process_modification() -> void:
	if not _owns_reach():
		_retire()
		return
	var progress := 1. - clampf(float(enemy.pending_attack_time) / float(enemy.attack_windup_total), 0., 1.)
	if progress >= .84:
		_retire()
		return
	var breath := .56 if reduced else smoothstep(.0, .33, progress) * (1. - smoothstep(.36, .80, progress))
	var gaze := .60 if reduced else smoothstep(.025, .43, progress) * (1. - smoothstep(.47, .84, progress))
	# The waist hide, peat and amber share spine_01. Cancel its uniform
	# dilation at the immediate child, so the shoulders and wrist retain the
	# exact original global attack transforms, even on a turned native rig.
	var swell := 1. + .11 * breath
	rig.set_bone_pose_scale(belly, rig.get_bone_pose_scale(belly) * swell)
	rig.set_bone_pose_position(chest, rig.get_bone_pose_position(chest) / swell)
	rig.set_bone_pose_scale(chest, rig.get_bone_pose_scale(chest) / swell)
	_dip(neck, gaze * .048)
	_dip(head, gaze * .067)


func _dip(joint: int, pitch: float) -> void:
	var orientation := rig.get_bone_global_pose(rig.get_bone_parent(joint)).basis.orthonormalized().get_rotation_quaternion()
	var turn := Quaternion(across, pitch)
	rig.set_bone_pose_rotation(joint, (orientation.inverse() * turn * orientation * rig.get_bone_pose_rotation(joint)).normalized())


func _owns_reach() -> bool:
	return is_instance_valid(enemy) and is_instance_valid(driver) and enemy.is_visible_in_tree() and not enemy.dead \
			and enemy.encounter_active and enemy.boss_phase == 1 and enemy.stagger_time <= 0. and enemy.hit_flash_time <= 0. \
			and enemy.attack_windup_total > 0. and enemy.pending_attack_time > 0. and driver.action_active \
			and driver.current_state in ["attack", "windup"]


func _action_replaced(_action: String) -> void:
	_retire()


func _retire() -> void:
	active = false
	queue_free()
