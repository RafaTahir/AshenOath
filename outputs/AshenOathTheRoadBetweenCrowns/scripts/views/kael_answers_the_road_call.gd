extends "res://scripts/views/mira_hand_fit.gd"

## A physical answer on the accepted road truce, using P01's two live hands.
## The following wave and every player input retain their usual ownership.
const DURATION := 1.63
const NAME := &"KaelAnswersTheRoadCall"

var host: Node
var zone: Node3D
var kael: CharacterBody3D
var model: MeshInstance3D
var router: Node
var raid_direction := Vector3.ZERO
var start_position := Vector3.ZERO
var attack_id := 0
var still := false
var elapsed := 0.
var finished := false
var sockets: Array[BoneAttachment3D] = []
var joints := PackedInt32Array()
var open_digits: Array[Quaternion] = []


static func begin(game: Node, raider: Node3D) -> void:
	if not is_instance_valid(game) or not is_instance_valid(raider) or game.current_zone_id != "wychwood": return
	if raider.get("enemy_id") != "wychwood_raider" or not is_instance_valid(game.zone_root) or not game.zone_root.is_ancestor_of(raider): return
	if not game.story_state.get_flag("wychwood_raider_spared", false) or not is_instance_valid(game.player): return
	var player: CharacterBody3D = game.player
	var animation: Node = player.animation_driver
	if not is_instance_valid(animation) or not is_instance_valid(animation.character_root): return
	var skin := animation.character_root.find_child("P01_MotionFittedAssembly",true,false) as MeshInstance3D
	var skeleton: Skeleton3D = animation.get_skeleton()
	if skin == null or skin.skin == null or skeleton == null or skin.get_node_or_null(skin.skeleton) != skeleton: return
	if skeleton.has_node(NodePath(NAME)): return
	var sign := new()
	sign.name = NAME
	sign.host = game
	sign.kael = player
	sign.zone = game.zone_root
	sign.model = skin
	sign.router = player.input_source
	sign.attack_id = player.attack_sequence_id
	sign.start_position = player.global_position
	sign.raid_direction = (raider.global_position - player.global_position).slide(Vector3.UP).normalized()
	sign.still = is_instance_valid(game.settings) and bool(game.settings.settings.get("reduced_motion",false))
	if sign.raid_direction.is_zero_approx() or not sign.fit(animation) or not sign._fit_digits() or not sign._available():
		sign.free()
		return
	skeleton.add_child(sign)
	sign.zone.tree_exiting.connect(sign.retire, CONNECT_ONE_SHOT)
	sign.router.input_context_changed.connect(sign.retire.unbind(1))
	sign.router.transient_input_reset.connect(sign.retire.unbind(1))
	sign.router.gameplay_action_requested.connect(sign.retire.unbind(1))
	player.hurt.connect(sign.retire.unbind(1))
	player.potion_requested.connect(sign.retire)
	player.bomb_requested.connect(sign.retire)
	player.equipment_loadout.transition_started.connect(sign.retire.unbind(2))
	# If a cut or visibility change suspends evaluation, the gesture should
	# never start over the next time the mesh comes back into view.
	skeleton.get_tree().create_timer(DURATION+.1,false).timeout.connect(sign.retire)


func _fit_digits() -> bool:
	for node in rig.get_children():
		var socket := node as BoneAttachment3D
		if socket != null and (socket.bone_name in [&"hand_l",&"hand_r"] or socket.bone_idx in [int(arms[0].hand),int(arms[1].hand)]):
			sockets.append(socket)
	for arm: Dictionary in arms:
		var side := float(arm.side)
		var suffix := "l" if side < 0. else "r"
		var palm_frame := (arm.frame as Basis).inverse()
		var wrist := rig.get_bone_global_rest(int(arm.hand)).basis
		for digit: String in ["thumb","index","middle","ring","pinky"]:
			var spread: float = {"thumb":-.34,"index":-.13,"middle":-.033,"ring":.06,"pinky":.17}[digit]
			for k in range(1,4):
				var i := rig.find_bone("%s_0%d_%s"%[digit,k,suffix])
				if i < 0: return false
				var local := rig.get_bone_global_rest(i).basis.inverse()*wrist
				var out := (local*palm_frame.z*side).normalized()
				var curl := (local*palm_frame.y.cross(palm_frame.z*side)).normalized()
				var flex := .09 if digit in ["thumb","ring","pinky"] else .034
				var turn := Quaternion(out,spread*side if k == 1 else 0.) * Quaternion(curl,flex*float(k)/3.)
				joints.append(i)
				open_digits.append(rig.get_bone_rest(i).basis.orthonormalized().get_rotation_quaternion()*turn)
	return true


