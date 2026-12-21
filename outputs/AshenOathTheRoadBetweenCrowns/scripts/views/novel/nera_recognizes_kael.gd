extends SkeletonModifier3D

const Cast = preload("res://scripts/story_cast_profile.gd")
const Scar = preload("res://scripts/views/nera_lower_lip_scar.gd")
const Cuff = preload("res://scripts/views/novel/kaels_eastern_crossing_wrist.gd")
const DetailFrame = preload("res://scripts/views/dialogue_detail_frame.gd")
const PumpHands = preload("res://scripts/views/novel/nera_wringing_her_hands.gd")
const TAG := preload("res://scripts/models/novel_dialogue_page.gd").NERA_RECOGNITION_TAG
const RECOLLECTION := [
	"Kael: When did you recognize me?",
	"Nera: At the wheel. You took the bar in your right hand. Your sleeve pulled back.",
	"Kael: The eastern crossing.",
	"Nera: Eight years ago. You remember a road."
]

var pump_hands: PumpHands
var person: Node3D
var listener: Node3D
var talk: Node
var face: Node
var rig: Skeleton3D
var player_rig: Skeleton3D
var sleeve: Node
var host: WeakRef
var eye: int
var wrist: int
var mouth_offsets: Dictionary = {}
var beat: StringName
var elapsed := 0.0
var pressure := 0.0
var reduced := false
var owns_gaze := false
var last_target := Vector3.ZERO

# Regional work points and their living-cast aliases can have different node
# names. Give every spoken line its actual Nera before the HUD resolves voices.
static func resident(activities: Node, id: String) -> Node3D:
	if id not in ["saga_maren", "saga_nera"]: return null
	var point: Node3D = activities.points.get(id)
	if not is_instance_valid(point) or not point.is_visible_in_tree(): return null
	var alias_id := int(activities.read_tag(point, "saga_actor_instance", 0))
	var actor := point
	if alias_id > 0:
		actor = instance_from_id(alias_id) as Node3D if is_instance_id_valid(alias_id) else null
	if not is_instance_valid(actor) or not actor.is_visible_in_tree() or not activities.host.zone_root.is_ancestor_of(actor): return null
	var registered := Cast.registered_actor(activities.host.zone_root, id)
	if is_instance_valid(registered) and registered != actor and registered != point:
		if int(activities.read_tag(registered, "saga_actor_instance", 0)) != actor.get_instance_id(): return null
	return actor if actor.find_child("C12_MotionFittedAssembly", true, false) != null else null

static func can_remember(activities: Node, id: String) -> bool:
	if id not in ["saga_maren", "saga_nera"]: return false
	var heard: bool = activities._flag("escort_abandonment_acknowledged") or activities.host.quests.is_completed("side_escort_01")
	return heard and resident(activities, id) != null

static func bind_pages(activities: Node, id: String, pages: Array, recollection := false) -> void:
	var actor := resident(activities, id)
	if actor == null: return
	var seen_nera := false
	var heard_reply := false
	var washed: bool = not recollection and activities.host.current_zone_id == "greyfen" and activities.host.quests.is_objective_done("side_escort_01","steady_arrival") and not activities.host.quests.is_completed("side_escort_01")
	for page: Dictionary in pages:
		var speaker := str(page.get("speaker_id", ""))
		var key: StringName
		if Cast.same_person(speaker, "nera"):
			page["speaker_actor_id"] = actor.get_instance_id()
			if not seen_nera:
				seen_nera = true
				key = &"wrist"
			elif washed and heard_reply:
				# Her second speaking turn during the first account follows the
				# patient and wheel work. A later recollection has dry hands.
				key = &"pump"
				washed = false
		elif speaker == "player" and seen_nera and not heard_reply:
			heard_reply = true
			key = &"answer"
		elif speaker == "player" and heard_reply and not recollection:
			key = &"admission"
		if not key.is_empty():
			page[TAG] = {"actor":weakref(actor), "host":weakref(activities.host), "beat":key,
				"show_wrist": key == &"admission" or (recollection and key == &"wrist")}

