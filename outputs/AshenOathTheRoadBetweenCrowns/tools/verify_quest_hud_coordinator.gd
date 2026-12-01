extends SceneTree

const Coordinator = preload("res://scripts/quest_hud_coordinator.gd")
const Interactable = preload("res://scripts/interactable.gd")

class PresentationFixture extends Node:
	var view := {"zone_id":"greyfen", "zone_name":"Greyfen", "destination_zone":"greyfen", "target_ids":["sister_anwen"], "pinpoint":true, "quest_id": "main_road_of_crows", "objective_id": "speak_anwen", "tracker_text": "Speak with Sister Anwen", "next_action": "Speak with Sister Anwen", "contextual_text": "Speak with Sister Anwen", "compass_text": "Greyfen"}
	func get_objective_view_model() -> Dictionary:
		return view

class HudFixture extends Node:
	var tracker_label := Label.new()
	var compass := ""
	var guidance := ""
	func _ready() -> void:
		add_child(tracker_label)
	func set_tracker(text: String) -> void:
		tracker_label.text = text
	func set_compass(text: String) -> void:
		compass = text
	func set_guidance_hint(text: String, _seconds: float) -> void:
		guidance = text

class AtlasJourney extends Node:
	var game_started := true
	var current_zone_id := "greyfen"
	var player := Node3D.new()
	var seamless_world: Node
	var interaction_area_cache: Array = []
	var zone_root: Node3D
	var quest_hud_coordinator := Coordinator.new()
	var quest_presentation := preload("res://scripts/quest_presentation_state.gd").new()
	var quests := preload("res://scripts/quest_manager.gd").new()
	var story_state := preload("res://scripts/story_state.gd").new()
	var inventory := preload("res://scripts/inventory_manager.gd").new()
	var hud := preload("res://scripts/hud.gd").new()

	func open_atlas() -> Control:
		hud.show_inventory(inventory, quests, story_state, null, "atlas")
		return hud._world_atlas

var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var fixture := Node3D.new()
	root.add_child(fixture)
	var presentation := PresentationFixture.new()
	var hud := HudFixture.new()
	var player := Node3D.new()
	var anwen := Interactable.new()
	fixture.add_child(presentation)
	fixture.add_child(hud)
	fixture.add_child(player)
	fixture.add_child(anwen)
	anwen.setup("sister_anwen", "dialogue", "Speak")
	anwen.position = Vector3(3, 0, 0)
	var coordinator := Coordinator.new()
	coordinator.configure(presentation, null)
	coordinator.refresh_tracker(hud, Callable())
	coordinator.show_guidance(hud, 5.0)
	_check(hud.tracker_label.text == "Speak with Sister Anwen" and hud.guidance == "", "Tracker/guidance duplication changed")
	coordinator.update_compass(hud, player, "greyfen", [anwen], "Greyfen")
	_check(hud.compass == "Greyfen | 3m" and coordinator.build_navigation_model(player, "greyfen", [anwen]).action == "Speak with Sister Anwen", "Anwen's initial objective distance/action changed")
	_check(not coordinator.needs_refresh(player, "greyfen"), "Idle compass cache was not reused")
	player.position.x = 0.26
	_check(coordinator.needs_refresh(player, "greyfen"), "Quarter-metre movement did not invalidate the cache")
	player.position.x = 0.0
	presentation.view["next_action"] = "Follow the crows"
	_check(coordinator.needs_refresh(player, "greyfen"), "Quest change did not invalidate the cache")
	coordinator.refresh_tracker(hud, func() -> String: return "Refreshed beat")
	_check(hud.tracker_label.text == "Refreshed beat" and coordinator.dirty, "Beat refresh or invalidation was lost")
	coordinator.update_compass(hud, player, "greyfen", [anwen], "Greyfen")
	_check(coordinator.needs_refresh(player, "wychwood"), "Zone change did not invalidate the cache")
	anwen.free()
	coordinator.update_compass(hud, player, "greyfen", [anwen], "Greyfen")
	_check(hud.compass == "Greyfen", "Retired target retained a distance or stale reference")
	coordinator.show_guidance(hud, 4.0)
	_check(hud.guidance == "Speak with Sister Anwen", "Contextual guidance was lost when absent from tracker")
	await _verify_journal_atlas(fixture)
	coordinator = null
	fixture.queue_free()
	await process_frame
	await process_frame
	print("QUEST HUD COORDINATOR: %s (tracker, guidance, distance, idle reuse, movement/quest/zone invalidation, retired target, tracked Atlas routes and responsive map)" % ("PASS" if failures.is_empty() else "FAIL"))
	quit(0 if failures.is_empty() else 1)

