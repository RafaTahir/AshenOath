extends RefCounted

## The fold belongs to the registered player's left forearm. Neither form of
## this insert supplies a second limb, moves a body, or changes the dressing.
const Dressing = preload("res://scripts/views/kael_mira_dressing.gd")
const Cast = preload("res://scripts/story_cast_profile.gd")
const Presence = preload("res://scripts/character_presence.gd")
const Grip = preload("res://scripts/views/novel/elna_bell_grip.gd")
const IK = preload("res://scripts/views/character_arm_ik.gd")

var game: Node
var mira: Node3D
var player: Node3D
var knot: Node3D
var marker_fit := Transform3D.IDENTITY
var focus_at := Vector3.ZERO
var fresh := false
var still := false
var offered: Arm
var checking: Arm
var wrist_goal := Vector3.ZERO
var elbow_pole := Vector3.ZERO
var stop: Callable
var actors_claimed := false

static func passage(state: Node) -> Dictionary:
	if state.get_flag("novel_done_mira_fresh_linen", false) != true: return {}
	var scene := new()
	scene.fresh = true
	return {"shots":[scene._shot("A narrow fresh strip lies over the old dressing.", 3.35)]}

static func cuff_followup(host: Node, site: Node3D) -> Dictionary:
	var scene := new()
	var shot := scene._shot("A fold of linen shows beneath Kael’s left cuff.", 1.95)
	return shot if scene.bind_site(host, site, shot) else {}

func _shot(caption: String, seconds: float) -> Dictionary:
	return {"site_arrangement":self, "subject":"node:AtKaelsLeftCuff", "framing":"insert",
		"target_height":0.0, "include_player":true, "distance":0.48, "seconds":seconds, "caption":caption}

func bind_site(host: Node, site: Node3D, shot: Dictionary) -> bool:
	if host.current_zone_id != "greyfen" or not is_instance_valid(host.player) or host._story_has_active_combat(): return false
	if site != Cast.registered_actor(host.zone_root, "mira") or not site.is_visible_in_tree(): return false
	game = host
	mira = site
	player = host.player
	var stage_needed := 2 if fresh else 1
	if Dressing.current_stage(player) != stage_needed: return false
	knot = Dressing.marker(player, stage_needed)
	if not is_instance_valid(knot): return false
	var fit := knot.global_transform.orthonormalized()
	var settings: Node = host.input_router.settings_manager
	still = settings != null and settings.settings.get("reduced_motion", false)
	if fresh and _fit_contact():
		fit = offered.predict(marker_fit, wrist_goal, elbow_pole)
		shot.caption = "Mira presses the narrow strip flat over the old dressing."
	focus_at = fit.origin
	var outward := fit.basis.z.normalized()
	# The lens looks into the outer fold, from slightly towards the fingers.
	# Discard an underside-only view rather than photograph the player's hip.
	var outside := (focus_at - player.global_position).slide(Vector3.UP).normalized()
	var look_from := (outward.slide(Vector3.UP) + outside * 0.34).normalized()
	if look_from.is_zero_approx(): look_from = outside
	if look_from.is_zero_approx() or (outward.y < -0.60 and checking == null):
		_clear()
		return false
	shot.axis = look_from
	shot.elevation_degrees = clampf(rad_to_deg(asin(clampf(outward.y,-1.0,1.0))) + 9.0, 4.0, 48.0)
	return true

