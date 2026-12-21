extends Node

const Figure = preload("res://scripts/views/halvern_unhelmed.gd")
const Touch = preload("res://scripts/views/halvern_touches_his_neck.gd")
const Frame = preload("res://scripts/views/dialogue_detail_frame.gd")
const TAG := preload("res://scripts/models/novel_dialogue_page.gd").HALVERN_YARD_TAG
var game: Node
var actor: Node3D
var talk: Node
var eyes: Node3D
var mark: Node3D
var gesture: Node
var doorway: Node3D
var last_look := Vector3.INF
var moved_lids := false
var elapsed := 0.0
var beat := ""

static func pending(host: Node) -> bool:
	return host.current_zone_id == "undercroft" and str(host.story_state.get_flag("halvern_fate", "")) == ""

static func preserved(host: Node) -> bool:
	return host.current_zone_id == "undercroft" and host.story_state.get_flag("halvern_fate", "") == "witness"

static func bind_memory(host: Node, witness: Node3D, topic: Dictionary) -> void:
	if not preserved(host) or not is_instance_valid(witness) or not host.zone_root.is_ancestor_of(witness) or witness.get("interaction_id") != "halvern": return
	for page: Dictionary in topic.get("pages", []):
		if page.get("topic_id") == "halvern_preserved_words" and page.get("beat") == "halvern.preserved_road" and page.get("speaker_id") == "halvern":
			page[TAG] = weakref(host)
			page["speaker_actor_id"] = witness.get_instance_id()

static func bind_pages(host: Node, witness: Node3D, content: Dictionary) -> void:
	if not is_instance_valid(witness) or witness.get("interaction_id") != "halvern" or not host.zone_root.is_ancestor_of(witness): return
	Figure.install(witness)
	if not pending(host): return
	for page: Dictionary in content.get("pages", []):
		if page.get("scene_id") != "halvern" or page.get("speaker_id") != "halvern" or page.get("read_only", false): continue
		if page.get("beat") not in ["halvern.sanctuary", "halvern.yard", "halvern.road"]: continue
		page[TAG] = weakref(host)
		page["speaker_actor_id"] = witness.get_instance_id()

static func for_page(page: Dictionary, witness: Node3D, settings: Node):
	var source := page[TAG] as WeakRef
	var host := source.get_ref() as Node
	if host == null or not host.zone_root.is_ancestor_of(witness) or witness.get("interaction_id") != "halvern": return null
	var remembered: bool = page.get("beat") == "halvern.preserved_road"
	if not (preserved(host) if remembered else pending(host)): return null
	var performance := witness.get_node_or_null("StoryPerformance")
	if performance == null or not performance.active or performance.listener != host.player: return null
	var eye: Node3D = Figure.marker(witness, &"HalvernEyes")
	var neck: Node3D = Figure.marker(witness, &"HalvernNeckMark")
	if not is_instance_valid(eye) or not is_instance_valid(neck): return null
	var visit := new()
	visit.game = host
	visit.actor = witness
	visit.talk = performance
	visit.eyes = eye
	visit.mark = neck
	visit.beat = str(page.beat)
	visit.process_mode = Node.PROCESS_MODE_ALWAYS
	performance.add_child(visit)
	visit.set_process(false)
	if visit.beat == "halvern.yard":
		visit.gesture = Touch.begin(witness, settings, neck)
	if visit.beat in ["halvern.road", "halvern.preserved_road"]:
		if is_instance_valid(settings) and bool(settings.settings.get("reduced_motion", false)):
			Figure.set_eyes_at_rest(witness, .18)
			visit.moved_lids = true
		else:
			visit.doorway = host.zone_root.get_node_or_null("gate_record_hall") as Node3D
			visit.set_process(true)
	page["dialogue_insert"] = Callable(visit, "compose")
	return visit

func _owned() -> bool:
	return is_instance_valid(game) and (preserved(game) if beat == "halvern.preserved_road" else pending(game)) and is_instance_valid(actor) and actor.is_visible_in_tree() and is_instance_valid(talk) and talk.active and actor.get_meta("cast_dialogue_owner", 0) == talk.get_instance_id()

func _process(delta: float) -> void:
	if not _owned() or not is_instance_valid(eyes):
		retire()
		return
	var face: Node = talk.face
	if not talk.speaking: return
	var audio: Node = talk.audio_source
	var voice: Dictionary = audio.get_dialogue_delivery(false) if is_instance_valid(audio) else {}
	if voice.get("paused", false) or voice.get("pending", false): return
	elapsed += minf(delta, .1)
	var blink := smoothstep(.13, .26, elapsed) * (1.0 - smoothstep(.31, .53, elapsed))
	var rest := .16 if beat == "halvern.preserved_road" else 0.0
	Figure.set_eyes_at_rest(actor, lerpf(rest, 1.0, blink))
	moved_lids = true
	if elapsed >= 2.85:
		_release_look()
		set_process(false)
		return
	if not is_instance_valid(doorway) or not is_instance_valid(face): return
	if last_look.is_finite():
		if face.attention_mode != "point" or not face.focus_point.is_equal_approx(last_look):
			last_look = Vector3.INF
			set_process(false)
			return
	elif face.attention_mode != "actor" or face.focus_target != game.player: return
	var origin := eyes.global_position
	var partner: Vector3 = game.player.global_position + Vector3.UP * float(game.player.get_meta("cast_eye_height", 1.55))
	var towards := origin.direction_to(doorway.global_position + Vector3.UP * 1.35)
	var other := origin.direction_to(partner)
	if towards.is_zero_approx() or other.is_zero_approx(): return
	var move := smoothstep(.08, .75, elapsed) * (1.0 - smoothstep(1.92, 2.85, elapsed))
	# Put the direction of the actual distant door on the face driver's
	# nearby focus sphere. It only accepts points within ten metres.
	var point := origin + other.slerp(towards, move * .92) * 2.0
	if face.set_focus_point(point): last_look = point

func compose(camera: Node, person: Node3D) -> Dictionary:
	if person != actor or not _owned() or not is_instance_valid(eyes) or not is_instance_valid(mark): return {}
	var goal := eyes.global_position - Vector3.UP * .046
	var outward := eyes.global_basis.z.normalized()
	var size := Vector2(.17, .145)
	var distance := .65
	if beat == "halvern.yard":
		goal = mark.global_position.lerp(eyes.global_position, .23)
		outward = (outward * .65 + mark.global_basis.z.normalized() * .75).normalized()
		size = Vector2(.16, .14)
		distance = .56
	var clearance := {}
	clearance[game.player] = .26
	return Frame.compose(game, camera, goal, outward, size, distance, "%s_%d" % [beat, actor.get_instance_id()], clearance)

func _release_look() -> void:
	if moved_lids and is_instance_valid(actor):
		Figure.set_eyes_at_rest(actor, 0.0)
	moved_lids = false
	if not last_look.is_finite(): return
	if is_instance_valid(talk) and talk.active and is_instance_valid(talk.face) and talk.face.attention_mode == "point" and talk.face.focus_point.is_equal_approx(last_look):
		talk.face.set_focus_target(talk.listener)
	last_look = Vector3.INF

func retire() -> void:
	if is_queued_for_deletion(): return
	set_process(false)
	_release_look()
	if is_instance_valid(gesture): gesture.retire()
	gesture = null
	queue_free()

func _exit_tree() -> void:
	_release_look()
	if is_instance_valid(gesture): gesture.retire()
