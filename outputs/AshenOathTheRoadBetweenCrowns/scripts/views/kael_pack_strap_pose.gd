extends SkeletonModifier3D
## A brief hitch of the shoulder sling, part of the ordinary, empty-handed walk.

const IK = preload("res://scripts/views/character_arm_ik.gd")
const NAME := &"KaelRoadStrapHitch"
const HANDLE := &"kael_road_strap_cadence"
const FIRST_METRES := 7.0
const ROAD_METRES := 210.0
const DURATION := 1.38

var player: CharacterBody3D
var pack: MeshInstance3D
var game: Node
var rig: Skeleton3D
var arm: Dictionary
var other_shoulder: int
var joints: PackedInt32Array
var walking: Array[Quaternion] = []
var samples: Array[Dictionary] = []
var cadence: Dictionary
var clock := -1.0
var steady := 0.0
var router: Node

static func fit(kael: CharacterBody3D, carried: MeshInstance3D, skeleton: Skeleton3D) -> void:
	if not is_instance_valid(kael) or not is_instance_valid(carried) or skeleton == null or skeleton.has_node(NodePath(NAME)): return
	var host := kael.get_parent()
	if host == null or not host.has_method(&"_story_has_active_combat") or carried.skin == null or not carried.mesh is ArrayMesh: return
	var pose := new()
	pose.name = NAME
	pose.player = kael
	pose.game = host
	pose.pack = carried
	pose.rig = skeleton
	if not pose._bind():
		pose.free()
		return
	skeleton.add_child(pose)
	carried.visibility_changed.connect(pose._interrupt)
	carried.tree_exiting.connect(pose.queue_free, CONNECT_ONE_SHOT)

func _bind() -> bool:
	var mesh := pack.mesh as ArrayMesh
	var s := mesh.surface_find_by_name("oil rubbed hide")
	if s < 0: return false
	var a := mesh.surface_get_arrays(s)
	var shapes := mesh.surface_get_blend_shape_arrays(s)
	var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	# The sling maker gives the grain-side centerline U=.5. Both anchors are
	# on its front run above the buckle, before the webbing turns over the shoulder.
	for guess: Vector3 in [Vector3(.155,1.355,.11), Vector3(.149,1.408,.10)]:
		var nearest := -1
		var best := .085 * .085
		for i in points.size():
			if absf(uv[i].x-.5) > .01: continue
			var d := points[i].distance_squared_to(guess)
			if d < best:
				best = d
				nearest = i
		if nearest < 0: return false
		var bindings: Array[Dictionary] = []
		for j in 4:
			var slot := nearest*4+j
			var weight: float = a[Mesh.ARRAY_WEIGHTS][slot]
			if weight <= 0.: continue
			var bind: int = a[Mesh.ARRAY_BONES][slot]
			var bone := rig.find_bone(pack.skin.get_bind_name(bind))
			if bone < 0: bone = pack.skin.get_bind_bone(bind)
			if bone < 0: return false
			bindings.append({"bone":bone, "inverse":pack.skin.get_bind_pose(bind), "weight":weight})
		if bindings.is_empty(): return false
		var deltas := PackedVector3Array()
		for shape: Array in shapes: deltas.append(shape[Mesh.ARRAY_VERTEX][nearest])
		samples.append({"index":nearest, "point":points[nearest], "deltas":deltas, "binds":bindings})
	if samples[0].index == samples[1].index: return false
	# Prepared variants can turn the skeleton under a common mesh. Compare actual
	# right/left wrist bind positions in the same mesh space as the leather.
	var left := _bind_x(&"hand_l")
	var right := _bind_x(&"hand_r")
	if not is_finite(left) or not is_finite(right) or is_equal_approx(left,right): return false
	var suffix := "l" if left > right else "r"
	arm = IK.bind_gripping_hand(rig,suffix,-1. if suffix=="l" else 1.)
	other_shoulder = rig.find_bone("upperarm_r" if suffix=="l" else "upperarm_l")
	if arm.is_empty() or other_shoulder < 0: return false
	joints = PackedInt32Array([arm.upper,arm.lower,arm.hand])
	for digit: String in ["thumb","index","middle","ring","pinky"]:
		for joint in range(1,4):
			var bone := rig.find_bone("%s_0%d_%s" % [digit,joint,suffix])
			if bone >= 0: joints.append(bone)
	walking.resize(joints.size())
	return true

func _bind_x(key: StringName) -> float:
	for i in pack.skin.get_bind_count():
		if pack.skin.get_bind_name(i)==key:
			return pack.skin.get_bind_pose(i).affine_inverse().origin.x
	return NAN

func _point(sample: Dictionary) -> Vector3:
	var local: Vector3 = sample.point
	for i in sample.deltas.size():
		local += Vector3(sample.deltas[i])*pack.get_blend_shape_value(i)
	var result := Vector3.ZERO
	for b: Dictionary in sample.binds:
		result += (rig.get_bone_global_pose(b.bone)*Transform3D(b.inverse)*local)*float(b.weight)
	return rig.to_global(result)