func _verify_journal_atlas(fixture: Node) -> void:
	var game := AtlasJourney.new()
	fixture.add_child(game)
	game.zone_root = fixture as Node3D
	for node: Node in [game.player, game.quest_presentation, game.quests, game.story_state, game.inventory, game.hud]:
		game.add_child(node)
	game.quests.load_quests("res://data/quests.json")
	game.quest_presentation.setup(game.quests, null, game.story_state)
	game.quest_hud_coordinator.configure(game.quest_presentation, game.quests, game.story_state)
	game.hud.set_runtime_services(game, null)
	var atlas := game.open_atlas()
	var summary := atlas.get("guidance") as Label
	_check(summary != null, "The Journal Road Atlas provides a tracked-road label")
	if summary == null: return
	_check(not summary.is_visible_in_tree(), "The Atlas has no tracked-road label while freely exploring")
	var notice: Label = game.hud.inventory_notice_label
	_check(not notice.is_visible_in_tree(), "The Atlas reserves no space for an empty operation notice")
	game.hud.post_notice("Journey saved.", "save", 3.0)
	_check(notice.is_visible_in_tree() and notice.text == "Journey saved.", "An operation notice appears while the player reads the Atlas")
	game.hud._advance_notices(3.1)
	_check(not notice.is_visible_in_tree() and notice.text.is_empty(), "An expired Atlas notice releases its space")

	_check(game.quests.start_quest("main_road_of_crows") and game.quests.complete_objective("main_road_of_crows", "speak_anwen"), "Anwen entrusted the Wychwood investigation")
	game.quest_presentation.set_zone("greyfen")
	atlas = game.open_atlas()
	summary = atlas.get("guidance")
	var travel := game.quest_hud_coordinator.build_navigation_model(game.player, "greyfen", [])
	_check(atlas.chart.buttons["wychwood"].tooltip_text.contains("Next on your route"), "The diagram marks the open road toward Wychwood")
	_check(travel.get("next_zone") == "wychwood" and travel.get("landmark") == "The twin warning frames", "The open route resolves the actual Wychwood exit and landmark")
	_check(summary.is_visible_in_tree() and summary.text.contains(travel.quest_title) and summary.text.contains(travel.route_hint) and summary.text.contains("The twin warning frames") and summary.text.to_lower().count("north road") == 1, "The opened journal names the tracked promise, its north road once, and its landmark")
	await _verify_atlas_size(game, atlas, Vector2i(844, 390), 1.5, "touch")
	await _verify_atlas_size(game, atlas, Vector2i(667, 375), 1.5, "touch")
	await _verify_atlas_size(game, atlas, Vector2i(1280, 720), 1.0, "keyboard")
	atlas.chart.buttons["vargan_court"].pressed.emit()
	_check(summary.text.contains("The twin warning frames") and atlas.detail.text.contains("Vargan"), "Browsing another destination preserves the tracked guidance")

	game.current_zone_id = "wychwood"
	game.quest_presentation.set_zone(game.current_zone_id)
	atlas = game.open_atlas()
	summary = atlas.get("guidance")
	var search := game.quest_hud_coordinator.build_navigation_model(game.player, game.current_zone_id, [])
	for place: Button in atlas.chart.buttons.values():
		_check(not place.tooltip_text.contains("Next on your route"), "A local investigation marks no outward road")
	_check(search.get("next_zone", "") == "" and summary.text.contains(search.action) and summary.text.contains("broken cart") and not summary.text.contains("warning frames"), "Arriving replaces the road with local cart search")
	_check(not summary.text.contains("Sella") and not summary.text.contains("Vargan wire"), "The search keeps unearned cart clues out of the Atlas")

	for clue: String in ["bram", "sella", "oren"]:
		game.quests.complete_evidence("main_road_of_crows", clue)
	_check(game.quests.complete_objective("main_road_of_crows", "fight_ghoulkin"), "The recovered evidence is ready to report")
	atlas = game.open_atlas()
	summary = atlas.get("guidance")
	var home := game.quest_hud_coordinator.build_navigation_model(game.player, game.current_zone_id, [])
	_check(home.get("next_zone") == "greyfen" and home.route_hint.contains("south") and summary.text.contains(home.route_hint), "Reporting points back to Greyfen by its real entrance")

	_check(game.quests.start_quest("side_bitter_roots") and game.quest_presentation.set_tracked_quest("side_bitter_roots"), "The player chose a different active promise")
	atlas = game.open_atlas()
	summary = atlas.get("guidance")
	_check(summary.text.contains("root beds") and not summary.text.contains("broken cart"), "The journal reads a newly tracked quest before the next compass poll")
	game.hud.show_inventory(game.inventory, game.quests, game.story_state, null, "quest_record")
	_check(notice.is_visible_in_tree() and notice.text.is_empty(), "Leaving the Atlas restores the other journal page's status area")
	var empty := preload("res://scripts/world_atlas.gd").new()
	fixture.add_child(empty)
	empty.configure("greyfen", {})
	_check(not empty.guidance.is_visible_in_tree(), "An Atlas opened without a navigation model remains quiet")
	for frame in 4:
		await process_frame

