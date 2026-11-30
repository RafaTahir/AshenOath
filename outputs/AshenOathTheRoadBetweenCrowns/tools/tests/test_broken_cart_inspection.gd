extends SceneTree

## Mount the real inspection and input router, without loading a save or starting a game.
const Inspection = preload("res://scripts/views/novel/broken_cart_inspection.gd")
const Router = preload("res://scripts/input_router.gd")
const GameHud = preload("res://scripts/hud.gd")

class Player extends Node3D:
	var can_control := true
	var transition_locked := false

class Hud extends GameHud:
	var note := ""
	func toast(text: String, seconds: float = 2.15) -> void:
		note = text
		super.toast(text, seconds)

class Audio extends Node:
	var cues: Array[String] = []
	func play_event(id: String, _volume: float) -> void: cues.append(id)

class Game extends Node:
	var player := Player.new()
	var hud := Hud.new()
	var audio := Audio.new()
	var input_router := Router.new()
	var story_state := preload("res://scripts/story_state.gd").new()
	var quests := preload("res://scripts/quest_manager.gd").new()
	var inventory := preload("res://scripts/inventory_manager.gd").new()
	var current_zone_id := "wychwood"
	var zone_transition_pending := false
	var danger := false
	func _story_has_active_combat() -> bool: return danger

