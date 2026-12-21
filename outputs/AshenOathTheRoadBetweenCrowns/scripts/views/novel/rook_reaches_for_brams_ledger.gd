extends "res://scripts/views/mira_hand_fit.gd"

## Bram's book belongs to the shrine. Only Rook's own hesitation and nod
## travel with him when Kael later asks at his usual place on the lane.
const Cast = preload("res://scripts/story_cast_profile.gd")
const Layout = preload("res://scripts/hud_layout_policy.gd")
const TOPIC := preload("res://scripts/models/novel_dialogue_page.gd").ROOK_LEDGER_TOPIC
const TAG := &"bram_ledger_reaction"
const DISPLAY := &"RookStopsBeforeTheLedger"
const LEAF := ^"AnwenCareTable/BramsReturnedThings/LedgerLeaf"

var host: Node
var zone: Node3D
var actor: Node3D
var body: MeshInstance3D
var conversation: Node
var preferences: Node
var ledger: Marker3D
var chosen: Dictionary = {}
var tips := {}
var head := -1
var eye := -1
var beat := ""
var since := 0.0
var lifted := 0.0
var release_from := 0.0
var nod_at := -1.0
var retired := false

static func _part(page: Dictionary) -> String:
	var part := str(page.get("beat", ""))
	var speaker := str(page.get("speaker_id", ""))
	if part == "reach" and speaker == "rook": return part
	if part == "under_cart" and speaker in ["kael", "player"]: return part
	if part == "nod" and speaker in ["rook", "narrator", ""]: return part
	return ""

static func bind_pages(topic: Dictionary, game: Node) -> void:
	for page: Dictionary in topic.get("pages", []):
		var part := _part(page)
		if part.is_empty(): continue
		page[TAG] = weakref(game)
		var direction: Dictionary = page.get("performance", {}).duplicate()
		# Preserve Kael's delivery. Rook has one authored reaction, including
		# when he is listening, so generic agree/acknowledge would double it.
		var listener: bool = part == "under_cart" or page.get("speaker_id") != "rook"
		direction["listener_gesture" if listener else "gesture"] = ""
		direction["body_listener_gesture" if listener else "body_gesture"] = ""
		page.performance = direction
		if part != "under_cart" and not page.get("dialogue_insert", Callable()).is_valid():
			page.dialogue_insert = _frame.bind(weakref(game), part)

static func apply_page(person: Node3D, settings: Node, page: Dictionary, previous = null):
	var ref := page.get(TAG) as WeakRef
	var game := ref.get_ref() as Node if ref != null else null
	var part := _part(page)
	if not is_instance_valid(person) or not is_instance_valid(game) or part.is_empty() or page.get("topic_id") != TOPIC \
			or game.current_zone_id != "greyfen" or not is_instance_valid(game.zone_root) or Cast.registered_actor(game.zone_root, "rook") != person:
		if is_instance_valid(previous): previous.retire()
		return null
	if is_instance_valid(previous):
		if previous.actor == person and previous.host == game and previous._owns_pose():
			previous._page(part)
			return previous
		previous.retire()
	var talk := person.get_node_or_null("StoryPerformance")
	var mesh := person.find_child("C02_MotionFittedAssembly", true, false) as MeshInstance3D
	if talk == null or not talk.active or person.get_meta("cast_dialogue_owner", 0) != talk.get_instance_id(): return null
	if mesh == null or mesh.mesh == null or mesh.skin == null or mesh.layers == 0 or not mesh.is_visible_in_tree(): return null
	var animation: Node = talk.driver
	if not is_instance_valid(animation) or not animation.is_valid() or animation.dead or animation.distance_suspended: return null
	var reaction := new()
	reaction.name = DISPLAY
	reaction.host = game
	reaction.zone = game.zone_root
	reaction.actor = person
	reaction.body = mesh
	reaction.conversation = talk
	reaction.preferences = settings
	if not reaction.fit(animation) or mesh.get_node_or_null(mesh.skeleton) != reaction.rig or not reaction._fit_actor():
		reaction.free()
		return null
	reaction.process_mode = Node.PROCESS_MODE_ALWAYS
	reaction.rig.add_child(reaction)
	person.tree_exiting.connect(reaction.retire, CONNECT_ONE_SHOT)
	person.visibility_changed.connect(reaction._visibility)
	mesh.visibility_changed.connect(reaction._visibility)
	reaction._page(part)
	return reaction