func _verify_atlas_size(game: AtlasJourney, atlas: Control, display: Vector2i, text_scale: float, device: String) -> void:
	game.hud.set_display_metrics({"width":display.x, "height":display.y, "coarse_pointer":device == "touch"})
	game.hud.apply_accessibility({"subtitle_scale":text_scale})
	game.hud.set_input_device(device)
	for frame in 8:
		await process_frame
	var map: Rect2 = atlas.scroll.get_global_rect()
	var horizontal: HScrollBar = atlas.scroll.get_h_scroll_bar()
	var vertical: VScrollBar = atlas.scroll.get_v_scroll_bar()
	if horizontal.visible:
		map.end.y = minf(map.end.y, horizontal.get_global_rect().position.y)
	if vertical.visible:
		map.end.x = minf(map.end.x, vertical.get_global_rect().position.x)
	var summary: Rect2 = atlas.guidance.get_parent_control().get_global_rect()
	var footer: Rect2 = game.hud._inventory_close_button.get_global_rect()
	var safe: Rect2 = game.hud._layout_policy.safe_rect
	var unit: float = game.hud._layout_policy.unit_scale
	print("ATLAS %dx%d at %d%%: visible chart %.1f px, guidance %.1f px, footer bottom %.1f of %.1f px" % [display.x, display.y, roundi(text_scale * 100), map.size.y/unit, summary.size.y/unit, footer.end.y/unit, safe.end.y/unit])
	_check(map.position.y >= summary.end.y - 1.0 and safe.grow(1.0).encloses(footer) and map.end.y <= footer.position.y, "Map, guidance and Close fit their own areas at %s" % display)
	for place: String in ["wychwood", "greyfen"]:
		var pin: Button = atlas.chart.buttons[place]
		pin.grab_focus()
		for frame in 2:
			await process_frame
		_check(map.grow(1.0).encloses(pin.get_global_rect()), "The map scrolls its focused %s button completely into view at %s" % [place, display])

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)
