extends RefCounted

const StoryPerformance = preload("res://scripts/story_performance.gd")
const PLAYER_SPEAKERS := ["player", "kael", "player_kael", "player_human"]

const LOCAL_NAMES := {"anwen":"sister_anwen", "senn":"captain_senn", "tor":"blacksmith_tor", "elna":"widow_elna", "edric":"edric_campaign", "record_keeper_vale":"vargan_record_keeper", "vale":"vargan_record_keeper", "guard":"vargan_steward", "merrow":"vargan_steward"}

const YARD_BUCKLE := "res://scripts/views/novel/neras_yard_buckle.gd"
const NESSA_CUP := "res://scripts/views/novel/nessas_cold_cup.gd"
const ROOK_SIGN := "res://scripts/views/novel/rook_carters_sign.gd"
const ROOK_WOODS := "res://scripts/views/novel/rook_looks_to_wychwood.gd"
const ROOK_LEDGER := "res://scripts/views/novel/rook_reaches_for_brams_ledger.gd"
const ANWEN_REPORT := "res://scripts/views/novel/anwen_hears_the_report.gd"
const ANWEN_FREIGHT := "res://scripts/views/novel/anwen_shows_the_freight_bill.gd"
const ELNA_EYELINE := "res://scripts/views/novel/elna_meets_kaels_eyes.gd"
const NERA_LINE := "res://scripts/views/novel/nera_steadies_her_line.gd"
const NERA_RECOGNITION := "res://scripts/views/novel/nera_recognizes_kael.gd"
const SENN_ACCOUNT := "res://scripts/views/novel/senn_began_the_account.gd"
const SENN_WATCH := "res://scripts/views/novel/senn_at_the_west_post.gd"
const EDRIC_ADMISSION := "res://scripts/views/novel/edrics_admission.gd"
const HALVERN_YARD := "res://scripts/views/novel/halvern_remembers_the_yard.gd"
const MERROW_WARRANT := "res://scripts/views/novel/merrow_at_the_warrant.gd"
const HART_ROAD := "res://scripts/views/novel/hart_on_the_road.gd"
const TOR_WIRE_LESSON := "res://scripts/views/novel/tor_at_the_wire.gd"

# These pages belong to specific conversations. Retain their scripts after
# first use, including any bound insert callbacks owned by a dialogue page.
var _page_scripts: Dictionary[String, Script] = {}

func performance(path: String) -> Script:
	if not _page_scripts.has(path):
		_page_scripts[path] = load(path) as Script
	return _page_scripts[path]

func before_focus(host: Node, actor: Node3D, speaker_id: String, page: Dictionary) -> void:
	if page.get("topic_id") == "anwen_orens_other_name":
		performance("res://scripts/views/novel/anwen_remembers_trouble.gd").on_page(host, actor, page)
	if page.has("north_road_provisions"):
		performance("res://scripts/views/novel/rook_hands_over_the_coil.gd").show_page(host, actor, page)
	if page.get("topic_id") == "rook_orens_wagon_sign":
		performance("res://scripts/views/novel/rook_remembers_orens_wagon_sign.gd").show_page(host, actor, page)
	if speaker_id == "mira" and str(page.get("text_id","")).begins_with("visit:two_root_beds:1:line:"):
		performance("res://scripts/views/novel/mira_shows_the_upper_bed_roots.gd").show_page(host, actor, page)

func after_focus(host: Node, actor: Node3D, page: Dictionary) -> void:
	if page.get("domestic_memory") == "harl_warmed_her_shoes":
		performance("res://scripts/views/novel/elna_remembers_the_hearth.gd").show_greeting(host, actor, page)

func bind_topic(host: Node, actor: Node3D, topic_id: String, topic: Dictionary) -> void:
	if topic_id=="nessa_oven_sleeve":
		performance("res://scripts/views/novel/nessa_at_the_oven.gd").bind_pages(topic,host)
	if topic_id == "rook_repaired_boots":
		performance("res://scripts/views/novel/rook_at_the_cart.gd").bind_pages(topic, host)
	elif topic_id == "rook_carters_sign":
		performance(ROOK_SIGN).bind_pages(topic, host)
		performance("res://scripts/views/novel/rook_hands_over_the_coil.gd").bind_topic(host, actor, topic)
	elif topic_id == "rook_brams_ledger":
		performance(ROOK_LEDGER).bind_pages(topic, host)
		performance("res://scripts/views/novel/brams_purse_at_the_shrine.gd").bind_pages(topic, host)
	elif topic_id == "toma_about_the_fold":
		preload("res://scripts/views/novel/toma_at_the_latch.gd").bind_pages(topic, host)
	elif topic_id == "anwen_caught_thread":
		preload("res://scripts/views/anwen_working_hands.gd").bind_pages(topic, host)
	elif topic_id == "merrow_told_rook":
		performance(MERROW_WARRANT).bind_memory(host, actor, topic)
	elif topic_id == "hart_still_hears":
		performance(HART_ROAD).bind_conversation(host, actor, topic)
	elif topic_id == "senn_began_the_account":
		performance(SENN_ACCOUNT).bind_pages(host, actor, topic)
	elif topic_id == "tor_two_turns":
		performance(TOR_WIRE_LESSON).bind_topic(host, actor, topic)
	elif topic_id == "halvern_preserved_words":
		performance(HALVERN_YARD).bind_memory(host, actor, topic)

