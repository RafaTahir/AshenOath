extends Node

const TorWire = preload("res://scripts/views/tor_weighs_the_wire.gd")
const KaelHand = preload("res://scripts/views/kael_draws_the_wire.gd")
const Cast = preload("res://scripts/views/novel/field_cast.gd")
const Frame = preload("res://scripts/views/dialogue_detail_frame.gd")
const TAG := preload("res://scripts/models/novel_dialogue_page.gd").TOR_WIRE_LESSON_TAG
const TOPIC := "tor_two_turns"
const EVIDENCE := "novel:two_pass"

var game: Node
var smith: Node3D
var conversation: Node
var wire: Node
var hand: Node
var legacy: Node3D
var free_end: Marker3D
var beat := ""
var elapsed := 0.0
var pull := 0.0
var reach := 0.0
var start_pull := 0.0
var start_reach := 0.0
var composed_pull := false
var reduced := false

static func _at_anvil(host: Node, person: Node3D) -> bool:
	return is_instance_valid(host) and host.current_zone_id == "greyfen" and is_instance_valid(person) and person.is_visible_in_tree() and Cast.resident(host.zone_root, "blacksmith_tor") == person

static func bind_first(host: Node, person: Node3D, page: Dictionary) -> void:
	if not _at_anvil(host, person) or page.get("speaker_id") != "blacksmith_tor": return
	page[TAG] = weakref(host)
	page["wire_beat"] = "lesson"

static func bind_topic(host: Node, person: Node3D, topic: Dictionary) -> void:
	if not _at_anvil(host, person) or not host.story_state.has_evidence(EVIDENCE): return
	for page: Dictionary in topic.get("pages", []):
		var moment := str(page.get("beat", ""))
		if page.get("topic_id") != TOPIC or moment not in ["hold", "draw", "ease"]: continue
		page[TAG] = weakref(host)
		page["wire_beat"] = moment
		if page.get("speaker_id") == "blacksmith_tor": page["speaker_actor_id"] = person.get_instance_id()

static func for_page(page: Dictionary, person: Node3D, settings: Node, previous):
	var source := page[TAG] as WeakRef
	var host := source.get_ref() as Node
	if not _at_anvil(host, person):
		if is_instance_valid(previous): previous.retire()
		return null
	var talk := person.get_node_or_null("StoryPerformance")
	if not is_instance_valid(talk) or not talk.active or talk.listener != host.player:
		if is_instance_valid(previous): previous.retire()
		return null
	var visit = previous
	if is_instance_valid(visit) and (visit.smith != person or not visit._owns_wire()):
		visit.retire()
		visit = null
	if not is_instance_valid(visit):
		var physical: Node = TorWire.begin(person, settings)
		if not is_instance_valid(physical): return null
		visit = new()
		visit.game = host
		visit.smith = person
		visit.conversation = talk
		visit.wire = physical
		visit.free_end = physical.marker(&"FreeEnd")
		visit.process_mode = Node.PROCESS_MODE_ALWAYS
		talk.add_child(visit)
		visit.legacy = person.find_child("CartWitnessKeepsake", true, false) as Node3D
		if is_instance_valid(visit.legacy): visit.legacy.hide()
	visit.beat = str(page.wire_beat)
	visit.reduced = is_instance_valid(settings) and bool(settings.settings.get("reduced_motion", false))
	visit.start_pull = visit.pull
	visit.start_reach = visit.reach
	visit.elapsed = 0.0
	visit.composed_pull = false
	if visit.beat in ["draw", "lesson"] and not is_instance_valid(visit.hand) and is_instance_valid(visit.free_end):
		visit.hand = KaelHand.begin(host.player, settings, visit.free_end)
	if visit.reduced:
		match visit.beat:
			"lesson", "draw": visit._pose(1.0, 1.0)
			_: visit._pose(0.0, 0.0)
	visit.set_process(true)
	page["dialogue_insert"] = Callable(visit, "compose")
	return visit

func _owns_wire() -> bool:
	return is_instance_valid(wire) and not wire.is_queued_for_deletion() and is_instance_valid(smith) and smith.is_visible_in_tree() and is_instance_valid(conversation) and conversation.active and conversation.listener == game.player

func _process(delta: float) -> void:
	if not _owns_wire():
		retire()
		return
	if reduced: return
	var voice: Node = conversation.audio_source
	var delivery: Dictionary = voice.get_dialogue_delivery(false) if is_instance_valid(voice) else {}
	if delivery.get("pending", false) or delivery.get("paused", false): return
	elapsed += minf(delta, .1)
	match beat:
		"lesson":
			_pose(smoothstep(.16, .92, elapsed), smoothstep(.84, 1.65, elapsed))
		"draw":
			_pose(lerpf(start_reach, 1.0, smoothstep(0.0, .48, elapsed)), lerpf(start_pull, 1.0, smoothstep(.22, .88, elapsed)))
		"ease":
			_pose(lerpf(start_reach, 0.0, smoothstep(.35, 1.05, elapsed)), lerpf(start_pull, 0.0, smoothstep(.04, .56, elapsed)))
		_:
			_pose(0.0, 0.0)
	if not composed_pull and beat in ["lesson", "draw"] and pull > .88 and is_instance_valid(hand) and hand.at_contact():
		composed_pull = true
		if is_instance_valid(game.camera_rig):
			game.camera_rig.frame_dialogue_insert(smith, Callable(self, "compose"))

func _pose(amount_reached: float, tension: float) -> void:
	reach = amount_reached
	pull = tension
	wire.set_pull(pull)
	if is_instance_valid(hand) and not hand.is_queued_for_deletion():
		hand.set_reach(reach)
		hand.set_pull(pull)

func compose(camera: Node, person: Node3D) -> Dictionary:
	if person != smith or not _owns_wire(): return {}
	var first: Marker3D = wire.marker(&"FirstTurn")
	var second: Marker3D = wire.marker(&"SecondTurn")
	if not is_instance_valid(first) or not is_instance_valid(second): return {}
	var focus := first.global_position.lerp(second.global_position, .52)
	var half_size := Vector2(.075, .054)
	var touching: bool = is_instance_valid(hand) and hand.at_contact() and is_instance_valid(free_end)
	if touching:
		var tip := free_end.global_position
		var span := tip.distance_to(focus)
		focus = focus.lerp(tip, .45)
		half_size += Vector2.ONE * span * .50
	var outward := (game.player.global_position as Vector3) - smith.global_position
	outward = outward.slide(Vector3.UP).normalized()
	if outward.is_zero_approx(): return {}
	var view := (outward + outward.cross(Vector3.UP) * .64 + Vector3.UP * .54).normalized()
	var clearance := {}
	clearance[game.player] = .22
	return Frame.compose(game, camera, focus, view, half_size, .29,
		"tor_wire_%d_%s" % [smith.get_instance_id(), "fingers" if touching else "turns"], clearance)

func retire() -> void:
	if is_queued_for_deletion(): return
	set_process(false)
	_release()
	queue_free()

func _release() -> void:
	if is_instance_valid(hand): hand.retire()
	hand = null
	if is_instance_valid(wire): wire.release()
	wire = null
	if is_instance_valid(legacy) and not legacy.is_queued_for_deletion(): legacy.show()
	legacy = null

func _exit_tree() -> void:
	_release()