static func for_page(page: Dictionary, actor: Node3D, player: Node3D, settings: Node):
	var mark: Dictionary = page[TAG]
	if mark.actor.get_ref() != actor or not is_instance_valid(player): return null
	var delivery := actor.get_node_or_null("StoryPerformance")
	if delivery == null or not delivery.active or delivery.actor != actor or delivery.listener != player: return null
	if actor.get_meta("cast_dialogue_owner", 0) != delivery.get_instance_id(): return null
	var skin := actor.find_child("C12_MotionFittedAssembly", true, false) as MeshInstance3D
	if skin == null or skin.layers == 0 or not skin.is_visible_in_tree(): return null
	var skeleton := skin.get_node_or_null(skin.skeleton) as Skeleton3D
	if skeleton == null or not is_instance_valid(delivery.face) or not delivery.face.valid: return null
	var acting_face: Node = delivery.face
	if not is_instance_valid(acting_face.head_modifier) or acting_face.head_modifier.get_parent() != skeleton: return null
	var gesture := new()
	gesture.name = "NeraAtTheEasternCrossing"
	gesture.person = actor
	gesture.listener = player
	gesture.rig = skeleton
	gesture.talk = delivery
	gesture.face = acting_face
	gesture.host = mark.host
	gesture.beat = mark.beat
	gesture.reduced = is_instance_valid(settings) and bool(settings.settings.get("reduced_motion", false))
	gesture.eye = skeleton.find_bone("Face_Eye_R")
	if gesture.beat == &"wrist":
		var driver: Node = player.get("animation_driver")
		gesture.player_rig = driver.get_skeleton() if is_instance_valid(driver) else null
		gesture.wrist = gesture.player_rig.find_bone("hand_r") if gesture.player_rig != null else -1
		if gesture.eye < 0 or gesture.wrist < 0:
			gesture.free()
			return null
	elif gesture.beat == &"answer":
		for side: String in ["L", "R"]:
			var corner := skeleton.find_bone("Face_Mouth_" + side)
			if corner < 0: continue
			var inward := -1.0 if side == "L" else 1.0
			gesture.mouth_offsets[corner] = skeleton.get_bone_rest(corner).basis * Vector3(inward * .0012, .0014, -.0005)
		if gesture.mouth_offsets.size() != 2:
			gesture.free()
			return null
	gesture.process_mode = Node.PROCESS_MODE_ALWAYS
	skeleton.add_child(gesture)
	if gesture.beat == &"pump":
		gesture.pump_hands = PumpHands.begin(actor,delivery,skin,gesture.reduced)
		if not is_instance_valid(gesture.pump_hands):
			gesture.retire()
			return null
		var performance: Dictionary = page.get("performance",{}).duplicate()
		performance["gesture"] = ""
		performance.erase("body_gesture")
		page["performance"] = performance
	elif gesture.beat != &"answer":
		gesture.sleeve = Cuff.reveal(player)
	page["dialogue_insert"] = gesture.compose.bind(bool(mark.show_wrist))
	return gesture

func _available() -> bool:
	return is_instance_valid(person) and person.is_visible_in_tree() and is_instance_valid(listener) \
		and is_instance_valid(talk) and talk.active and talk.actor == person and talk.listener == listener \
		and person.get_meta("cast_dialogue_owner", 0) == talk.get_instance_id() \
		and is_instance_valid(talk.driver) and not talk.driver.dead and talk.driver.story_dialogue_active \
		and is_instance_valid(face) and face.conversation_active and not face.terminal_dead