static func visible_actor(page: Dictionary) -> Node3D:
	var speaker_id := str(page.get("speaker_id", "")).to_lower()
	if speaker_id in PLAYER_SPEAKERS or speaker_id in ["narrator", ""]:
		return null
	var instance_id := int(page.get("speaker_actor_id", 0))
	var actor := instance_from_id(instance_id) as Node3D if instance_id > 0 else null
	if not is_instance_valid(actor) or actor.is_queued_for_deletion() or not actor.is_visible_in_tree():
		return null
	return actor

static func present(player: Node3D, focus: Node3D, partner: Node3D, supporting: Array[WeakRef], page: Dictionary, audio: Node) -> void:
	var speaker_id := str(page.get("speaker_id", "")).to_lower()
	var speaker := visible_actor(page)
	if speaker_id in PLAYER_SPEAKERS:
		speaker = player
	elif speaker == null and is_instance_valid(focus) and speaker_id not in ["narrator", ""]:
		var performance := focus.get_node_or_null("StoryPerformance")
		if performance != null and performance.owns_speaker_identity(speaker_id):
			speaker = focus
	var participants: Array[Node3D] = [player, focus]
	for ref: WeakRef in supporting:
		var actor := ref.get_ref() as Node3D
		if is_instance_valid(actor) and actor not in participants:
			participants.append(actor)
	for participant: Node3D in participants:
		if not is_instance_valid(participant):
			continue
		var eyeline := partner if participant == player else player
		if is_instance_valid(speaker) and speaker != participant:
			eyeline = speaker
		StoryPerformance.page(participant, page, audio, speaker, eyeline, participant == player or participant == partner)

static func supported_step(player: Node3D, candidate: Vector3) -> Variant:
	var world := player.get_world_3d()
	if world == null:
		return null
	var excluded: Array[RID] = []
	if player is CollisionObject3D:
		excluded.append(player.get_rid())
	var hit := SpatialSurfaceContract.support_hit(world.direct_space_state,
		candidate + Vector3.UP * 0.75, candidate - Vector3.UP * 1.5, excluded)
	if hit.is_empty() or absf(float(hit.position.y) - player.global_position.y) > 0.35:
		return null
	return Vector3(candidate.x, float(hit.position.y) + 0.002, candidate.z)

## A page can supply a staged actor explicitly. Other pages share the lookup
## for this conversation, including an absent speaker's recorded account.
static func resolve_actor(root: Node3D, player: Node3D, page: Dictionary, id: String, known: Dictionary) -> Node3D:
	if not is_instance_valid(root):
		return null
	var supplied_id := int(page.get("speaker_actor_id", 0))
	var candidate := instance_from_id(supplied_id) as Node3D if supplied_id > 0 else null
	var supplied := is_instance_valid(candidate) and root.is_ancestor_of(candidate)
	if not supplied:
		if known.has(id):
			return known[id]
		candidate = root.find_child(str(LOCAL_NAMES.get(id, id)), true, false) as Node3D
		if candidate == null and id == "edric":
			candidate = root.find_child("edric_castle", true, false) as Node3D
		if candidate == null:
			var witness := str({"mira":"witness_-7", "rook":"witness_-3", "anwen":"witness_3"}.get(id, ""))
			if not witness.is_empty():
				candidate = root.find_child(witness, true, false) as Node3D
	if is_instance_valid(candidate):
		if candidate.is_queued_for_deletion() or not candidate.is_visible_in_tree() or (is_instance_valid(player) and candidate.global_position.distance_squared_to(player.global_position) > 144.0):
			candidate = null
		else:
			var driver := candidate.find_child("CharacterAnimationDriver", true, false)
			if driver != null and driver.dead: candidate = null
	if not supplied:
		known[id] = candidate
	return candidate
