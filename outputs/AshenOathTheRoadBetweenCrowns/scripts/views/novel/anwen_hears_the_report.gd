extends SkeletonModifier3D

## The four fitted lid controls belong to Anwen's original face. The ordinary
## driver still owns her pupils, brow, speech, head and spontaneous blinks.
const Cast = preload("res://scripts/story_cast_profile.gd")
const Frame = preload("res://scripts/views/dialogue_detail_frame.gd")
const TAG := preload("res://scripts/models/novel_dialogue_page.gd").ANWEN_REPORT_TAG
const REPORT := "report_decision"
const ROAD := "main_road_of_crows"
const PASSAGE := [
	["asks", "sister_anwen", "The boy?"],
	["unidentified", "player", "No body I could identify."],
	["promise", "player", "Don't make that into a promise. I haven't found him. That's all it means."],
	["understands", "sister_anwen", "I understand."],
]

var game: Node
var person: Node3D
var listener: Node3D
var delivery: Node
const HeadControls = preload("res://scripts/story_head_modifier.gd")

var head: HeadControls
var skin: MeshInstance3D
var eyes := PackedInt32Array()
var lids := PackedInt32Array()
var turn := ""
var elapsed := 0.0
var start_amount := 0.0
var amount := 0.0
var reduced := false

static func bind_report(host: Node, keeper: Node3D, scene: Dictionary) -> void:
	if host.current_zone_id != "greyfen" or not is_instance_valid(keeper) or keeper.get("interaction_id") != "sister_anwen": return
	if not keeper.is_visible_in_tree() or Cast.registered_actor(host.zone_root, "sister_anwen") != keeper: return
	if not host.quests.is_active(ROAD) or not host.quests.is_objective_done(ROAD, "fight_ghoulkin") or host.quests.is_objective_done(ROAD, "return_village"): return
	if bool(host.story_state.get_flag("novel_oren_found", false)) or bool(host.story_state.get_flag("novel_oren_buried", false)): return
	var pages: Array = scene.get("pages", [])
	for i in pages.size():
		var source: Dictionary = pages[i]
		if source.get("line_id") != "report.oren_crow" and source.get("cart_observation") != "oren": continue
		if i + 1 < pages.size() and pages[i + 1].get("beat") == "report.oren.asks": return
		# This is the surviving, clue-filtered page. The short answer claims no
		# track, wrapping or body that a partial investigation missed.
		var at := i + 1
		for row: Array in PASSAGE:
			var key := "report.oren." + str(row[0])
			var anwen: bool = row[1] == "sister_anwen"
			var page := {"scene_id":REPORT, "speaker_id":row[1], "speaker":"Anwen" if anwen else "Kael",
				"text":row[2], "line_id":key, "text_id":key, "beat":key, "performance":{
					"emotion":"concerned" if anwen else "neutral", "listener_emotion":"concerned",
					"gesture":"", "listener_gesture":"", "framing":"authored_close"}}
			page[TAG] = weakref(host)
			if anwen: page["speaker_actor_id"] = keeper.get_instance_id()
			pages.insert(at, page)
			at += 1
		return

static func for_page(page: Dictionary, keeper: Node3D, kael: Node3D, settings: Node, prior):
	page.erase("dialogue_insert")
	var reference := page[TAG] as WeakRef
	var host := reference.get_ref() as Node if reference != null else null
	if host == null or host.current_zone_id != "greyfen" or Cast.registered_actor(host.zone_root, "sister_anwen") != keeper:
		if is_instance_valid(prior): prior.retire()
		return null
	if is_instance_valid(prior) and (prior.person != keeper or prior.listener != kael or not prior._owns_lids()):
		prior.retire()
		prior = null
	var visit = prior
	if visit == null:
		var talk := keeper.get_node_or_null("StoryPerformance")
		if talk == null or not talk.active or talk.listener != kael or not is_instance_valid(talk.face): return null
		var face := keeper.find_child("Anwen_Review_face", true, false) as MeshInstance3D
		if face == null or face.skin == null or not face.is_visible_in_tree() or face.layers == 0: return null
		var skeleton := face.get_node_or_null(face.skeleton) as Skeleton3D
		var original := talk.face.head_modifier as HeadControls
		if original == null or skeleton == null or original.get_parent() != skeleton or not original.has_living_face(): return null
		visit = new()
		visit.name = "AnwenListensForOren"
		visit.game = host
		visit.delivery = talk
		visit.person = keeper
		visit.listener = kael
		visit.skin = face
		visit.head = original
		for side: String in ["L", "R"]:
			visit.eyes.append(skeleton.find_bone("Face_Eye_" + side))
			visit.lids.append(skeleton.find_bone("Face_LidUpper_" + side))
			visit.lids.append(skeleton.find_bone("Face_LidLower_" + side))
		visit.process_mode = Node.PROCESS_MODE_ALWAYS
		visit.reduced = is_instance_valid(settings) and bool(settings.settings.get("reduced_motion", false))
		# Run after the ordinary owner; any extra closure lasts just this pose.
		skeleton.add_child(visit)
	if not visit._owns_lids():
		visit.retire()
		return null
	var next := str(page.beat).get_slice(".", 2)
	if visit.turn != next:
		visit.turn = next
		visit.elapsed = 0.0
		visit.start_amount = visit.amount
		if visit.reduced: visit.amount = 1.0 if next in ["unidentified", "promise"] else 0.0
	page["dialogue_insert"] = Callable(visit, "compose")
	return visit

