extends SkeletonModifier3D
## The clearing is quiet. Let the killing stroke finish, then take one breath
## over the sword already in Kael's hand. Only the original P01 bones move.

const IK = preload("res://scripts/views/character_arm_ik.gd")
const BrowWipe = preload("res://scripts/views/kael_wipes_his_brow.gd")
const LABEL := &"KaelAfterTheWychwoodBrute"
const FOLLOW_THROUGH := 1.35
const BREATH := 2.12
const JOINTS := [&"spine_01", &"spine_02", &"spine_03", &"neck_01", &"Head"]
const FLEX := [5.0, 6.5, 5.5, 6.0, 3.5]

var game: Node
var zone: Node3D
var player: CharacterBody3D
var driver: Node
var rig: Skeleton3D
var router: Node
var body: MeshInstance3D
var spine := PackedInt32Array()
var sword_arm: Dictionary
var held_sword := false
var brow_wipe: BrowWipe
var finishing_oathfire := false
var lowering_bow := false
var attack_id := 0
var settle := 0.0
var elapsed := -1.0
var ended := false
var planted := Vector3.ZERO


static func begin(host: Node) -> void:
	if not is_instance_valid(host) or host.current_zone_id != "wychwood" or not is_instance_valid(host.player): return
	if not is_instance_valid(host.story_state) or not bool(host.story_state.get_flag("wychwood_pack_cleared",false)): return
	var kael: CharacterBody3D = host.player
	var animation: Node = kael.animation_driver
	if not is_instance_valid(animation) or not is_instance_valid(animation.character_root): return
	var physical := animation.character_root.find_child("P01_MotionFittedAssembly",true,false) as MeshInstance3D
	var skeleton := animation.get_skeleton() as Skeleton3D
	if physical == null or physical.skin == null or skeleton == null or physical.get_node_or_null(physical.skeleton) != skeleton: return
	if skeleton.has_node(NodePath(LABEL)): return
	var pose := new()
	pose.name = LABEL
	pose.game = host
	pose.zone = host.zone_root
	pose.player = kael
	pose.driver = animation
	pose.rig = skeleton
	pose.body = physical
	pose.router = kael.input_source
	pose.attack_id = kael.attack_sequence_id
	pose.finishing_oathfire = kael.beam_cast_state in [kael.BEAM_STATE_RELEASING,kael.BEAM_STATE_REDRAWING]
	pose.lowering_bow = kael.bow_aiming and not kael.bow_drawing
	if not pose._free_to_settle() or not pose._bind():
		pose.free()
		return
	skeleton.add_child(pose)
	pose.zone.tree_exiting.connect(pose.retire, CONNECT_ONE_SHOT)
	pose.router.input_context_changed.connect(pose.retire.unbind(1))
	pose.router.transient_input_reset.connect(pose.retire.unbind(1))
	pose.router.gameplay_action_requested.connect(pose.retire.unbind(1))
	kael.hurt.connect(pose.retire.unbind(1))
	kael.potion_requested.connect(pose.retire)
	kael.bomb_requested.connect(pose.retire)
	kael.equipment_loadout.transition_started.connect(pose._equipment_started)
	# A temporarily unprocessed/offscreen skeleton must never queue the breath
	# for a much later return. This one-shot timer ends with the short performance.
	skeleton.get_tree().create_timer(FOLLOW_THROUGH+BREATH+.2,false).timeout.connect(pose.retire)


func _bind() -> bool:
	for key: StringName in JOINTS:
		var index := rig.find_bone(key)
		if index < 0: return false
		spine.append(index)
	return true


func _read_weapon() -> void:
	var socket := player.sword_attachment as BoneAttachment3D
	held_sword = player.equipment_loadout.active_weapon == "sword" and player.equipment_loadout.sword_drawn and is_instance_valid(socket) and socket.get_parent() == rig and socket.bone_name == &"hand_r"
	if held_sword:
		sword_arm = IK.bind_gripping_hand(rig,"r",1.)
		held_sword = not sword_arm.is_empty() and is_instance_valid(player.rig_sword_visual) and player.rig_sword_visual.is_visible_in_tree()

	brow_wipe = BrowWipe.prepare(player,rig,body,held_sword)


