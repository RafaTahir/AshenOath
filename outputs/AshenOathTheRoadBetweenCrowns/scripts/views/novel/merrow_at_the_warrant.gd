extends Node

const Office = preload("res://scripts/core/novel/vargan_steward_visit.gd")
const Key = preload("res://scripts/views/merrows_worn_key.gd")
const Frame = preload("res://scripts/views/dialogue_detail_frame.gd")
const TAG := preload("res://scripts/models/novel_dialogue_page.gd").MERROW_WARRANT_TAG
const TOPIC := "merrow_told_rook"

var host: Node
var steward: Node3D
var delivery: Node
var edge: Marker3D
var ring: Marker3D
var fingers: Node

static func local(host_: Node, person: Node3D) -> bool:
	return is_instance_valid(host_) and host_.current_zone_id in [Office.APPROACH, Office.COURT] and is_instance_valid(person) and Office.local_speaker(host_.zone_root) == person

static func bind_page(host_: Node, person: Node3D, page: Dictionary) -> void:
	if not local(host_, person): return
	page[TAG] = weakref(host_)
	page["speaker_actor_id"] = person.get_instance_id()

static func bind_memory(host_: Node, person: Node3D, scene: Dictionary) -> void:
	if not local(host_,person) or not host_.story_state.has_evidence("novel:warrant_counterpart"): return
	for page: Dictionary in scene.get("pages", []):
		if page.get("topic_id") == TOPIC and page.get("beat") == "merrow.expected_seizure":
			bind_page(host_, person, page)

static func for_page(page: Dictionary, person: Node3D, settings: Node):
	var reference := page[TAG] as WeakRef
	var game := reference.get_ref() as Node
	if not local(game, person): return null
	var talk := person.get_node_or_null("StoryPerformance")
	if talk == null or not talk.active or talk.listener != game.player: return null
	Key.attach(person)
	var worn: Marker3D = Key.marker(person, &"KeyEdge")
	var iron: Marker3D = Key.marker(person, &"Ring")
	if worn == null or iron == null:
		Key.rest(person)
		return null
	var visit := new()
	visit.host = game
	visit.steward = person
	visit.delivery = talk
	visit.edge = worn
	visit.ring = iron
	visit.fingers = Key.begin(person, settings)
	visit.process_mode = Node.PROCESS_MODE_ALWAYS
	talk.add_child(visit)
	page["dialogue_insert"] = Callable(visit, "compose")
	return visit

func compose(camera: Node, person: Node3D) -> Dictionary:
	if person != steward or not local(host, person) or not is_instance_valid(delivery) or not delivery.active or not is_instance_valid(edge) or not is_instance_valid(ring): return {}
	var at := ring.global_position.lerp(edge.global_position, .60)
	var from := (at - person.global_position).slide(Vector3.UP).normalized()
	if from.is_zero_approx(): return {}
	var forward: Vector3 = delivery.driver.get_visible_forward() if is_instance_valid(delivery.driver) else Vector3.ZERO
	var view := (from + forward.slide(Vector3.UP)*.48 + Vector3.UP*.29).normalized()
	var avoid := {}
	avoid[host.player] = .22
	var span := edge.global_position.distance_to(ring.global_position)
	return Frame.compose(host, camera, at, view, Vector2(.081+span*.35,.065+span*.46),
		.35, "merrows_worn_key_%d" % person.get_instance_id(), avoid)

func _free_hand() -> void:
	if is_instance_valid(fingers): fingers.retire()
	fingers = null
	if is_instance_valid(steward): Key.rest(steward)
	steward = null

func retire() -> void:
	if is_queued_for_deletion(): return
	_free_hand()
	queue_free()

func _exit_tree() -> void:
	_free_hand()
