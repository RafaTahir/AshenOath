extends RefCounted

var _opening_frame := -1
var _pressed_id := 0
var _pressed_frame := -1
var _pressed_selection: Dictionary = {}
var _press_serial := 0

func open(content: VBoxContainer) -> void:
	_opening_frame = Engine.get_process_frames()
	_pressed_id = 0
	for child in content.get_children():
		if child is Button:
			child.button_down.connect(_remember_press.bind(child))
			child.button_up.connect(_finish_press.bind(child))

func focus_action(content: VBoxContainer, prefer_library: bool) -> void:
	var library: Button
	for child in content.get_children():
		if not child is Button or child.disabled or not child.is_visible_in_tree():
			continue
		if str(child.get_meta("navigation_key", "")) == "saved_journeys":
			library = child
		elif not prefer_library and not str(_selection(child).get("token", "")).is_empty():
			child.grab_focus()
			return
	if library != null:
		library.grab_focus()

func blocks_accept(event: InputEvent, router: Node) -> bool:
	# Leave releases with the native button and router so a held gameplay
	# binding can clear its release guard before the next deliberate press.
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction):
		return false
	if not event.is_action_pressed("ui_accept", true):
		return false
	if Engine.get_process_frames() == _opening_frame or (event is InputEventKey and event.echo):
		return true
	return router != null and router.has_method("accept_event") and not router.accept_event(event, &"ui_accept", "death")

func _remember_press(button: Button) -> void:
	_pressed_id = button.get_instance_id()
	_pressed_frame = Engine.get_process_frames()
	_pressed_selection = _selection(button).duplicate()
	_press_serial += 1

func _finish_press(button: Button) -> void:
	# BaseButton also emits button_up for a canceled pointer gesture.
	# Its normal pressed signal for this release runs before deferred cleanup.
	_clear_press.call_deferred(button.get_instance_id(), _press_serial)

func _clear_press(button_id: int, serial: int) -> void:
	if serial == _press_serial and _pressed_id == button_id:
		_pressed_id = 0
		_pressed_selection = {}

func action_for(button: Button, callback: Callable) -> Callable:
	var selection := _selection(button).duplicate()
	if Engine.get_process_frames() == _opening_frame:
		return Callable()
	if button.has_meta("journey_selection") and str(selection.get("token", "")).is_empty():
		return Callable()
	if _pressed_id != 0 and (_pressed_id != button.get_instance_id() or _pressed_frame == _opening_frame or _pressed_selection != selection):
		return Callable()
	return _activate.bind(button.get_instance_id(), selection, callback)

func _activate(button_id: int, selection: Dictionary, callback: Callable) -> void:
	var button := instance_from_id(button_id) as Button
	if is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled and _selection(button) == selection:
		callback.call()

static func _selection(button: Button) -> Dictionary:
	return button.get_meta("journey_selection", {})