func _free_to_settle() -> bool:
	if not is_instance_valid(game) or not is_instance_valid(zone) or game.zone_root != zone or game.player != player or game.zone_transition_pending: return false
	if not is_instance_valid(router) or not router.is_gameplay_context() or not is_instance_valid(router.settings_manager): return false
	if bool(router.settings_manager.settings.get("reduced_motion",false)) or player.get_tree().paused: return false
	if not player.can_control or player.transition_locked or not player.is_on_floor() or player._camera_close_view or player._uses_first_person_camera(): return false
	if router.movement_vector().length_squared() > .0001 or not body.is_visible_in_tree() or body.layers == 0: return false
	if driver.dead or driver.distance_suspended or driver.story_dialogue_active or driver.story_gesture_remaining > 0. or driver.presentation_state != "" or driver.novel_injury != &"": return false
	if is_instance_valid(driver.life_modifier) and (driver.life_modifier.carried_activity != "" or driver.life_modifier.activity_prop != "" or driver.life_modifier.activity != ""): return false
	if is_instance_valid(driver.story_prop) or player.has_node(^"NovelBurden") or player.has_node(^"StoryWorkBundle"): return false
	if (player.equipment_loadout.is_transitioning() and not _redrawing()) or player.companion_gesture_time > 0. or player.hurt_react_time > 0. or player.dodge_time > 0.: return false
	if player.is_blocking() or player.field_tool_aiming or player.bow_drawing or player.is_bow_training_active(): return false
	if player.bow_aiming and (not lowering_bow or elapsed >= 0.): return false
	if player.beam_cast_state != "" and not (finishing_oathfire and elapsed < 0. and player.beam_cast_state in [player.BEAM_STATE_RELEASING,player.BEAM_STATE_REDRAWING]): return false
	if player.attack_sequence_id != attack_id or player.buffered_attack != "" or player.equipment_pending_attack != "" or player.weapon_cycle_armed: return false
	if is_instance_valid(player.camera_controller) and player.camera_controller.get_locked_combat_target() != null: return false
	return not game._story_has_active_combat()


func _process_modification_with_delta(delta: float) -> void:
	if ended: return
	if not _free_to_settle():
		retire()
		return
	if delta <= 0.: return
	var busy: bool = player.attack_anim_time > 0. or driver.has_active_action() or player.locomotion_velocity.length_squared() > .015 or player.beam_cast_state != "" or player.bow_aiming
	if elapsed < 0.:
		settle += delta
		if settle > FOLLOW_THROUGH:
			retire()
			return
		if busy: return
		_read_weapon()
		elapsed = 0.
		planted = player.global_position
	elif busy or planted.distance_squared_to(player.global_position) > .0016:
		retire()
		return
	elapsed += delta
	if elapsed >= BREATH:
		retire()
		return
	_breathe()


func _breathe() -> void:
	# A short intake, a longer lowering of the chest, and the return to the
	# ordinary guarded idle. His hips and both boots keep their planted pose.
	var lower := smoothstep(.20,.90,elapsed)*(1.-smoothstep(1.30,BREATH,elapsed))
	var inhale := smoothstep(0.,.28,elapsed)*(1.-smoothstep(.28,.76,elapsed))
	var front: Vector3 = driver.get_visible_forward().slide(Vector3.UP).normalized()
	if front.is_zero_approx(): return
	var wrist := Transform3D.IDENTITY
	var elbow := Vector3.ZERO
	var shoulder := Vector3.ZERO
	var direction := front
	if held_sword:
		wrist = rig.global_transform * rig.get_bone_global_pose(sword_arm.hand)
		elbow = IK.world(rig,sword_arm.lower)
		shoulder = IK.world(rig,sword_arm.upper)
		var hilt: Vector3 = player._sword_grip_center_world(rig)
		var towards_hilt := (hilt-IK.world(rig,spine[0])).slide(Vector3.UP).normalized()
		direction = (front+towards_hilt*.56).normalized()
	var axis := Vector3.UP.cross(direction).normalized()
	var weight := (lower-.19*inhale) * (1. if held_sword else .53)
	for i in spine.size():
		var bone := spine[i]
		var parent := rig.get_bone_parent(bone)
		var space := (rig.global_basis*rig.get_bone_global_pose(parent).basis).orthonormalized()
		var local := space.inverse()*axis
		rig.set_bone_pose_rotation(bone,Quaternion(local,deg_to_rad(float(FLEX[i]))*weight)*rig.get_bone_pose_rotation(bone))
	if held_sword:
		# Keep the drawn blade in the grip where the equipment owner left it.
		# Use the live elbow plane, with a small correction as the thorax bows.
		var aim := shoulder.direction_to(wrist.origin)
		var pole := (elbow-shoulder).slide(aim)
		if pole.length_squared() > .00001:
			IK.solve(rig,sword_arm,wrist.origin,front.cross(Vector3.UP),wrist.basis.orthonormalized(),pole,1.)

	if brow_wipe != null: brow_wipe.apply(elapsed)


func _redrawing() -> bool:
	return finishing_oathfire and elapsed < 0. and player.beam_cast_state == player.BEAM_STATE_REDRAWING


func _equipment_started(_action: String, _duration: float) -> void:
	if not _redrawing(): retire()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and is_inside_tree(): retire()


func retire() -> void:
	if ended: return
	ended = true
	if brow_wipe != null: brow_wipe.finish()
	active = false
	queue_free()


func _exit_tree() -> void:
	if brow_wipe != null: brow_wipe.finish()