func _process(delta: float) -> void:
	if not _available():
		retire()
		return
	var audio: Node = talk.audio_source
	var delivery: Dictionary = audio.get_dialogue_delivery(false) if is_instance_valid(audio) else {}
	if delivery.get("pending", false) or delivery.get("paused", false): return
	elapsed += minf(delta, .1)
	if beat == &"pump":
		if is_instance_valid(pump_hands): pump_hands.elapsed = elapsed
		if reduced or elapsed >= 2.56: set_process(false)
		return
	if beat == &"admission":
		set_process(false)
		return
	if beat == &"answer":
		if talk.speaking or talk.page_speaker != "player":
			retire()
			return
		pressure = .60 if reduced else smoothstep(.02, .36, elapsed) * (1.0 - smoothstep(1.15, 1.85, elapsed))
		Scar.set_press(person, pressure)
		if reduced or elapsed >= 1.85: set_process(false)
		return
	if reduced or elapsed > 1.85 or not is_instance_valid(player_rig) or not talk.speaking:
		_release_gaze()
		set_process(false)
		return
	if (owns_gaze and not _holds_gaze()) or (not owns_gaze and (face.attention_mode != "actor" or face.focus_target != listener)):
		set_process(false)
		return
	var origin := rig.to_global(rig.get_bone_global_pose(eye).origin)
	var hand := player_rig.to_global(player_rig.get_bone_global_pose(wrist).origin)
	var mark: Marker3D = sleeve.marker() if is_instance_valid(sleeve) else null
	if is_instance_valid(mark): hand = mark.global_position
	var partner := listener.global_position + Vector3.UP * float(listener.get_meta("cast_eye_height", 1.55))
	var downward := smoothstep(.10, .55, elapsed) * (1.0 - smoothstep(.95, 1.85, elapsed))
	last_target = partner.lerp(hand, downward)
	if origin.distance_squared_to(last_target) > .0225:
		owns_gaze = face.set_focus_point(last_target)

func _process_modification() -> void:
	if pressure <= 0.0 or not _available() or talk.speaking: return
	for corner: int in mouth_offsets:
		var offset: Vector3 = mouth_offsets[corner]
		rig.set_bone_pose_position(corner, rig.get_bone_pose_position(corner) + offset * pressure)

func _holds_gaze() -> bool:
	return is_instance_valid(face) and face.attention_mode == "point" and face.focus_point.is_equal_approx(last_target)

func _release_gaze() -> void:
	if owns_gaze and _holds_gaze() and _available(): face.set_focus_target(listener)
	owns_gaze = false

func retire() -> void:
	if is_queued_for_deletion(): return
	_release_gaze()
	if is_instance_valid(pump_hands): pump_hands.retire()
	if is_instance_valid(sleeve): sleeve.retire()
	if beat == &"answer" and is_instance_valid(person): Scar.set_press(person, 0.0)
	pressure = 0.0
	active = false
	set_process(false)
	queue_free()

func compose(camera: Node, actor: Node3D, show_wrist: bool) -> Dictionary:
	var game := host.get_ref() as Node
	if game == null or actor != person or not game.zone_root.is_ancestor_of(actor): return {}
	if beat == &"pump":
		return pump_hands.compose(camera,game) if is_instance_valid(pump_hands) else {}
	var scar := Scar.marker(actor) as Marker3D
	var driver := actor.find_child("CharacterAnimationDriver", true, false)
	if scar == null or not scar.is_visible_in_tree() or driver == null: return {}
	var outward: Vector3 = driver.get_visible_forward().slide(Vector3.UP).normalized()
	var focus := scar.global_position + Vector3.UP * .040
	var half_height := .155
	var half_width := .19
	var min_distance := .86
	var key := "nera_recognition"
	var mark: Marker3D = sleeve.marker() if show_wrist and is_instance_valid(sleeve) else null
	var hand_shot := is_instance_valid(mark) and mark.is_visible_in_tree()
	if hand_shot:
		focus = mark.global_position
		outward = mark.global_basis.z.normalized()
		half_height = .060
		half_width = .095
		min_distance = .35
		key = "kaels_crossing_wrist"
	var clearance := {}
	clearance[game.player] = .158 if hand_shot else .27
	if hand_shot: clearance[actor] = .27
	var side := mark.global_basis.x if hand_shot else Vector3.RIGHT
	return DetailFrame.compose(game, camera, focus, outward, Vector2(half_width, half_height), min_distance,
		"%s_%d" % [key, actor.get_instance_id()], clearance, side)
