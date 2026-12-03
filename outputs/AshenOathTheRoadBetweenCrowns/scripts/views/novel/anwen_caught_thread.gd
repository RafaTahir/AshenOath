extends "res://scripts/views/mira_hand_fit.gd"

## A slight turn of Anwen's free hand during her own conversation.
const Cast = preload("res://scripts/story_cast_profile.gd")
const TOPIC := "anwen_caught_thread"
const KEEPER := "sister_anwen"
const NODE_NAME := &"AnwenShowsTheThread"

var actor: Node3D
var host: Node
var zone: Node3D
var detail: MeshInstance3D
var body: MeshInstance3D
var dorsal_local := Vector3.ZERO
var talk: Node
var preferences: Node
var beat := ""
var started := 0.0
var retired := false
var cached_frame: Dictionary = {}

static func apply_page(person: Node3D, settings: Node, page: Dictionary, previous = null):
	var which := str(page.get("beat", ""))
	var keeper_page: bool = page.get("topic_id") == TOPIC and page.get("speaker_id") == KEEPER and which in ["yarn", "knuckle"]
	if is_instance_valid(previous):
		if keeper_page and previous.actor == person and previous.beat == which and previous._available(): return previous
		previous.retire()
	if not keeper_page or not is_instance_valid(person): return null
	var garment := person.find_child("AnwensWorkingHand", true, false) as MeshInstance3D
	if garment == null or garment.mesh == null or garment.skin == null or not garment.is_visible_in_tree(): return null
	if which == "knuckle" and int(garment.get("stage")) > 2: return null
	var game := garment.get("host") as Node
	if not is_instance_valid(game) or game.current_zone_id != "greyfen" or not is_instance_valid(game.zone_root): return null
	if Cast.registered_actor(game.zone_root, KEEPER) != person or game._story_has_active_combat(): return null
	var performance := person.get_node_or_null("StoryPerformance")
	if performance == null or not performance.active or person.get_meta("cast_dialogue_owner", 0) != performance.get_instance_id(): return null
	var animation: Node = performance.driver
	if not is_instance_valid(animation) or not animation.is_valid() or not animation.story_dialogue_active: return null

	var turn := new()
	turn.name = NODE_NAME
	turn.actor = person
	turn.host = game
	turn.zone = game.zone_root
	turn.detail = garment
	turn.body = garment.get_parent() as MeshInstance3D
	turn.talk = performance
	turn.preferences = settings
	turn.beat = which
	turn.started = float(performance.elapsed)
	if not turn.fit(animation) or garment.get_node_or_null(garment.skeleton) != turn.rig or not turn._available():
		turn.free()
		return null
	var contact: Dictionary = garment._contact(which)
	if contact.is_empty():
		turn.free()
		return null
	turn._frame_movement(contact)
	turn.process_mode = Node.PROCESS_MODE_ALWAYS
	turn.rig.add_child(turn)
	garment.visibility_changed.connect(turn._on_visibility)
	person.tree_exiting.connect(turn.retire, CONNECT_ONE_SHOT)
	return turn

static func frame_contact(keeper: Node3D, key: String, actual_contact: Dictionary) -> Dictionary:
	if actual_contact.is_empty() or not is_instance_valid(keeper): return actual_contact
	var turn = keeper.find_child(str(NODE_NAME), true, false)
	if turn != null and turn.beat == key and turn._available() and not turn.cached_frame.is_empty():
		return turn.cached_frame
	return actual_contact

