extends RefCounted

const FINISH := "work_relief_finish"
const REREAD := "work_relief_return"
const LEDGER := "StoryWorldLayer/Interactions/greyfen_relief_board"
const Presence = preload("res://scripts/character_presence.gd")
const Director = preload("res://scripts/views/novel/cinematic_direction.gd")
const Cast = preload("res://scripts/story_cast_profile.gd")
const Text = preload("res://scripts/source_text.gd")
const VISITING_DISTANCE := 4.0

static func offer() -> Dictionary:
	return {"id": FINISH, "label": Text.text("interaction_scenes.work_relief_return.greeting", "The household shares have been delivered.")}

static func at_ledger(owner: Node, host: Node, content: Dictionary, id: String) -> void:
	var game: Node = host.coordinator if host is ZoneConstructionApi else host
	var ledger := game.zone_root.get_node_or_null(LEDGER) as Node3D if is_instance_valid(game.zone_root) else null
	var returning := id == FINISH
	if returning and is_instance_valid(ledger):
		var mira := _speaker(game)
		if is_instance_valid(mira) and mira.global_position.distance_to(ledger.global_position) <= VISITING_DISTANCE and not Presence.has_protected_owner(mira) and Presence.can_see(mira, game.player, VISITING_DISTANCE, true):
			_exchange(game, mira, content, true)
			return
	var pages: Array[Dictionary] = []
	var captions := PackedStringArray()
	var title := str(content.get("name", "The common kitchen"))
	for raw: Dictionary in content.get("pages", []):
		if returning and str(raw.get("beat", "")) != "greeting": continue
		var words := str(raw.get("text", "")).strip_edges()
		if words.is_empty(): continue
		# These are observations made at the ledger. A missing actor has no lines.
		captions.append(Text.localize(words))
		pages.append({"scene_id": id, "speaker": title, "speaker_id": "narrator", "text": words,
			"line_id": id + ".ledger_observation_" + str(pages.size()), "voice_take": ""})
	if pages.is_empty(): return
	if _show_objects(owner, game, ledger, returning, " ".join(captions), title): return
	game.get_tree().paused = true
	game.audio.set_game_paused(true)
	game.hud.show_dialogue({"name": title, "scene_id": id, "pages": pages, "actions": []})

static func speak_later(game: Node, selected: Node3D, content: Dictionary) -> void:
	if game.story_state.get_flag("relief_deliveries_completed", false) != true: return
	var mira := _speaker(game)
	if is_instance_valid(mira) and mira == selected:
		_exchange(game, mira, content, false)

static func _speaker(game: Node) -> Node3D:
	if str(game.current_zone_id) != "greyfen" or not is_instance_valid(game.zone_root) or not is_instance_valid(game.player): return null
	var mira := Cast.registered_actor(game.zone_root, "mira")
	if not is_instance_valid(mira) or mira.is_queued_for_deletion() or not mira.is_visible_in_tree(): return null
	if mira.get("interaction_id") != "mira" or mira.get("interaction_type") != "dialogue" or not mira.is_interaction_enabled(): return null
	if mira.process_mode == Node.PROCESS_MODE_DISABLED or mira.get_meta("bell_eater_evacuated", false) == true: return null
	var driver := mira.find_child("CharacterAnimationDriver", true, false)
	if driver == null or driver.dead or not driver.is_valid() or not driver.character_root.is_visible_in_tree(): return null
	if mira.global_position.distance_to(game.player.global_position) > VISITING_DISTANCE: return null
	return mira

static func _exchange(game: Node, mira: Node3D, content: Dictionary, at_table: bool) -> void:
	var pages: Array[Dictionary] = []
	for raw: Dictionary in content.get("pages", []):
		var page := raw.duplicate(true)
		if page.get("beat", "") == "greeting":
			# The baskets physically return only once, at the kitchen.
			if not at_table: continue
			page.speaker = content.get("name", "The common kitchen")
			page.speaker_id = "narrator"
			page.line_id = FINISH + ".returned_baskets"
			page.voice_take = ""
		elif page.get("speaker_id", "") == "mira":
			page.speaker_actor_id = mira.get_instance_id()
		pages.append(page)
	if pages.is_empty(): return
	var scene := content.duplicate()
	scene.pages = pages
	game._stage_dialogue_moment(mira)
	preload("res://scripts/story_performance.gd").begin(mira, game.player, scene, game.story_state)
	game.get_tree().paused = true
	game.audio.set_game_paused(true)
	game.hud.show_dialogue(game._prepare_dialogue_presence(scene))

static func _show_objects(owner: Node, game: Node, ledger: Node3D, returning: bool, caption: String, title: String) -> bool:
	if not is_instance_valid(ledger) or ledger.is_queued_for_deletion() or not ledger.is_visible_in_tree(): return false
	if not is_instance_valid(game.player) or ledger.global_position.distance_to(game.player.global_position) > VISITING_DISTANCE: return false
	var target := ledger.get_node_or_null("HouseholdLedger/OpenLeaves") as MeshInstance3D
	var id := "greyfen_household_ledger"
	var distance := 0.57
	if returning:
		if game.story_state.get_flag("relief_kitchen_reported", false) != true: return false
		var west := game.zone_root.get_node_or_null("HouseholdRelief/WestCarrier/FoldedLiner") as MeshInstance3D
		var east := game.zone_root.get_node_or_null("HouseholdRelief/EastCarrier/FoldedLiner") as MeshInstance3D
		if not _visible(west) or not _visible(east): return false
		if west.global_position.distance_to(ledger.global_position) > 0.8 or east.global_position.distance_to(ledger.global_position) > 0.8: return false
		target = east
		id = "greyfen_empty_relief_baskets"
		distance = 0.76
	if not _visible(target): return false
	var shot := {"subject": "site", "framing": "insert", "target_height": 0.045 if returning else 0.0,
		"axis": Vector3(0.12, 0, 1), "distance": distance, "seconds": Text.reading_seconds(caption) + 0.75,
		"caption": caption}
	return Director.look_at_landmark(owner, game, id, target, shot, title)

static func _visible(part: MeshInstance3D) -> bool:
	return is_instance_valid(part) and part.mesh != null and not part.is_queued_for_deletion() and part.is_visible_in_tree()