func _available() -> bool:
	if finished or not is_instance_valid(host) or not is_instance_valid(zone) or zone.is_queued_for_deletion() or host.zone_root != zone or host.zone_transition_pending: return false
	if not is_instance_valid(kael) or host.player != kael or not kael.can_control or kael.transition_locked or not kael.is_on_floor(): return false
	if kael.get_tree().paused or not is_instance_valid(router) or not router.is_gameplay_context() or router.movement_vector().length_squared() > .0001: return false
	if not is_instance_valid(driver) or driver.dead or driver.has_active_action() or driver.distance_suspended or driver.story_dialogue_active or driver.story_gesture_remaining > 0. or driver.presentation_state != "": return false
	if not is_instance_valid(model) or model.layers == 0 or not model.is_visible_in_tree() or model.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: return false
	if kael._camera_close_view or kael._uses_first_person_camera() or kael.attack_sequence_id != attack_id or kael.hurt_react_time > 0. or kael.dodge_time > 0.: return false
	if kael.attack_anim_time > 0. or kael.is_blocking() or kael.bow_aiming or kael.bow_drawing or kael.field_tool_aiming or kael.beam_cast_state != "": return false
	if kael.buffered_attack != "" or kael.equipment_pending_attack != "" or kael.weapon_cycle_armed or kael.companion_gesture_time > 0.: return false
	if kael.equipment_loadout == null or kael.equipment_loadout.is_transitioning() or kael.equipment_loadout.is_drawn() or is_instance_valid(driver.story_prop): return false
	if kael.has_node(^"OpeningWaterCup") or kael.has_node(^"NovelBurden") or kael.has_node(^"StoryWorkBundle"): return false
	if is_instance_valid(driver.life_modifier) and (driver.life_modifier.carried_activity != "" or driver.life_modifier.activity_prop != "" or driver.life_modifier.activity != ""): return false
	if kael.global_position.distance_squared_to(start_position) > .0064: return false
	if driver.get_visible_forward().dot(raid_direction) < .32: return false
	for socket: BoneAttachment3D in sockets:
		if not is_instance_valid(socket) or not socket.is_visible_in_tree(): continue
		for child in socket.find_children("*","GeometryInstance3D",true,false):
			var held := child as GeometryInstance3D
			if held.layers != 0 and held.is_visible_in_tree(): return false
	return true


func _process_modification_with_delta(delta: float) -> void:
	if finished: return
	if not _available():
		retire()
		return
	elapsed += maxf(0.,delta)
	if elapsed >= (1.2 if still else DURATION):
		retire()
		return
	# The Raider can stand a little to one side. Address it within the
	# actor's real reach, without turning Kael or taking his camera.
	var front: Vector3 = driver.get_visible_forward().slide(Vector3.UP).normalized()
	var angle := clampf(front.signed_angle_to(raid_direction,Vector3.UP),-.38,.38)
	front = front.rotated(Vector3.UP,angle)
	var right := IK.world(rig,int(arms[0].upper)).direction_to(IK.world(rig,int(arms[1].upper))).slide(Vector3.UP).normalized()
	var chest := (IK.world(rig,int(arms[0].upper)) + IK.world(rig,int(arms[1].upper)))*.5
	var amount := 1. if still else smoothstep(0.,.25,elapsed)*(1.-smoothstep(1.30,DURATION,elapsed))
	var cross_amount := 0. if still else smoothstep(.24,.54,elapsed)*(1.-smoothstep(.62,.91,elapsed))
	var opening := 1. if still else smoothstep(.62,.96,elapsed)
	for arm: Dictionary in arms:
		var side := float(arm.side)
		# One forearm crosses in front of the other, then each hand opens
		# just beyond its own shoulder where the spread fingers silhouette.
		var width := lerpf(lerpf(.32,.55,opening),-.094,cross_amount)
		var depth := .59+(.095 if side < 0. else -.091)*cross_amount
		var height := .040 + .098*cross_amount - .045*opening
		var at := chest+(right*side*width + front*depth + Vector3.UP*(height+.014*side))*reach
		var along := (Vector3.UP+right*side*(.40*opening-.54*cross_amount)+front*.12).normalized()
		var palm_z := (front+right*side*.13).slide(along).normalized()*side
		var frame := Basis(along.cross(palm_z),along,palm_z)*(arm.frame as Basis)
		var natural := IK.world(rig,int(arm.hand))
		var rest_bend := IK.world(rig,int(arm.upper)).direction_to(IK.world(rig,int(arm.lower)))
		var elbow := rest_bend.lerp((right*side*.84+Vector3.DOWN*.71-front*.12).normalized(),amount)
		IK.solve(rig,arm,natural.lerp(at,amount),right,frame,elbow,amount)
	for i in joints.size():
		var bone := joints[i]
		rig.set_bone_pose_rotation(bone,rig.get_bone_pose_rotation(bone).slerp(open_digits[i],amount))


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and is_inside_tree(): retire()


func retire() -> void:
	if finished: return
	finished = true
	active = false
	queue_free()
