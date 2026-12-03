extends "res://scripts/views/novel/painted_crow.gd"
## The Journal already owns pause, the pointer and audio. Reuse only the card
## stage and layout. This reader's cursor lasts for the lifetime of the overlay.
const NAME := "PaintedCrowRevisit"

var caller: Button
var previous_focus: WeakRef
var stick_directions: Dictionary = {}


static func available(state: Node) -> bool:
	return is_instance_valid(state) and state.get_flag("novel_edition", 0) == 1 and state.get_flag("novel_prologue_closed", false) == true


static func from_journal(host: Node, button: Button) -> void:
	if not is_instance_valid(host) or not is_instance_valid(button) or not button.is_visible_in_tree(): return
	if not available(host.story_state) or not host.get_tree().paused or host.input_router.get_context() != "journal": return
	if host.has_node(NAME): return
	var memory = new()
	memory.game = host
	memory.caller = button
	memory.name = NAME
	memory.process_mode = Node.PROCESS_MODE_ALWAYS
	memory.layer = 105
	host.add_child(memory)
	memory.begin()


func begin() -> void:
	var focused := get_viewport().gui_get_focus_owner()
	if is_instance_valid(focused): previous_focus = weakref(focused)
	caller.tree_exiting.connect(_interrupted)
	caller.visibility_changed.connect(_caller_visibility_changed)
	game.input_router.input_context_changed.connect(_context_changed)
	if is_instance_valid(game.zone_root): game.zone_root.tree_exiting.connect(_interrupted)
	_build_cards()


func _forward_labels() -> Array:
	return ["Next", VERBS[1], Porch.TO_KNOT, Departure.ROAD]


func _set_card_actions(card: int) -> void:
	earlier.text = "Previous"
	earlier.accessibility_name = "Read the previous card"
	earlier.tooltip_text = earlier.accessibility_name
	earlier.visible = true
	earlier.disabled = card == 0
	next.text = VERBS[1] if card == 1 and Departure.available() else "Next"
	next.accessibility_name = next.text if next.text != "Next" else "Next card"
	next.disabled = card + 1 >= CAPTIONS.size()
	skip.text = "Done"
	skip.accessibility_name = "Done. Return to the Journal."
	skip.tooltip_text = skip.accessibility_name


func _read_earlier() -> void:
	if done or cursor == 0: return
	cursor -= 1
	_show_frame()


func _advance() -> void:
	if done or cursor + 1 >= CAPTIONS.size(): return
	cursor += 1
	_show_frame()


func _close(_skipped: bool) -> void:
	return_to_journal()


func return_to_journal() -> void:
	if done: return
	_interrupted()
	var before := previous_focus.get_ref() as Control if previous_focus != null else null
	if is_instance_valid(before) and not before.is_queued_for_deletion() and before.is_visible_in_tree():
		before.grab_focus()
	else:
		get_viewport().gui_release_focus()


func _interrupted() -> void:
	if done: return
	done = true
	hide()
	queue_free()


func _caller_visibility_changed() -> void:
	if not is_instance_valid(caller) or not caller.is_visible_in_tree(): _interrupted()


func _context_changed(context: String) -> void:
	if context != "journal": _interrupted()


func _process(delta: float) -> void:
	if done: return
	if not get_tree().paused or not is_instance_valid(caller) or caller.is_queued_for_deletion():
		_interrupted()
		return
	super._process(delta)


func _input(event: InputEvent) -> void:
	if done or not is_instance_valid(reader): return
	# Mouse/touch use the original native buttons and ScrollContainer. While
	# this reader covers the Journal its shortcuts cannot reach the menu below.
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion): return
	get_viewport().set_input_as_handled()
	if event is InputEventJoypadMotion:
		var axis: int = event.axis
		if absf(event.axis_value) < 0.35:
			stick_directions.erase(axis)
			return
		var direction := signi(roundi(event.axis_value))
		if absf(event.axis_value) < 0.65 or stick_directions.get(axis, 0) == direction: return
		stick_directions[axis] = direction
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		return_to_journal()
		return
	var buttons := _available_actions()
	var focused := get_viewport().gui_get_focus_owner() as Button
	if event.is_action_pressed("ui_accept"):
		if game.input_router.accept_event(event, &"ui_accept", "journal"):
			if focused in buttons: focused.pressed.emit()
			else: buttons[0].grab_focus()
		return
	var up := event.is_action_pressed("ui_up", true)
	var down := event.is_action_pressed("ui_down", true)
	if (up or down) and reader.get_v_scroll_bar().visible:
		reader.scroll_vertical += subtitle.get_line_height() * (1 if down else -1)
		return
	var back := event.is_action_pressed("ui_left", true) or event.is_action_pressed("ui_focus_prev", true) or up
	var ahead := event.is_action_pressed("ui_right", true) or event.is_action_pressed("ui_focus_next", true) or down
	if back or ahead:
		var index := buttons.find(focused)
		buttons[posmod(index + (-1 if back else 1), buttons.size()) if index >= 0 else 0].grab_focus()