func _available() -> bool:
	if retired or not is_instance_valid(actor) or not is_instance_valid(host) or not is_instance_valid(zone): return false
	if host.zone_root != zone or zone.is_queued_for_deletion() or not actor.is_visible_in_tree(): return false
	if not is_instance_valid(talk) or not talk.active or actor.get_meta("cast_dialogue_owner", 0) != talk.get_instance_id(): return false
	if not is_instance_valid(driver) or driver.dead or driver.distance_suspended or not driver.story_dialogue_active: return false
	if not is_instance_valid(detail) or not detail.is_visible_in_tree() or detail.layers == 0 or not is_instance_valid(rig): return false
	if not is_instance_valid(body) or body.layers == 0 or not body.is_visible_in_tree(): return false
	if int(detail.get("stage")) < 1 or (beat == "knuckle" and int(detail.get("stage")) > 2): return false
	if actor.has_meta("cast_work_owner") or actor.has_meta("cast_social_owner") or actor.has_meta("cast_cinematic_owner"): return false
	# The keeper's usual staff is in her right hand. Alternate fits or a
	# left-hand cloth, basket or meal retain their own left-arm pose.
	var left: int = arms[0].hand
	for child: Node in rig.get_children():
		var socket := child as BoneAttachment3D
		if socket == null or socket.bone_idx != left or not socket.is_visible_in_tree(): continue
		for item: Node in socket.find_children("*", "GeometryInstance3D", true, false):
			var shape := item as GeometryInstance3D
			if shape.layers != 0 and shape.is_visible_in_tree(): return false
	return true

func _reduced() -> bool:
	return is_instance_valid(preferences) and bool(preferences.settings.get("reduced_motion", false))

func _amount() -> float:
	var t := maxf(0.0, float(talk.elapsed) - started)
	if beat == "yarn":
		return 1.0 if _reduced() else lerpf(0.20, 1.0, smoothstep(0.0, 0.74, t))
	return 0.0 if _reduced() else 0.50 * (1.0 - smoothstep(0.0, 1.02, t))

func _lift() -> Vector3:
	return Vector3.UP * 0.019 + forward * 0.010 + across * 0.004

func _roll(contact_normal: Vector3, axis: Vector3) -> float:
	var normal := contact_normal.slide(axis).normalized()
	var outward := (Vector3.UP * 0.72 - across * 0.70 + forward * 0.18).slide(axis).normalized()
	if normal.is_zero_approx() or outward.is_zero_approx(): return 0.0
	return clampf(normal.signed_angle_to(outward, axis), -0.14, 0.14)

func _frame_movement(contact: Dictionary) -> void:
	# The dialogue camera composes once per page. Frame the middle of the
	# small actual arc, leaving the entire wrist and knuckle inside it.
	var left: Dictionary = arms[0]
	var wrist := rig.global_transform * rig.get_bone_global_pose(int(left.hand))
	var basis := wrist.basis.orthonormalized()
	var axis := (basis * (left.frame as Basis).inverse().y).normalized()
	dorsal_local = (basis.inverse() * (contact.normal as Vector3)).normalized()
	var amount := _amount() if _reduced() else (0.60 if beat == "yarn" else 0.25)
	var turn := Basis(axis, _roll(contact.normal, axis) * amount)
	var point: Vector3 = contact.point
	var normal: Vector3 = contact.normal
	cached_frame = {"point":wrist.origin + _lift() * amount + turn * (point - wrist.origin), "normal":(turn * normal).normalized()}

func _process_modification() -> void:
	if not _available():
		retire()
		return
	var amount := _amount()
	if amount < 0.001: return
	var left: Dictionary = arms[0]
	var wrist := rig.global_transform * rig.get_bone_global_pose(int(left.hand))
	var basis := wrist.basis.orthonormalized()
	var axis := (basis * (left.frame as Basis).inverse().y).normalized()
	var roll := Basis(axis, _roll(basis * dorsal_local, axis) * amount)
	var shoulder := IK.world(rig, int(left.upper))
	var elbow := IK.world(rig, int(left.lower))
	var pole := elbow - shoulder + across * (0.014 * amount)
	IK.solve(rig, left, wrist.origin + _lift() * amount, across, roll * basis, pole, 1.0)

func _on_visibility() -> void:
	if not is_instance_valid(detail) or not detail.is_visible_in_tree(): retire()

func retire() -> void:
	if retired: return
	retired = true
	active = false
	if get_parent() != null: name = &"RetiringAnwenThreadPose"
	if not is_queued_for_deletion(): queue_free()