func _process_modification_with_delta(delta: float) -> void:
	if not is_instance_valid(player) or not is_instance_valid(pack) or game.player != player: return
	if not _walking() or delta > .18:
		_interrupt()
		return
	if router != player.input_source:
		router = player.input_source
		router.transient_input_reset.connect(_input_reset)
	var id := str(game.save_manager.journey_id) if is_instance_valid(game.save_manager) else ""
	if cadence.is_empty() or str(cadence.journey) != id:
		# The zone factory can replace the entire player. Keep just the cadence
		# on this live session; it is neither a story flag nor part of a save.
		cadence = game.get_meta(HANDLE,{})
		if cadence.is_empty() or str(cadence.journey) != id:
			cadence = {"journey":id,"walked":0.,"opening":true}
			game.set_meta(HANDLE,cadence)
		_interrupt()
	var dt := maxf(0.,delta)
	steady += dt
	if clock < 0.:
		var distance: float = player.locomotion_velocity.length()*dt
		cadence.walked += distance
		var early: bool = cadence.opening and game.current_zone_id == "greyfen"
		var threshold := FIRST_METRES if early else ROAD_METRES
		if float(cadence.walked) < threshold or steady < .8: return
		if _occupied():
			steady = 0.
			return
		cadence.opening = false
		cadence.walked = 0.
		clock = 0.
	elif _occupied():
		_interrupt()
		return
	clock += dt
	if clock >= DURATION:
		_interrupt()
		return
	_hitch()

func _walking() -> bool:
	if not pack.is_visible_in_tree() or pack.layers==0 or get_tree().paused or not player.can_control or player.transition_locked: return false
	if player.movement_state!="walk" or not player.is_on_floor() or player.locomotion_velocity.length_squared()<.16: return false
	var input: Node = player.input_source
	if not is_instance_valid(input) or not input.is_gameplay_context() or not is_instance_valid(input.settings_manager): return false
	return not bool(input.settings_manager.settings.get("reduced_motion",false))

func _occupied() -> bool:
	var d: Node = player.animation_driver
	if not is_instance_valid(d) or d.dead or d.distance_suspended or d.has_active_action() or d.presentation_state!="" or d.story_dialogue_active or d.story_gesture_remaining>0. or d.novel_injury!=&"": return true
	if is_instance_valid(d.life_modifier) and (d.life_modifier.carried_activity!="" or d.life_modifier.activity_prop!="" or d.life_modifier.activity!=""): return true
	if player.equipment_loadout.is_drawn() or player.equipment_loadout.is_transitioning() or player.equipment_pending_attack!="" or player.weapon_cycle_armed: return true
	if player.attack_anim_time>0. or player.dodge_time>0. or player.hurt_react_time>0. or player.is_blocking() or player.companion_gesture_time>0.: return true
	if player.bow_aiming or player.bow_drawing or player.field_tool_aiming or player.beam_cast_state!="" or player.is_bow_training_active(): return true
	if player._camera_close_view or not is_instance_valid(player.camera_controller) or player.camera_controller.get_locked_combat_target()!=null: return true
	if is_instance_valid(d.story_prop) or player.has_node(^"OpeningWaterCup") or player.has_node(^"NovelBurden") or player.has_node(^"StoryWorkBundle"): return true
	for key: StringName in [&"cast_work_owner",&"cast_cinematic_owner",&"cast_dialogue_owner",&"cast_social_owner"]:
		if player.has_meta(key): return true
	var baskets := rig.get_node_or_null(^"GreyfenHouseholdCarrierBelt") as Node3D
	return (is_instance_valid(baskets) and baskets.is_visible_in_tree()) or game._story_has_active_combat()

func _hitch() -> void:
	var grip := smoothstep(0.,.48,clock)*(1.-smoothstep(.91,DURATION,clock))
	var lift := smoothstep(.44,.71,clock)*(1.-smoothstep(.76,1.03,clock))
	var side := (IK.world(rig,arm.upper)-IK.world(rig,other_shoulder)).slide(Vector3.UP).normalized()
	var front: Vector3 = player.animation_driver.get_visible_forward().slide(Vector3.UP).normalized()
	var low := _point(samples[0])
	var high := _point(samples[1])
	var strap := low.direction_to(high)
	if strap.is_zero_approx() or side.is_zero_approx() or front.is_zero_approx(): return
	var normal := (front+side*.45).slide(strap).normalized()
	var along := (-side+Vector3.UP*.33).slide(normal).normalized()
	var z := -normal*float(arm.side)
	var wrist: Basis = Basis(along.cross(z),along,z)*Basis(arm.frame).inverse()
	var contact := low.lerp(high,.24+.53*lift)
	var wrist_scale := (rig.global_basis*rig.get_bone_global_pose(arm.hand).basis).get_scale().abs()
	var goal: Vector3 = contact+normal*.011-wrist*(wrist_scale*Vector3(arm.palm))
	var pole := side*(.75+.25*lift)-Vector3.UP*(.72-.37*lift)+front*.10
	for i in joints.size(): walking[i] = rig.get_bone_pose_rotation(joints[i])
	if IK.solve(rig,arm,goal,side,wrist,pole,1.).is_finite():
		IK.close_gripping_fingers(rig,arm,contact+strap*.016+normal*.002,.24+.32*lift)
	else:
		grip = 0.
	# Blend only the joints used here against THIS frame of the live gait.
	for i in joints.size():
		var bone := joints[i]
		rig.set_bone_pose_rotation(bone,walking[i].slerp(rig.get_bone_pose_rotation(bone),grip))

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED: _interrupt()

func _input_reset(_reason: String) -> void:
	_interrupt()

func _interrupt() -> void:
	clock = -1.
	steady = 0.