func _owns_lids() -> bool:
	return not is_queued_for_deletion() and is_instance_valid(game) and game.current_zone_id == "greyfen" \
		and is_instance_valid(person) and is_instance_valid(listener) and is_instance_valid(skin) and skin.is_visible_in_tree() and skin.layers != 0 \
		and is_instance_valid(delivery) and delivery.active and delivery.actor == person and delivery.listener == listener \
		and person.get_meta("cast_dialogue_owner", 0) == delivery.get_instance_id() and is_instance_valid(delivery.driver) \
		and not delivery.driver.dead and delivery.driver.story_dialogue_active and is_instance_valid(delivery.face) \
		and delivery.face.conversation_active and not delivery.face.terminal_dead and delivery.face.head_modifier == head \
		and is_instance_valid(head) and head.active and head.get_parent() == get_parent()

func _process(delta: float) -> void:
	if not _owns_lids():
		retire()
		return
	if reduced: return
	var audio: Node = delivery.audio_source
	if is_instance_valid(audio):
		var voice: Dictionary = audio.get_dialogue_delivery(false)
		if voice.get("paused", false) or voice.get("pending", false): return
	elapsed += minf(delta, .10)
	match turn:
		"unidentified":
			amount = lerpf(start_amount, 1.0, smoothstep(.46, .86, elapsed))
		"promise":
			# Fast page advance still begins from the actually visible position.
			amount = lerpf(start_amount, 1.0, smoothstep(0.0, .31, elapsed))
		"understands":
			amount = lerpf(start_amount, 0.0, smoothstep(.05, .54, elapsed))
		_:
			amount = 0.0

func _process_modification() -> void:
	if amount <= 0.0 or not _owns_lids(): return
	var skeleton := get_skeleton()
	var blink := float(head.blink_closure)
	# The keeper's painted upper and lower lid margins carry different
	# amounts of Head weight. Bring the upper lid farther to meet the lower
	# across the iris, keeping the medial and lateral canthi in the face.
	for i in lids.size():
		var upper := i % 2 == 0
		var offset := Vector3(0, -.0230, .0044) if upper else Vector3(0, .0120, .0032)
		var automatic := Vector3(0, -.018, .004) if upper else Vector3(0, .010, .003)
		var extra := maxf(0.0, amount - blink * absf(automatic.y / offset.y))
		if extra <= 0.0: continue
		var bone := lids[i]
		var base := skeleton.get_bone_pose_position(bone)
		skeleton.set_bone_pose_position(bone, base + skeleton.get_bone_rest(bone).basis * (offset * extra))

func compose(camera: Node, subject: Node3D) -> Dictionary:
	if subject != person or not _owns_lids(): return {}
	var rig := get_skeleton()
	var midpoint := rig.get_bone_global_pose(eyes[0]).origin.lerp(rig.get_bone_global_pose(eyes[1]).origin, .5)
	var focus := rig.to_global(midpoint) - Vector3.UP * .041
	var outward: Vector3 = delivery.driver.get_visible_forward().slide(Vector3.UP).normalized()
	var avoid := {}
	avoid[listener] = .25
	return Frame.compose(game, camera, focus, outward, Vector2(.146, .118), .71,
		"anwen_hears_the_report_%d" % person.get_instance_id(), avoid)

func retire() -> void:
	if is_queued_for_deletion(): return
	active = false
	set_process(false)
	queue_free()