func _fit_actor() -> bool:
	head = rig.find_bone("Head")
	if head < 0: return false
	eye = rig.find_bone("Face_Eye_L")
	if eye < 0: eye = head
	ledger = zone.get_node_or_null(LEAF) as Marker3D
	for arm: Dictionary in arms:
		var suffix := "r" if float(arm.side) > 0. else "l"
		# The ordinary hand fit supplies the first two knuckles. Include the
		# terminal fingers and the real thumb so a prior fist cannot leave a
		# protruding curled fingertip at the edge of the book.
		for joint_name: String in ["thumb_01_", "thumb_02_", "thumb_03_", "index_03_", "middle_03_", "ring_03_", "pinky_03_"]:
			var joint := rig.find_bone(joint_name + suffix)
			if joint >= 0:
				arm.fingers.append({"bone":joint, "digit":joint_name.get_slice("_", 0), "angle":0.0, "axis":Vector3.RIGHT,
					"rest":rig.get_bone_rest(joint).basis.orthonormalized().get_rotation_quaternion()})
		var distal := rig.find_bone("index_03_" + suffix)
		var middle := rig.find_bone("index_02_" + suffix)
		if mini(distal, middle) < 0: continue
		var wrist := rig.get_bone_global_rest(int(arm.hand))
		var end := rig.find_bone("index_04_leaf_" + suffix)
		var third := rig.get_bone_global_rest(distal).origin
		var pad := third
		if end >= 0:
			pad = third.lerp(rig.get_bone_global_rest(end).origin, .81)
		else:
			var along := rig.get_bone_global_rest(middle).origin.direction_to(third)
			var scale_at_finger := (rig.global_basis * wrist.basis).get_scale().length() / sqrt(3.)
			pad += along * (.010 / maxf(.01, scale_at_finger))
		tips[int(arm.hand)] = wrist.affine_inverse() * pad
	return true

func _owns_pose() -> bool:
	return not retired and is_instance_valid(host) and is_instance_valid(zone) and host.zone_root == zone \
		and not zone.is_queued_for_deletion() and is_instance_valid(actor) and actor.is_visible_in_tree() \
		and is_instance_valid(body) and body.layers != 0 and body.is_visible_in_tree() and is_instance_valid(rig) \
		and is_instance_valid(conversation) and conversation.active and actor.get_meta("cast_dialogue_owner", 0) == conversation.get_instance_id() \
		and is_instance_valid(driver) and driver.story_dialogue_active and not driver.dead and not driver.distance_suspended \
		and not actor.has_meta("cast_work_owner") and not actor.has_meta("cast_social_owner") and not actor.has_meta("cast_cinematic_owner")

func _page(part: String) -> void:
	if part == beat: return
	beat = part
	since = float(conversation.elapsed)
	release_from = lifted
	if part == "reach": _choose_hand()
	if part == "nod" and nod_at < 0.: nod_at = since

func _carrying() -> bool:
	var carry := rig.get_node_or_null("SivsPailInRooksHand")
	if carry != null:
		var pail := carry.get("pail") as GeometryInstance3D
		if pail != null and pail.layers != 0 and pail.is_visible_in_tree(): return true
	for child in rig.get_children():
		var socket := child as BoneAttachment3D
		if socket == null or not socket.is_visible_in_tree(): continue
		if socket.bone_name not in [&"hand_l", &"hand_r"] and socket.bone_idx not in [arms[0].hand, arms[1].hand]: continue
		for item in socket.find_children("*", "GeometryInstance3D", true, false):
			if item.is_visible_in_tree() and item.layers != 0: return true
	return false