func _fit_contact() -> bool:
	if Presence.has_protected_owner(mira) or mira.has_meta("cast_social_owner") or not Grip.free_left(player): return false
	if player.global_position.distance_squared_to(mira.global_position) > 2.25: return false
	offered = Arm.fit(player, true, "l")
	if offered == null: return false
	var lower := offered.rig.global_transform * offered.rig.get_bone_global_pose(int(offered.arm.lower))
	marker_fit = lower.affine_inverse() * knot.global_transform
	var shoulder := IK.world(offered.rig, int(offered.arm.upper))
	var direction := (mira.global_position - player.global_position).slide(Vector3.UP).normalized()
	if direction.is_zero_approx() or direction.dot(offered.front()) < 0.10:
		_discard_arms()
		return false
	elbow_pole = -offered.across() * 0.58 - Vector3.UP * 0.9
	wrist_goal = shoulder + (direction * 0.73 - Vector3.UP * 0.40) * offered.length
	var posed := offered.predict(marker_fit, wrist_goal, elbow_pole)
	if not posed.origin.is_finite():
		_discard_arms()
		return false
	var nearest := INF
	for side: String in ["r", "l"]:
		var hand := Arm.fit(mira, false, side) as Arm
		if hand == null: continue
		var towards := hand.front()
		var reach_from := IK.world(hand.rig, int(hand.arm.upper))
		var target := posed.origin - reach_from
		var distance := target.length()
		if target.dot(towards) > 0.04 and distance < hand.length * 0.98 and distance < nearest and hand.can_press(posed):
			if is_instance_valid(checking): checking.free()
			checking = hand
			nearest = distance
		else:
			hand.free()
	if checking == null or not Presence.claim(mira, "work", get_instance_id()):
		_discard_arms()
		return false
	actors_claimed = true
	return true

func dress(stage: Node3D) -> void:
	stop = Callable(stage.get_parent(), "skip")
	stage.tree_exiting.connect(_clear, CONNECT_ONE_SHOT)
	if not is_instance_valid(knot) or not knot.is_visible_in_tree():
		stop.call_deferred()
		return
	var aim := Marker3D.new()
	aim.name = "AtKaelsLeftCuff"
	stage.add_child(aim)
	aim.global_position = focus_at if offered != null else knot.global_position
	knot.tree_exiting.connect(stop, CONNECT_ONE_SHOT | CONNECT_DEFERRED)
	if checking == null: return
	mira.set_meta("cast_work_cancel", stop)
	mira.tree_exiting.connect(stop, CONNECT_ONE_SHOT | CONNECT_DEFERRED)
	var motion := Press.new()
	motion.run = self
	motion.elapsed = 1.75 if still else 0.0
	stage.add_child(motion)
	offered.update = motion.present_forearm
	checking.update = motion.press_strip
	offered.rig.add_child(offered)
	checking.rig.add_child(checking)
	if still: motion.set_process(false)

func _clear() -> void:
	if stop.is_valid() and is_instance_valid(knot) and knot.tree_exiting.is_connected(stop):
		knot.tree_exiting.disconnect(stop)
	if actors_claimed and is_instance_valid(mira):
		if stop.is_valid() and mira.tree_exiting.is_connected(stop): mira.tree_exiting.disconnect(stop)
		Presence.release(mira, "work", get_instance_id())
	actors_claimed = false
	_discard_arms()
	stop = Callable()

func _discard_arms() -> void:
	for pose: Arm in [offered, checking]:
		if is_instance_valid(pose): pose.retire()
	offered = null
	checking = null