var game := Game.new()
var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.add_child(game)
	for node: Node in [game.player, game.audio, game.input_router, game.hud, game.story_state, game.quests, game.inventory]:
		game.add_child(node)
	game.hud.set_input_source(game.input_router)
	game.hud.prepare_gameplay_ui()
	game.hud.hide_menus()
	game.input_router.set_gameplay_context()
	Inspection.show_field_clue(game, "oren_token")
	_check(_shot() == null and "wooden crow" in game.hud.note.to_lower(), "Existing editions retain their wooden-crow account")
	game.story_state.set_flag("novel_edition", 1)
	game.danger = true
	Inspection.show_field_clue(game, "oren_token")
	_check(_shot() == null and "AVEL" in game.hud.note, "Under threat the full field note remains available")
	_check(not Inspection.present(game, "oren_token"), "An enemy in reach must suppress the field shot")
	game.danger = false
	_check(not Inspection.present(game, "unknown"), "Unrelated clues must not start a cart shot")
	if Inspection.present(game, "oren_token"):
		_check(not paused and not game.input_router.is_gameplay_context(), "Field inspection keeps the world live and captures input")
		_check(not Inspection.present(game, "corpse"), "A second Use must not stack two shots")
		_check(root.gui_get_focus_owner() == _control("InspectionAdvance"), "Crow starts on its first gesture")
		_key(KEY_ENTER)
		_key(KEY_ENTER)
		_check(_caption_contains("AVEL"), "The two crow gestures reveal the four scratched letters")
		_check(root.gui_get_focus_owner() == _control("InspectionReturn"), "Final gesture focuses Return")
		_key(KEY_ENTER)
		await process_frame
		_check(_shot() == null and game.input_router.is_gameplay_context(), "Putting the crow away immediately returns control")
	else:
		_check(false, "The safe crow shot did not open")

	for clue: String in ["corpse", "black_feathers", "claw_marks", "tracks"]:
		_check(Inspection.present(game, clue), "Could not inspect " + clue)
		_key(KEY_ENTER)
		_check(root.gui_get_focus_owner() == _control("InspectionReturn"), "Single gesture did not reveal " + clue)
		_key(KEY_ESCAPE)
		await process_frame
		_check(_shot() == null and game.input_router.is_gameplay_context(), "Back did not restore control for " + clue)

	_check(Inspection.present(game, "tracks"), "Safe track inspection should start")
	game.danger = true
	await process_frame
	await process_frame
	_check(_shot() == null and not paused and game.input_router.is_gameplay_context(), "An approaching enemy must restore control")

	game.danger = false
	Inspection.show_field_clue(game, "claw_marks")
	_joy_accept()
	_check(_shot() != null and root.gui_get_focus_owner() == _control("InspectionReturn"), "Gamepad Confirm reveals the tool marks")
	_joy_accept()
	await process_frame
	_check(_shot() == null and game.input_router.is_gameplay_context(), "Gamepad Confirm puts the wire away")

	game.hud.state._display_metrics = {"width": 844, "height": 390, "coarse_pointer": true, "revision": 1}
	Inspection.show_field_clue(game, "oren_token")
	await process_frame
	await process_frame
	var first_action := _control("InspectionAdvance") as Button
	var first_label := first_action.text
	await _touch_button("InspectionAdvance", true)
	_check(first_action.visible and first_action.text == first_label, "Dragging away cancels a gesture even if the finger returns")
	await _touch_button("InspectionAdvance")
	_check(first_action.visible and first_action.text != first_label and not _caption_contains("AVEL"), "One tap performs exactly one crow gesture")
	await _touch_button("InspectionAdvance")
	_check(not first_action.visible and _caption_contains("AVEL"), "A second tap reveals the scratched name")
	await _touch_button("InspectionReturn")
	await process_frame
	_check(_shot() == null and game.input_router.is_gameplay_context(), "Touching Return puts the crow away")

	game.quests.load_quests("res://data/quests.json")
	game.quests.configure_campaign_revision(2, true)
	game.quests.start_quest("main_road_of_crows")
	game.quests.complete_evidence("main_road_of_crows", "oren")
	game.story_state.set_flag("road_evidence_oren", true)
	game.story_state.record_evidence("oren_token", {"title": "Oren's crow", "kind": "fact", "zone": "wychwood"})
	paused = true
	var cues_before := game.audio.cues.duplicate()
	game.hud.show_inventory(game.inventory, game.quests, game.story_state, null, "evidence")
	await process_frame
	var entry := _journal_button("evidence_entry:evidence:oren")
	_check(entry != null, "The journal lists the recorded crow")
	if entry != null:
		entry.grab_focus()
		_key(KEY_ENTER)
		await process_frame
		var inspect := _journal_button("evidence_cart_inspection")
		_check(inspect != null, "The crow detail offers Look closer")
		if inspect != null:
			inspect.grab_focus()
			_key(KEY_ENTER)
			await process_frame
			_check(_shot() != null, "Recorded crow opens for replay")
			_key(KEY_ENTER)
			_key(KEY_ESCAPE)
			await process_frame
			_check(paused and game.input_router.get_context() == "journal", "Replay must preserve the journal pause and input context")
			_check(_shot() == null and inspect.has_focus(), "Return must restore the originating journal control")
	_check(game.audio.cues == cues_before, "Silent journal replay must not trigger field audio")
	paused = false
	for _i in 3: await process_frame
	game.free()
	await process_frame
	print("Broken Cart inspection: ", "PASS" if failures.is_empty() else "FAIL — " + str(failures))
	quit(0 if failures.is_empty() else 1)

func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		root.push_input(event, true)

func _joy_accept() -> void:
	for pressed: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = JOY_BUTTON_A
		event.pressed = pressed
		root.push_input(event, true)

func _touch_button(id: String, drag_away := false) -> void:
	var button := _control(id)
	if button == null:
		_check(false, "Missing touch control " + id)
		return
	var position := button.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = root.get_final_transform() * position
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame
		if pressed and drag_away:
			var drag := InputEventScreenDrag.new()
			drag.position = root.get_final_transform() * (position + Vector2.UP * 80.0)
			Input.parse_input_event(drag)
			Input.flush_buffered_events()
			await process_frame

func _shot() -> Node:
	return game.hud.get_node_or_null("BrokenCartInspection")

func _control(id: String) -> Control:
	return _shot().find_child(id, true, false) as Control if _shot() != null else null

func _journal_button(key: String) -> Button:
	for button: Button in game.hud.find_children("*", "Button", true, false):
		if button.is_visible_in_tree() and button.get_meta("navigation_key", "") == key:
			return button
	return null

func _caption_contains(value: String) -> bool:
	if _shot() != null:
		for label: Label in _shot().find_children("*", "Label", true, false):
			if value in label.text: return true
	return false

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)
		push_error(label)
