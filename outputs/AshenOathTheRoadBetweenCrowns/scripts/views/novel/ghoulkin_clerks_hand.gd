extends SkeletonModifier3D

const Hands = preload("res://scripts/views/character_arm_ik.gd")
const WRIST_IRON := "res://assets/characters/wychwood_hunters/m01_wrist_iron.res"
const DITCH_BONE := "res://assets/characters/wychwood_hunters/m01_ditch_bone.res"
const SPLIT_NAIL := "res://assets/characters/wychwood_hunters/m01_split_ring_nail.res"
const RIG_BODY := "M01_Connected_Anatomy_SkinnedAssembly"
var actor: CharacterBody3D
var preferences: Node
var arm: Dictionary
var finger_bones := PackedInt32Array()
var finger_axes := PackedVector3Array()
var bends := PackedFloat32Array()
var queued := 0.0
var time := -1.0
var fallen := false
var performed := false

static func install(enemy: CharacterBody3D, settings: Node) -> void:
	if enemy.get_meta("wychwood_wave",-1) != 0 or enemy.get("enemy_id") != "ghoulkin": return
	var body := enemy.find_child(RIG_BODY,true,false) as MeshInstance3D
	if body == null or body.skin == null: return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null or rig.has_node("ClerksOpenHand"): return
	# This is the single animal at the ditch. Other Ghoulkin wear their
	# ordinary shrouds, including the one in the very next wave.
	_fit(body, rig, WRIST_IRON, &"RustedWristBand")
	_fit(body, rig, DITCH_BONE, &"BoneBeneathTheRibs")
	_fit(body, rig, SPLIT_NAIL, &"SplitRingNail")
	var gesture := new()
	gesture.actor = enemy
	gesture.preferences = settings
	gesture.arm = Hands.bind_gripping_hand(rig,"l",-1.0)
	if gesture.arm.is_empty():
		gesture.free()
		return
	gesture._bind_fingers(rig)
	gesture.name = "ClerksOpenHand"
	rig.add_child(gesture)
	enemy.connect(&"damaged",gesture._wounded)
	enemy.connect(&"died",gesture._fell,CONNECT_ONE_SHOT)

static func _fit(body: MeshInstance3D, rig: Skeleton3D, path: String, piece_name: StringName) -> void:
	if body.has_node(NodePath(piece_name)) or not ResourceLoader.exists(path,"ArrayMesh"): return
	var fitted := load(path) as ArrayMesh
	if fitted == null: return
	var piece := MeshInstance3D.new()
	piece.name = piece_name
	piece.mesh = fitted
	piece.skin = body.skin
	piece.layers = body.layers
	piece.lod_bias = body.lod_bias
	piece.cast_shadow = body.cast_shadow
	piece.visibility_range_begin = body.visibility_range_begin
	piece.visibility_range_end = body.visibility_range_end
	piece.visibility_range_begin_margin = body.visibility_range_begin_margin
	piece.visibility_range_end_margin = body.visibility_range_end_margin
	piece.visibility_range_fade_mode = body.visibility_range_fade_mode
	piece.custom_aabb = body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	body.add_child(piece)
	piece.skeleton = piece.get_path_to(rig)

func _bind_fingers(rig: Skeleton3D) -> void:
	var native: Basis = rig.get_bone_global_rest(arm.hand).basis
	var frame: Basis = arm.frame
	var curl := frame.y.cross(-frame.z)
	for digit: String in ["index","middle","ring","pinky","thumb"]:
		var axis := curl if digit != "thumb" else (curl*.35+frame.y*.81).normalized()
		for joint in range(1,4):
			var bone := rig.find_bone("%s_0%d_l" % [digit,joint])
			if bone < 0: continue
			finger_bones.append(bone)
			finger_axes.append((rig.get_bone_global_rest(bone).basis.inverse()*native*axis).normalized())
			var angle: float = [.66,.91,.43][joint-1]
			if digit == "index": angle *= .79
			elif digit == "thumb": angle *= .41
			bends.append(angle)

func _wounded(_source: Node, remaining: float, maximum: float) -> void:
	if not performed and time < 0.0 and remaining > 0.0 and remaining < maximum:
		queued = 2.15

func _fell(_source: Node) -> void:
	fallen = true
	time = 0.0