class Press extends Node:
	var run: RefCounted
	var elapsed := 0.0

	func _process(delta: float) -> void:
		elapsed = minf(elapsed + delta, 3.0)
		if elapsed >= 3.0: set_process(false)

	func present_forearm(arm: Arm) -> void:
		if not _ready_for_care(): return
		IK.solve(arm.rig, arm.arm, run.wrist_goal, arm.across(), null, run.elbow_pole, 0.0)

	func press_strip(arm: Arm) -> void:
		if not _ready_for_care(): return
		var patient: Arm = run.offered
		# The skeletons can evaluate in either order. Use the actual fitted
		# lower-arm frame at its held pose, not last frame's socket position.
		var at := patient.predict(run.marker_fit, run.wrist_goal, run.elbow_pole)
		if not at.origin.is_finite(): return
		var reach_in := smoothstep(0.04, 1.26, elapsed)
		var release := smoothstep(2.04, 2.97, elapsed)
		var normal := at.basis.z.normalized()
		var toward_her := (IK.world(arm.rig, int(arm.arm.upper)) - at.origin).normalized()
		var target := at.origin + normal * (0.003 + 0.036 * (1.0 - reach_in) + 0.028 * release)
		target += toward_her * (0.085 * (1.0 - reach_in) + 0.046 * release)
		arm.press(at, target, reach_in)

	func _ready_for_care() -> bool:
		if not is_instance_valid(run.player) or not is_instance_valid(run.mira) or not is_instance_valid(run.knot) or not run.knot.is_visible_in_tree() \
			or not run.mira.is_visible_in_tree() or run.mira.get_meta("cast_work_owner", 0) != run.get_instance_id() \
			or not is_instance_valid(run.offered) or not is_instance_valid(run.checking) or not run.offered.available() or not run.checking.available():
			if run.stop.is_valid(): run.stop.call_deferred()
			return false
		return true