func _leaf_goal(arm: Dictionary) -> Dictionary:
	if not is_instance_valid(ledger) or not ledger.is_visible_in_tree() or not tips.has(int(arm.hand)): return {}
	var position_on_leaf := ledger.global_position
	var shoulder := IK.world(rig, int(arm.upper))
	var along := (position_on_leaf - shoulder).slide(Vector3.UP).normalized()
	if along.is_zero_approx() or along.dot(forward) < .20: return {}
	var along_hand := (along - Vector3.UP * .16).normalized()
	var normal := Vector3.DOWN.slide(along_hand).normalized() * float(arm.side)
	var wrist := Basis(along_hand.cross(normal), along_hand, normal) * (arm.frame as Basis)
	# Withdraw from the near corner, with independent air above the page.
	# Neither the fingertip nor the other fingers need to touch the book.
	var pad := position_on_leaf - along * .050 + Vector3.UP * .051
	var hand_scale := (rig.global_basis * rig.get_bone_global_pose(int(arm.hand)).basis).get_scale().abs()
	var goal := pad - wrist * (hand_scale * (tips[int(arm.hand)] as Vector3))
	if shoulder.distance_to(goal) > reach * .94: return {}
	return {"wrist":goal, "basis":wrist, "pad":pad, "distance":shoulder.distance_to(goal)}

func _choose_hand() -> void:
	chosen = {}
	if _carrying(): return
	var distance := INF
	for arm: Dictionary in arms:
		var offer := _leaf_goal(arm)
		if not offer.is_empty() and float(offer.distance) < distance:
			chosen = arm
			distance = float(offer.distance)
	if chosen.is_empty(): chosen = arms[1]

func _show_hand(amount: float) -> void:
	if chosen.is_empty() or amount <= .001: return
	var arm := chosen
	var side := float(arm.side)
	var hand := IK.world(rig, int(arm.hand))
	var offer := _leaf_goal(arm)
	var goal: Vector3
	var basis: Basis
	if offer.is_empty():
		# At his usual counter the book is across the square. His empty hand
		# only comes off his side, with no pointing or imaginary surface.
		var shoulder := IK.world(rig, int(arm.upper))
		goal = shoulder + (across * side * .055 + forward * .26 - Vector3.UP * .70) * reach
		var along := (forward * .47 + across * side * .08 - Vector3.UP * .58).normalized()
		var normal := (forward * .48 - across * side * .78 + Vector3.UP * .14).slide(along).normalized() * side
		basis = Basis(along.cross(normal), along, normal) * (arm.frame as Basis)
	else:
		goal = offer.wrist
		basis = offer.basis
	IK.solve(rig, arm, hand.lerp(goal, amount), across, basis, across * side * .78 + Vector3.DOWN * .76 - forward * .14, amount)
	for joint: Dictionary in arm.fingers:
		var bone := int(joint.bone)
		var softness := .035 if joint.digit in ["index", "middle"] else .16
		var open := (joint.rest as Quaternion) * Quaternion(joint.axis, float(joint.angle) * softness)
		rig.set_bone_pose_rotation(bone, rig.get_bone_pose_rotation(bone).slerp(open, amount))

func _process_modification() -> void:
	if not _owns_pose():
		retire()
		return
	across = (IK.world(rig, int(arms[1].upper)) - IK.world(rig, int(arms[0].upper))).slide(Vector3.UP).normalized()
	forward = driver.get_visible_forward().slide(Vector3.UP).slide(across).normalized()
	if forward.is_zero_approx() or across.is_zero_approx(): return
	var now := float(conversation.elapsed)
	var time := maxf(0., now - since)
	var still := is_instance_valid(preferences) and bool(preferences.settings.get("reduced_motion", false))
	if beat == "reach":
		lifted = 1. if still else smoothstep(.09, .94, time)
	else:
		lifted = 0. if still else release_from * (1. - smoothstep(.05, .86, time))
	if lifted > .001 and not chosen.is_empty():
		# Give even a newly equipped pail or other tool immediate ownership.
		if _carrying(): chosen = {}
		else: _show_hand(lifted)
	if beat == "under_cart" and nod_at < 0. and time >= .68:
		var audio: Node = conversation.audio_source
		var delivery: Dictionary = audio.get_dialogue_delivery() if is_instance_valid(audio) else {}
		var kael_still_speaking := bool(delivery.get("playing", false)) and str(delivery.get("speaker_id", "")) in ["kael", "player"]
		if not bool(delivery.get("pending", false)) and not bool(delivery.get("paused", false)) and not kael_still_speaking:
			nod_at = now
	var angle := 0.0
	if beat == "reach" and not chosen.is_empty() and not _leaf_goal(chosen).is_empty(): angle = .082 * lifted
	if nod_at >= 0.:
		var after := maxf(0., now - nod_at)
		angle = .107 if still else .148 * smoothstep(0., .31, after) - .125 * smoothstep(.37, .91, after)
	if absf(angle) > .0001:
		var parent_basis := (rig.global_basis * rig.get_bone_global_pose(rig.get_bone_parent(head)).basis).orthonormalized()
		var axis := parent_basis.inverse() * Vector3.UP.cross(forward)
		rig.set_bone_pose_rotation(head, Quaternion(axis.normalized(), angle) * rig.get_bone_pose_rotation(head))

