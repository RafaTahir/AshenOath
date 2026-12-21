extends Node

const Cup = preload("res://scripts/views/edric_holds_his_cup.gd")
const Cast = preload("res://scripts/story_cast_profile.gd")
const TAG := preload("res://scripts/models/novel_dialogue_page.gd").EDRIC_ADMISSION_TAG
const SCENE := "edric_campaign"
var actor: Node3D
var host: Node
var delivery: Node
var held: Node
var face: Node
var towards: Node3D
var last_point := Vector3.INF
var elapsed := 0.0

static func pending(game: Node) -> bool:
	return game.current_zone_id == "record_hall" and game.story_state.get_flag("castle_haunting_cleared", false) == true and str(game.story_state.get_flag("edric_stance", "")) == ""

static func bind_pages(game: Node, person: Node3D, scene: Dictionary) -> void:
	if not pending(game) or Cast.registered_actor(game.zone_root, SCENE) != person: return
	var pages: Array = scene.get("pages", [])
	for page: Dictionary in pages:
		if page.get("scene_id") != SCENE or page.get("read_only", false): continue
		var beat := str(page.get("beat", ""))
		if beat not in ["greeting", "edric.admission", "edric.kaels_answer"]: continue
		page[TAG] = weakref(game)
		page["edric_cup"] = &"admission" if beat == "edric.admission" else &"hold"
		if page.get("speaker_id") == "edric": page["speaker_actor_id"] = person.get_instance_id()

static func for_page(page: Dictionary, person: Node3D, settings: Node, previous):
	var binding := page[TAG] as WeakRef
	var game := binding.get_ref() as Node
	if game == null or not pending(game) or Cast.registered_actor(game.zone_root, SCENE) != person:
		if is_instance_valid(previous): previous.retire()
		return null
	var scene := person.get_node_or_null("StoryPerformance")
	if scene == null or not scene.active or scene.listener != game.player:
		if is_instance_valid(previous): previous.retire()
		return null
	var visit = previous
	if is_instance_valid(visit) and visit.actor != person:
		visit.retire()
		visit = null
	if not is_instance_valid(visit):
		visit = new()
		visit.host = game
		visit.actor = person
		visit.delivery = scene
		visit.face = scene.face
		visit.name = "EdricAtTheLedger"
		visit.process_mode = Node.PROCESS_MODE_ALWAYS
		scene.add_child(visit)
	visit._release_look()
	visit.held = Cup.apply_page(person, settings, page, visit.held)
	if not is_instance_valid(visit.held):
		visit.retire()
		return null
	if page.get("edric_cup") == &"admission":
		page["dialogue_insert"] = Callable(Cup, "frame").bind(weakref(game))
		visit._look_at_the_proof(settings)
	return visit

func _look_at_the_proof(settings: Node) -> void:
	if is_instance_valid(settings) and bool(settings.settings.get("reduced_motion", false)): return
	# Only the signed-copy choice leaves the original on this table.
	if host.story_state.get_flag("vargan_ledger_left_copied", false) == true:
		towards = host.zone_root.find_child("LedgerCopiedSeal*", true, false) as Node3D
	if not is_instance_valid(towards) or not towards.is_visible_in_tree():
		towards = held.marker(&"CupRim")
	elapsed = 0.0
	set_process(is_instance_valid(towards) and is_instance_valid(face))

func _process(delta: float) -> void:
	if not is_instance_valid(towards) or not is_instance_valid(delivery) or not delivery.active or not is_instance_valid(face):
		_release_look()
		return
	if not pending(host) or not is_instance_valid(held) or not face.conversation_active or not actor.is_visible_in_tree():
		retire()
		return
	var voice: Node = delivery.audio_source
	var line: Dictionary = voice.get_dialogue_delivery(false) if is_instance_valid(voice) else {}
	if line.get("paused", false) or line.get("pending", false): return
	elapsed += minf(delta, .1)
	if elapsed >= 1.75:
		_release_look()
		return
	if not delivery.speaking: return
	if last_point.is_finite():
		if face.attention_mode != "point" or not face.focus_point.is_equal_approx(last_point):
			_release_look()
			return
	elif face.attention_mode != "actor" or face.focus_target != host.player: return
	var eyes := actor.global_position + Vector3.UP * float(actor.get_meta("cast_eye_height", 1.55))
	var kael: Vector3 = host.player.global_position + Vector3.UP * float(host.player.get_meta("cast_eye_height", 1.55))
	var own := eyes.direction_to(towards.global_position)
	var other := eyes.direction_to(kael)
	if own.is_zero_approx() or other.is_zero_approx(): return
	var glance := .70 * smoothstep(.08, .48, elapsed) * (1.0 - smoothstep(.88, 1.75, elapsed))
	var point := eyes + other.slerp(own, glance) * maxf(.5, eyes.distance_to(kael))
	if face.set_focus_point(point): last_point = point

func _release_look() -> void:
	if last_point.is_finite() and is_instance_valid(face) and is_instance_valid(delivery) and delivery.active and face.attention_mode == "point" and face.focus_point.is_equal_approx(last_point):
		face.set_focus_target(delivery.listener)
	last_point = Vector3.INF
	towards = null
	set_process(false)

func retire() -> void:
	if is_queued_for_deletion(): return
	_release_look()
	if is_instance_valid(held): held.retire()
	held = null
	queue_free()

func _exit_tree() -> void:
	_release_look()
	if is_instance_valid(held): held.retire()
