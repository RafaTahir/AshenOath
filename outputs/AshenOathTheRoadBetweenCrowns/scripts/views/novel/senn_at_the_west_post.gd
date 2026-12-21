extends Node

const Cast = preload("res://scripts/story_cast_profile.gd")
const Eyes = preload("res://scripts/views/senn_tower_eyes.gd")
const Rod = preload("res://scripts/views/novel/senns_command_rod.gd")
const Post = preload("res://scripts/views/novel/west_post_ring.gd")
const DetailFrame = preload("res://scripts/views/dialogue_detail_frame.gd")
const TAG := preload("res://scripts/models/novel_dialogue_page.gd").SENN_WATCH_TAG
const WATCH := "senn.bound_watch"
const COMMAND := "senn.old_command"
const RETREAT := "senn.closed_retreat"

var game: Node
var actor: Node3D
var player: Node3D
var talk: Node
var face: Node
var eyes: Marker3D
var held: Node
var beat := ""
var elapsed := 0.0
var reduced := false
var owns_gaze := false
var last_target := Vector3.ZERO

static func _unresolved(host: Node) -> bool:
	return host.current_zone_id == "bandit_road" and host.quests.is_active(Post.QUEST) \
		and not host.quests.is_objective_done(Post.QUEST, "senn_choice") \
		and str(host.story_state.get_flag("senn_fate", "")) in ["", "unresolved"]

static func bind_pages(host: Node, captain: Node3D, content: Dictionary) -> void:
	if not _unresolved(host) or Cast.registered_actor(host.zone_root, "captain_senn") != captain: return
	for page: Dictionary in content.get("pages", []):
		if page.get("scene_id") != "captain_senn" or page.get("beat") not in [WATCH, COMMAND, RETREAT]: continue
		page[TAG] = {"actor":weakref(captain), "host":weakref(host)}
		if page.get("speaker_id") == "senn": page["speaker_actor_id"] = captain.get_instance_id()

static func for_page(page: Dictionary, captain: Node3D, listener: Node3D, settings: Node, prior):
	page.erase("dialogue_insert")
	var binding: Dictionary = page[TAG]
	var host := binding.host.get_ref() as Node
	if host == null or captain != binding.actor.get_ref() or not _unresolved(host):
		if is_instance_valid(prior): prior.retire()
		return null
	if is_instance_valid(prior) and (prior.actor != captain or not prior._owned()):
		prior.retire()
		prior = null
	var visit = prior
	if visit == null:
		var delivery := captain.get_node_or_null("StoryPerformance")
		if delivery == null or not delivery.active or delivery.listener != listener or not is_instance_valid(delivery.face): return null
		var pupils := Eyes.marker(captain)
		if pupils == null: return null
		visit = new()
		visit.name = "SennHearsTheWestWatch"
		visit.game = host
		visit.actor = captain
		visit.player = listener
		visit.talk = delivery
		visit.face = delivery.face
		visit.eyes = pupils
		visit.reduced = is_instance_valid(settings) and bool(settings.settings.get("reduced_motion", false))
		visit.process_mode = Node.PROCESS_MODE_ALWAYS
		delivery.add_child(visit)
		if not Post.relieved(host.quests): visit.held = Rod.hold(captain)
	visit._release_gaze()
	visit.beat = str(page.beat)
	visit.elapsed = 0.0
	visit.set_process(true)
	page["dialogue_insert"] = Callable(visit, "compose")
	return visit

func _owned() -> bool:
	return is_instance_valid(game) and is_instance_valid(actor) and actor.is_visible_in_tree() \
		and is_instance_valid(talk) and talk.active and talk.actor == actor and talk.listener == player \
		and actor.get_meta("cast_dialogue_owner", 0) == talk.get_instance_id() and is_instance_valid(talk.driver) \
		and not talk.driver.dead and talk.driver.story_dialogue_active and is_instance_valid(face) \
		and face.conversation_active and not face.terminal_dead

func _ring() -> Node3D:
	if is_instance_valid(held):
		var wire: Node3D = held.marker("FailedWire")
		if wire != null and wire.is_visible_in_tree(): return wire
	var stool: Node = game.zone_root.get_node_or_null(Post.POST)
	return stool.find_child("LooseRing", true, false) as Node3D if is_instance_valid(stool) and stool.is_visible_in_tree() else null

func _process(delta: float) -> void:
	if not _owned() or not _unresolved(game):
		retire()
		return
	if reduced or beat != COMMAND: return
	var audio: Node = talk.audio_source
	var delivery: Dictionary = audio.get_dialogue_delivery(false) if is_instance_valid(audio) else {}
	if delivery.get("paused", false) or delivery.get("pending", false): return
	elapsed += minf(delta, .10)
	if elapsed >= 2.0:
		_release_gaze()
		set_process(false)
		return
	if not talk.speaking or (owns_gaze and not _holds_gaze()): return
	if not owns_gaze and (face.attention_mode != "actor" or face.focus_target != player): return
	var metal := _ring()
	if metal == null or not metal.is_visible_in_tree(): return
	var partner := player.global_position + Vector3.UP * float(player.get_meta("cast_eye_height", 1.55))
	var origin := eyes.global_position
	var towards := origin.direction_to(partner)
	var glance := origin.direction_to(metal.global_position)
	if towards.is_zero_approx() or glance.is_zero_approx(): return
	var weight := smoothstep(.08, .48, elapsed) * (1.0 - smoothstep(1.02, 2.0, elapsed))
	last_target = origin + towards.slerp(glance, weight) * maxf(.65, origin.distance_to(partner))
	owns_gaze = face.set_focus_point(last_target)

func compose(camera: Node, speaker: Node3D) -> Dictionary:
	if speaker != actor or not _owned() or not is_instance_valid(eyes): return {}
	var outward: Vector3 = talk.driver.get_visible_forward().slide(Vector3.UP).normalized()
	var focus := eyes.global_position - Vector3.UP * .043
	var bounds := Vector2(.18, .151)
	var distance := .82
	var id := "senn_at_the_west_post"
	var avoid := {}
	avoid[player] = .27
	if beat == COMMAND and is_instance_valid(held):
		var ring: Node3D = held.marker("SecondRing")
		var wire: Node3D = held.marker("FailedWire")
		if ring != null and wire != null and wire.is_visible_in_tree():
			focus = wire.global_position.lerp(ring.global_position, .45)
			var outside := (focus - actor.global_position).slide(Vector3.UP).normalized()
			outward = (outside + outward * .75 + Vector3.UP * .26).normalized()
			bounds = Vector2(.15, .080)
			distance = .47
			avoid[actor] = .135
			id = "senn_two_rings"
	return DetailFrame.compose(game, camera, focus, outward, bounds, distance, "%s_%d" % [id, actor.get_instance_id()], avoid)

func _holds_gaze() -> bool:
	return is_instance_valid(face) and face.attention_mode == "point" and face.focus_point.is_equal_approx(last_target)

func _release_gaze() -> void:
	if owns_gaze and _holds_gaze() and _owned(): face.set_focus_target(player)
	owns_gaze = false

func _release_rod() -> void:
	if is_instance_valid(held): held.retire()
	held = null

func retire() -> void:
	if is_queued_for_deletion(): return
	_release_gaze()
	_release_rod()
	set_process(false)
	queue_free()

func _exit_tree() -> void:
	_release_gaze()
	_release_rod()
