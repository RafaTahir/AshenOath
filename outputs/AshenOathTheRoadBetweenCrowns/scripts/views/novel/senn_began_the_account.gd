extends Node

const Cast = preload("res://scripts/story_cast_profile.gd")
const Nick = preload("res://scripts/views/senn_shaving_nick.gd")
const Touch = preload("res://scripts/views/senn_touches_his_chin.gd")
const Frame = preload("res://scripts/views/dialogue_detail_frame.gd")
const Bowl = preload("res://scripts/views/novel/senns_washing_bowl.gd")
const TAG := preload("res://scripts/models/novel_dialogue_page.gd").SENN_ACCOUNT_TAG
const TOPIC := "senn_began_the_account"
const RUB := "senn.voluntary_account"
const DISH := "senn.washing_bowl"
const SHADE := &"senn_shaving_cast"
const FADING := &"senn_shaving_fade"

var host: Node
var captain: Node3D
var talk: Node
var gesture: Node
var chin: Marker3D
var chip: Marker3D
var settled := false

static func available(game: Node, person: Node3D) -> bool:
	return is_instance_valid(game) and game.current_zone_id == "bandit_road" and is_instance_valid(person) and Cast.registered_actor(game.zone_root, "captain_senn") == person and game.story_state.get_flag("senn_fate", "") == "testimony" and game.story_state.get_flag("senn_account_recovered", false) == true

static func bind_pages(game: Node, person: Node3D, content: Dictionary) -> void:
	if not available(game, person): return
	for page: Dictionary in content.get("pages", []):
		if page.get("speaker_id") != "senn" or page.get("beat") not in [RUB, DISH]: continue
		if page.get("scene_id") != "captain_senn" and page.get("topic_id") != TOPIC: continue
		page[TAG] = weakref(game)
		page["speaker_actor_id"] = person.get_instance_id()

static func for_page(page: Dictionary, person: Node3D, settings: Node):
	var reference := page[TAG] as WeakRef
	var game := reference.get_ref() as Node
	if not available(game, person): return null
	var delivery := person.get_node_or_null("StoryPerformance")
	if delivery == null or not delivery.active or delivery.listener != game.player: return null
	var visit := new()
	visit.host = game
	visit.captain = person
	visit.talk = delivery
	visit.process_mode = Node.PROCESS_MODE_ALWAYS
	if page.get("beat") == DISH:
		var table := game.zone_root.get_node_or_null(Bowl.TABLE) as CollisionShape3D
		if table != null: visit.chip = table.get_node_or_null("SennsWashingBowl/ChipInTheGlaze") as Marker3D
		if visit.chip == null or visit.chip.global_position.distance_squared_to(person.global_position) > 6.25:
			visit.free()
			return null
	else:
		visit.chin = Nick.marker(person)
		if visit.chin == null:
			visit.free()
			return null
		visit.gesture = Touch.begin(person, settings, visit.chin, Nick.index_pad(person))
	delivery.add_child(visit)
	page["dialogue_insert"] = Callable(visit, "compose")
	return visit

func _owned() -> bool:
	return available(host, captain) and captain.is_visible_in_tree() and is_instance_valid(talk) and talk.active and captain.get_meta("cast_dialogue_owner", 0) == talk.get_instance_id()

func _process(_delta: float) -> void:
	if not _owned():
		retire()
		return
	if settled or not is_instance_valid(gesture) or not gesture.at_contact(): return
	settled = true
	# The fresh colour belongs to the actor, across the cut back to Kael.
	# A hurried page advance before he reaches his chin leaves the skin alone.
	var old: Tween = captain.get_meta(FADING, null) as Tween if captain.has_meta(FADING) else null
	if old != null and old.is_valid(): old.kill()
	var from := float(captain.get_meta(SHADE, 0.0))
	var tint := captain.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	captain.set_meta(FADING, tint)
	var paint := _set_shade.bind(weakref(captain))
	tint.tween_method(paint, from, .88, .31)
	tint.tween_interval(11.0)
	tint.tween_method(paint, .88, 0.0, 6.0)

static func _set_shade(amount: float, reference: WeakRef) -> void:
	var person := reference.get_ref() as Node3D
	if is_instance_valid(person):
		Nick.set_fresh(person, amount)
		person.set_meta(SHADE, amount)

func compose(camera: Node, person: Node3D) -> Dictionary:
	if person != captain or not _owned(): return {}
	var clearance := {}
	clearance[host.player] = .23
	if is_instance_valid(chip):
		var bowl := chip.get_parent() as MeshInstance3D
		var centre := bowl.to_global(Vector3(0.0,.045,0.0))
		var from := (captain.global_position-centre).slide(Vector3.UP).normalized()
		return Frame.compose(host, camera, centre.lerp(chip.global_position,.23), (from+Vector3.UP*.96).normalized(), Vector2(.154,.10), .48, "senn_washbowl", clearance)
	if not is_instance_valid(chin): return {}
	var outward := chin.global_basis.z.normalized()
	var eyes: Marker3D = preload("res://scripts/views/senn_tower_eyes.gd").marker(captain)
	var focus := chin.global_position + Vector3.UP*.032
	if is_instance_valid(eyes): focus = chin.global_position.lerp(eyes.global_position,.35)
	return Frame.compose(host, camera, focus, (outward+Vector3.UP*.13).normalized(),
		Vector2(.14,.105), .54, "senn_nick_%d" % captain.get_instance_id(), clearance)

func _release_touch() -> void:
	if is_instance_valid(gesture): gesture.retire()
	gesture = null
	if is_instance_valid(chin) and is_instance_valid(captain): Nick.rest(captain)
	chin = null

func retire() -> void:
	if is_queued_for_deletion(): return
	_release_touch()
	set_process(false)
	queue_free()

func _exit_tree() -> void:
	_release_touch()