class Arm extends SkeletonModifier3D:
	var rig: Skeleton3D
	var animation: Node
	var skin: MeshInstance3D
	var arm: Dictionary
	var other_shoulder: int
	var pad := Vector3.ZERO
	var length := 0.0
	var update: Callable

	static func fit(actor: Node3D, kael: bool, suffix: String):
		var body := actor.find_child("P01_MotionFittedAssembly" if kael else "C03_MotionFittedAssembly", true, false) as MeshInstance3D
		if body == null or body.mesh == null or body.skin == null or body.layers == 0 or not body.is_visible_in_tree(): return null
		var bones := body.get_node_or_null(body.skeleton) as Skeleton3D
		var driver: Node = actor.animation_driver if kael else actor.find_child("CharacterAnimationDriver", true, false)
		if bones == null or not bones.can_process() or driver == null or not driver.is_valid() or driver.get_skeleton() != bones: return null
		if driver.dead or driver.story_dialogue_active or driver.has_active_action() or driver.distance_suspended: return null
		var side := 1.0 if suffix == "r" else -1.0
		var linkage := IK.bind_gripping_hand(bones, suffix, side)
		if linkage.is_empty(): return null
		var opposite := bones.find_bone("upperarm_l" if suffix == "r" else "upperarm_r")
		var tip := bones.find_bone("index_03_" + suffix)
		var previous := bones.find_bone("index_02_" + suffix)
		if mini(opposite, mini(tip,previous)) < 0: return null
		for child: Node in bones.get_children():
			var socket := child as BoneAttachment3D
			if socket == null or socket.bone_name != StringName("hand_" + suffix): continue
			for prop: Node in socket.find_children("*","GeometryInstance3D",true,false):
				if prop.layers != 0 and prop.is_visible_in_tree(): return null
		var out := Arm.new()
		out.skin = body
		out.rig = bones
		out.animation = driver
		out.arm = linkage
		out.other_shoulder = opposite
		var wrist := bones.get_bone_global_rest(int(linkage.hand))
		var last := bones.get_bone_global_rest(tip).origin
		var axis := (last - bones.get_bone_global_rest(previous).origin).normalized()
		var scale_tip := (bones.global_basis * wrist.basis).get_scale().abs()
		var local_tip := wrist.affine_inverse() * last
		out.pad = local_tip + (wrist.basis.inverse() * axis).normalized() * (0.008 / maxf(0.01, scale_tip.y))
		var elbow := IK.world(bones, int(linkage.lower))
		out.length = elbow.distance_to(IK.world(bones, int(linkage.upper))) + elbow.distance_to(IK.world(bones, int(linkage.hand)))
		return out

	func across() -> Vector3:
		var line := IK.world(rig, int(arm.upper)) - IK.world(rig, other_shoulder)
		return line.slide(Vector3.UP).normalized() * float(arm.side)

	func front() -> Vector3:
		return (animation.get_visible_forward() as Vector3).slide(Vector3.UP).slide(across()).normalized()

	func available() -> bool:
		return is_instance_valid(skin) and skin.layers != 0 and skin.is_visible_in_tree() and is_instance_valid(animation) \
			and not animation.dead and not animation.distance_suspended and not animation.story_dialogue_active and not animation.has_active_action()

	func predict(fit: Transform3D, goal: Vector3, pole: Vector3) -> Transform3D:
		var top := IK.world(rig, int(arm.upper))
		var bend := IK.world(rig, int(arm.lower))
		var hand := IK.world(rig, int(arm.hand))
		var axis := top.direction_to(goal)
		var u := top.distance_to(bend)
		var l := bend.distance_to(hand)
		var distance := clampf(top.distance_to(goal), absf(u-l) + 0.005, u+l - 0.005)
		var across_pole := pole.slide(axis).normalized()
		if axis.is_zero_approx() or across_pole.is_zero_approx() or minf(u,l)<0.02:
			return Transform3D(Basis.IDENTITY, Vector3.INF)
		var along := (u*u + distance*distance - l*l)/(2.0*distance)
		var elbow := top + axis*along + across_pole*sqrt(maxf(0.0, u*u-along*along))
		var first := Basis(Quaternion(top.direction_to(bend), top.direction_to(elbow)))
		var second := Basis(Quaternion((first*(hand-bend)).normalized(), elbow.direction_to(top+axis*distance)))
		var original := rig.global_transform * rig.get_bone_global_pose(int(arm.lower))
		return Transform3D(second * first * original.basis, elbow) * fit

	func palm_basis(at: Transform3D) -> Basis:
		var normal := at.basis.z.normalized()
		var tangent := (at.origin - IK.world(rig, int(arm.upper))).slide(normal).normalized()
		if tangent.is_zero_approx(): tangent = front().slide(normal).normalized()
		var z := -normal * float(arm.side)
		return Basis(tangent.cross(z), tangent, z) * (arm.frame as Basis).inverse()

	func wrist_for(target: Vector3, wrist: Basis) -> Vector3:
		var scale_at_hand := (rig.global_basis * rig.get_bone_global_pose(int(arm.hand)).basis).get_scale().abs()
		return target - wrist * (scale_at_hand * pad)

	func can_press(at: Transform3D) -> bool:
		var shoulder := IK.world(rig, int(arm.upper))
		if (shoulder-at.origin).dot(at.basis.z.normalized()) < -0.065: return false
		return shoulder.distance_to(wrist_for(at.origin,palm_basis(at))) < length * 0.975

	func press(at: Transform3D, target: Vector3, progress: float) -> void:
		var wrist := palm_basis(at)
		if not wrist.is_finite(): return
		var wrist_goal_at := wrist_for(target, wrist)
		var shoulder := IK.world(rig, int(arm.upper))
		if shoulder.distance_to(wrist_goal_at)>length: return
		var natural := IK.world(rig, int(arm.hand))
		var weight := smoothstep(0.0, 0.64, progress)
		IK.solve(rig, arm, natural.lerp(wrist_goal_at, weight), across(), wrist, across()*float(arm.side)*0.64-Vector3.UP, weight)
		for digit: String in ["index","middle","ring","pinky"]:
			for n in [1,2,3]:
				var joint := rig.find_bone("%s_0%d_%s" % [digit,n,arm.suffix])
				if joint >= 0:
					var rest := rig.get_bone_rest(joint).basis.orthonormalized().get_rotation_quaternion()
					rig.set_bone_pose_rotation(joint, rig.get_bone_pose_rotation(joint).slerp(rest, weight*(1.0 if digit=="index" else 0.80)))

	func _process_modification() -> void:
		if update.is_valid(): update.call(self)

	func retire() -> void:
		update = Callable()
		active = false
		if get_parent() == null: free()
		else: queue_free()