func _process_modification_with_delta(delta: float) -> void:
	if not is_instance_valid(actor): return
	var rig := get_skeleton()
	if rig == null: return
	if not fallen:
		if actor.dead or not actor.encounter_active: return
		var busy: bool = actor.pending_attack_time > 0.0 or actor.native_attack_tail_active or actor.stagger_time > .08 or actor.animation_driver.has_active_action()
		if busy:
			queued = maxf(0.0,queued-delta)
			time = -1.0
			return
		if time < 0.0 and queued > 0.0:
			performed = true
			time = 0.0
			queued = 0.0
	if time < 0.0: return
	time += maxf(delta,0.0)
	var reduced := is_instance_valid(preferences) and bool(preferences.settings.get("reduced_motion",false))
	var reach := smoothstep(.03,.37,time) * (1.0-smoothstep(1.67,2.03,time))
	var curl := smoothstep(.50,.89,time) * (1.0-smoothstep(1.13,1.56,time))
	if fallen:
		reach = smoothstep(.30,.80,time) * (1.0-smoothstep(2.25,2.70,time))
		curl = smoothstep(.86,1.14,time)*(1.0-smoothstep(1.24,1.48,time))
		curl += .67*smoothstep(1.55,1.83,time)*(1.0-smoothstep(1.99,2.22,time))
	if reach > .001:
		if fallen: _turn_resting_palm(rig,reach)
		else: _offer(rig,reach)
		_gather_fingers(rig, .22 if reduced else curl, reach)
	if time >= (2.70 if fallen else 2.03):
		time = -1.0
		if fallen: active = false

func _offer(rig: Skeleton3D, amount: float) -> void:
	var forward: Vector3 = actor.animation_driver.get_visible_forward()
	if forward.is_zero_approx(): return
	var left := Hands.world(rig,arm.upper)
	var elbow := Hands.world(rig,arm.lower)
	var wrist := Hands.world(rig,arm.hand)
	var length := left.distance_to(elbow)+elbow.distance_to(wrist)
	var outward := Vector3.UP.cross(forward).normalized()
	# Pick the outward direction from this rig's actual shoulder side.
	if outward.dot(left-actor.global_position) < 0: outward = -outward
	var fingers := (forward+.15*Vector3.UP-.11*outward).normalized()
	var back_of_hand := -Vector3.UP.slide(fingers).normalized()
	var hand_frame: Basis = arm.frame
	var palm_up := Basis(fingers.cross(back_of_hand),fingers,back_of_hand)*hand_frame.inverse()
	var target := left+length*(forward*.63+outward*.10-Vector3.UP*.36)
	# Solve the complete pose once, then blend each joint from the native
	# clip. At the beginning and end this rejoins idle or locomotion.
	var upper: Quaternion = rig.get_bone_pose_rotation(arm.upper)
	var lower: Quaternion = rig.get_bone_pose_rotation(arm.lower)
	var hand: Quaternion = rig.get_bone_pose_rotation(arm.hand)
	Hands.solve(rig,arm,target,-outward,palm_up,outward*.51-Vector3.UP*.88,1.0)
	rig.set_bone_pose_rotation(arm.upper,upper.slerp(rig.get_bone_pose_rotation(arm.upper),amount))
	rig.set_bone_pose_rotation(arm.lower,lower.slerp(rig.get_bone_pose_rotation(arm.lower),amount))
	rig.set_bone_pose_rotation(arm.hand,hand.slerp(rig.get_bone_pose_rotation(arm.hand),amount))

func _turn_resting_palm(rig: Skeleton3D, amount: float) -> void:
	# The fallen arm stays on the ground. Turn about its own forearm.
	var axis := Hands.world(rig,arm.lower).direction_to(Hands.world(rig,arm.hand))
	var local := rig.get_bone_global_pose(arm.hand).basis
	var world := (rig.global_basis*local).orthonormalized()
	var frame: Basis = arm.frame
	var source := (world*(-frame.z)).slide(axis).normalized()
	var target := Vector3.UP.slide(axis).normalized()
	if source.is_zero_approx() or target.is_zero_approx(): return
	var turn := clampf(source.signed_angle_to(target,axis),-1.32,1.32)*amount
	var hand: Quaternion = rig.get_bone_pose_rotation(arm.hand)
	rig.set_bone_pose_rotation(arm.hand,(hand*Quaternion((world.inverse()*axis).normalized(),turn)).normalized())

func _gather_fingers(rig: Skeleton3D, curl: float, amount: float) -> void:
	for i in finger_bones.size():
		var joint := finger_bones[i]
		var open := rig.get_bone_rest(joint).basis.orthonormalized().get_rotation_quaternion()
		var wanted := open*Quaternion(finger_axes[i],bends[i]*(.06+curl))
		rig.set_bone_pose_rotation(joint,rig.get_bone_pose_rotation(joint).slerp(wanted,amount))
