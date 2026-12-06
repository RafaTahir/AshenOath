extends "res://scripts/views/novel/painted_crow.gd"
## The Journal already owns pause, the pointer and audio. Reuse only the card
## stage and layout. This reader's cursor lasts for the lifetime of the overlay.
const Moments = preload("res://scripts/models/painted_crow_moment.gd")
const NAME := "PaintedCrowRevisit"

var moment := ""
var return_context := "journal"
var restore_reader: Callable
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


## Validate the particular aperture as well as the edition. Missing optional
## art leaves its saved words readable in the ordinary History reader.
static func can_watch(state: Node, key: String) -> bool:
	if not Moments.reached(state,key): return false
	# The reader can request its own artwork on a cold browser Continue.
	if OS.has_feature("web") and not ResourceLoader.exists(SCENERY + "yard.tscn", "PackedScene"):
		return true
	match key:
		"oren_beneath_the_wagon": return Paintboard.available()
		"brams_breakfast": return Breakfast.available()
		"orens_thumbnail": return ResourceLoader.exists(SCENERY+"oren_washbasin_hand.res","ArrayMesh") and ResourceLoader.exists(SCENERY+"basin.tscn","PackedScene")
		"leaving_the_yard", "turned_cuff": return Departure.available()
		"porch": return Porch.available()
		"under_anwens_shawl": return FamilyRide.available()
		"keep_it_covered": return CoveredHand.available()
		"shrine_hand": return SellaAtShrine.available(SellaAtShrine.HAND)
		"shrine_sella": return SellaAtShrine.available(SellaAtShrine.SELLA)
		"gate_threads": return ResourceLoader.exists(SCENERY+"sellas_gate_knot.res","ArrayMesh") and ResourceLoader.exists(SCENERY+"gate.tscn","PackedScene")
	var card: int = Moments.SHOTS[key][0]
	return ResourceLoader.exists(SCENERY+str(SHOTS[card].setting)+".tscn","PackedScene")


static func from_history(host: Node, button: Button, key: String, restore: Callable) -> bool:
	if not is_instance_valid(host) or not is_instance_valid(button) or not button.is_visible_in_tree(): return false
	if not host.get_tree().paused or host.has_node(NAME) or not is_instance_valid(host.hud) or host.hud.active_menu != "text_history": return false
	if host.input_router.get_context() != "pause" or not can_watch(host.story_state,key): return false
	# The history and player can change independently of a button's creation.
	for row: Dictionary in host.hud.text_history.entries:
		if Moments.identity(row) != key: continue
		var memory := new()
		memory.game = host
		memory.caller = button
		memory.name = NAME
		memory.process_mode = Node.PROCESS_MODE_ALWAYS
		memory.layer = 105
		memory.moment = key
		memory.return_context = "pause"
		memory.restore_reader = restore
		memory.cursor = int(Moments.SHOTS[key][0])
		host.add_child(memory)
		memory.begin()
		return true
	return false


func _show_frame(keep_angle: bool = false) -> void:
	if moment.is_empty():
		super._show_frame(keep_angle)
		return
	# History provided a witnessed detail. Seed the real stage before its
	# first drawing rather than showing the chapter's default shot first.
	hold_crow = moment=="0"
	looking_across_yard = moment=="brams_breakfast"
	leaving_yard = moment in ["leaving_the_yard","turned_cuff"]
	looking_at_cuff = moment=="turned_cuff"
	road_shot = RoadShot.MARE
	if moment=="under_anwens_shawl": road_shot = RoadShot.FAMILY
	elif moment=="keep_it_covered": road_shot = RoadShot.HAND
	looking_at_knot = cursor==2 and moment!="porch"
	shrine_detail = SellaAtShrine.KNOT
	if moment=="shrine_hand": shrine_detail=SellaAtShrine.HAND
	if moment=="shrine_sella": shrine_detail=SellaAtShrine.SELLA
	super._show_frame(true)
	if moment=="oren_beneath_the_wagon" and setting is Paintboard:
		var board := setting as Paintboard
		if not board.portrait: board.set_portrait(true)
		_paintboard_copy()
	elif moment=="orens_thumbnail" and is_instance_valid(wash_hand):
		if not wash_hand.close_view: wash_hand.turn()
		_washbasin_copy()
	elif moment=="gate_threads" and is_instance_valid(gate_knot):
		if not gate_knot.close: gate_knot.turn()
		_gate_copy()
	elif looking_at_cuff and setting is Departure:
		(setting as Departure).show_sleeve(true)
	earlier.hide()
	closer.visible = moment == "porch" and on_porch and Porch.basin(setting) != null and Porch.basin(setting).ready_to_show
	next.disabled = false
	next.text = "Watch again"
	next.accessibility_name = next.text
	skip.text = "Back to Story History"
	skip.accessibility_name = skip.text
	skip.tooltip_text = skip.text
	var actions := _available_actions()
	for i in actions.size():
		var button := actions[i]
		var back := button.get_path_to(actions[posmod(i-1,actions.size())])
		var ahead := button.get_path_to(actions[(i+1)%actions.size()])
		button.focus_neighbor_left = back
		button.focus_neighbor_right = ahead
		button.focus_next = ahead
		button.focus_previous = back
	_reflow()
	_redraw()


func _next_view_or_card() -> void:
	if moment.is_empty():
		super._next_view_or_card()
		return
	if done: return
	if not _assets_ready:
		_present_first_frame()
		return
	# A fresh staging cancels any unfinished gestures and sound with their
	# former owner, including an axle still in motion in the departure shot.
	if is_instance_valid(setting):
		stage.remove_child(setting)
		setting.queue_free()
		setting = null
	_show_frame(true)
	next.grab_focus()


func _record_caption(_source_id: String, _caption_title: String, _caption: String) -> void:
	# This overlay always consumes an existing reading. It never creates one.
	pass

func _secondary_action() -> void:
	if moment.is_empty(): super._secondary_action()
	else: return_to_journal()


func begin() -> void:
	var focused := get_viewport().gui_get_focus_owner()
	if is_instance_valid(focused): previous_focus = weakref(focused)
	caller.tree_exiting.connect(_interrupted)
	caller.visibility_changed.connect(_caller_visibility_changed)
	game.input_router.input_context_changed.connect(_context_changed)
	if is_instance_valid(game.zone_root): game.zone_root.tree_exiting.connect(_interrupted)
	_build_cards()
	if not moment.is_empty(): skip.grab_focus()


func _forward_labels() -> Array:
	if not moment.is_empty(): return ["Watch again"]
	return ["Next", VERBS[1], VERBS[4], Porch.TO_KNOT, Departure.ROAD, FamilyRide.FOLLOW, "Done"]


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
	if not moment.is_empty():
		if restore_reader.is_valid(): restore_reader.call()
		return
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
	if context != return_context: _interrupted()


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
		if game.input_router.accept_event(event, &"ui_accept", return_context):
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