func _visibility() -> void:
	if not _owns_pose(): retire()

func retire() -> void:
	if retired: return
	retired = true
	active = false
	if get_parent() != null: name = &"RetiringRookLedgerReaction"
	if not is_queued_for_deletion(): queue_free()

static func _frame(camera_rig: Node, person: Node3D, game_ref: WeakRef, part: String) -> Dictionary:
	var game := game_ref.get_ref() as Node
	if game == null or not is_instance_valid(person): return {}
	var pose = person.find_child(str(DISPLAY), true, false)
	if pose == null or pose.retired or pose.beat != part or not pose._owns_pose() or not is_instance_valid(game.player): return {}
	var eye: Vector3 = IK.world(pose.rig, pose.eye)
	var front: Vector3 = pose.forward
	var side: Vector3 = pose.across
	var other := eye - Vector3.UP * .19
	if part == "reach":
		if pose.chosen.is_empty() or pose._carrying(): return {}
		var offer: Dictionary = pose._leaf_goal(pose.chosen)
		if offer.is_empty(): return {} # On the lane, keep Kael in the ordinary conversation.
		other = pose.ledger.global_position
	var focus := eye.lerp(other, .54)
	var policy: Dictionary = game.hud.state._layout_policy
	if policy.is_empty(): return {}
	var size: Vector2 = policy.canvas_size
	var safe: Rect2 = policy.safe_rect
	var room: float = Layout.dialogue_layout(policy, false, 1, 4).frame.position.y - safe.position.y
	if size.x < 1. or size.y < 1. or room < size.y * .18: return {}
	var screen_y := (safe.position.y + room * .49) / size.y
	var tangent := tan(deg_to_rad(19.0))
	var half_height := .17 + absf(eye.y - other.y) * .54
	var horizontal := .22 + eye.slide(Vector3.UP).distance_to(other.slide(Vector3.UP)) * .52
	var dist := maxf(1.05, maxf(half_height / (maxf(.1,room/size.y) * tangent), horizontal / (tangent * size.x / size.y)))
	if dist > 3.75: return {}
	var player_xz := Vector2(game.player.global_position.x, game.player.global_position.z)
	for angle: float in [.46, -.46, .70, -.70]:
		var camera_at := focus + (front + side * angle + Vector3.UP * .12).normalized() * dist
		var nearest := Geometry2D.get_closest_point_to_segment(player_xz, Vector2(focus.x,focus.z), Vector2(camera_at.x,camera_at.z))
		if nearest.distance_squared_to(player_xz) < .095: continue
		var look := (focus-camera_at).normalized()
		var up := look.cross(Vector3.UP).normalized().cross(look)
		var aim := focus - up * (1. - 2.*screen_y) * dist * tangent
		var safe_eye: Vector3 = camera_rig._collide_camera(aim,camera_at)
		if safe_eye.distance_squared_to(camera_at) < .004:
			return {"subject_id":"rook_brams_ledger_%s_%d" % [part,person.get_instance_id()], "look":aim, "eye":safe_eye, "fov":38.}
	return {}
