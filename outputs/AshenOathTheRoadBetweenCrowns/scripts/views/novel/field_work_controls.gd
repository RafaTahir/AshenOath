extends CanvasLayer
## One input owner for a station or an occupied ferry. The world stays visible.
signal command(action: String)
const Layout = preload("res://scripts/hud_layout_policy.gd")
const Style = preload("res://scripts/hud_visual_style.gd")
const CONTEXT := "field_work"
var router: Node
var hud: Node
var panel := PanelContainer.new()
var caption := Label.new()
var grid := GridContainer.new()
var buttons: Dictionary = {}
var old_input := false
var old_unhandled := false
var was_visible := false
var closed := false
var finger := -1
var touch_start := Vector2.ZERO
var drag_margin := 14.0
var touched := ""
var labels: Dictionary = {}
var device := ""
var revision := -1

func open(game: Node) -> void:
	hud = game.hud
	router = game.input_router
	layer = 85
	old_input = hud.is_processing_input()
	old_unhandled = hud.is_processing_unhandled_input()
	was_visible = hud.hud_root.visible
	hud.set_process_input(false)
	hud.set_process_unhandled_input(false)
	hud.hud_root.hide()
	router.begin_context(CONTEXT)
	add_child(panel)
	var stack := VBoxContainer.new()
	panel.add_child(stack)
	stack.add_child(caption)
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(grid)
	for action: String in ["left","right","use","cancel"]:
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		Style.dialogue_choice(button, true)
		button.pressed.connect(_send.bind(action))
		buttons[action] = button
		grid.add_child(button)
	get_viewport().size_changed.connect(_layout)

func show_step(words: String, left: String, right: String, use: String) -> void:
	caption.text = words
	labels = {"left":left, "right":right, "use":use, "cancel":"Step back"}
	_layout()

func _process(_delta: float) -> void:
	if closed or not is_instance_valid(router): return
	if router.get_context() != CONTEXT:
		command.emit("cancel")
	elif device != router.active_device or revision != int(hud.state._display_metrics.get("revision",0)):
		_layout()

func _layout() -> void:
	if closed or labels.is_empty(): return
	var settings: Dictionary = router.settings_manager.settings if router.settings_manager != null else {}
	device = router.active_device
	var display: Dictionary = hud.state._display_metrics
	revision = int(display.get("revision",0))
	var metrics: Dictionary = Layout.resolve(get_viewport().get_visible_rect().size,display,float(settings.get("subtitle_scale",1)),device)
	var safe: Rect2 = metrics.safe_rect
	var width := minf(680.0 * float(metrics.unit_scale), safe.size.x)
	var gap := float(metrics.gap)
	drag_margin = 14.0 * float(metrics.unit_scale)
	grid.columns = 2 if width < 640.0 * float(metrics.unit_scale) else 4
	caption.add_theme_font_size_override("font_size",int(metrics.fonts.button))
	panel.add_theme_stylebox_override("panel",Style.dialogue_panel(bool(settings.get("high_contrast",false)),0.90))
	for action: String in labels:
		var button: Button = buttons[action]
		var bindings := {"left":"move_left","right":"move_right","use":"interact","cancel":"pause"}
		var prefix := "" if device == "touch" else str(router.action_label(bindings[action])) + "  "
		button.text = prefix + str(labels[action])
		button.tooltip_text = button.text
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.add_theme_font_size_override("font_size",int(metrics.fonts.button))
		button.custom_minimum_size = Vector2(maxf(1,(width - gap * 6)/grid.columns),float(metrics.button_min_height))
	panel.size = Vector2(width,0)
	panel.reset_size()
	panel.size.x = width
	panel.position = Vector2(safe.get_center().x - panel.size.x/2, safe.end.y-panel.size.y-gap)

func _send(action: String) -> void:
	if not closed and router.get_context() == CONTEXT: command.emit(action)

func _input(event: InputEvent) -> void:
	if closed or not is_instance_valid(router) or router.get_context() != CONTEXT: return
	if event is InputEventScreenTouch:
		get_viewport().set_input_as_handled()
		if event.pressed and finger == -1:
			finger = event.index
			touch_start = event.position
			touched = ""
			for key: String in buttons:
				if buttons[key].get_global_rect().has_point(event.position): touched = key
		elif not event.pressed and finger == event.index:
			var key := touched
			finger = -1
			touched = ""
			if not event.canceled and buttons.has(key) and event.position.distance_to(touch_start) <= drag_margin and buttons[key].get_global_rect().has_point(event.position):
				_send(key)
		return
	if event is InputEventScreenDrag:
		get_viewport().set_input_as_handled()
		if event.index == finger and event.position.distance_to(touch_start) > drag_margin:
			touched = ""
		return
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		get_viewport().set_input_as_handled()
		return
	for binding: String in ["interact","pause","ui_cancel","move_left","move_right","ui_left","ui_right","ui_accept"]:
		if event.is_action_pressed(binding):
			get_viewport().set_input_as_handled()
			if router.accept_event(event,binding,CONTEXT):
				router.guard_event_until_release(event)
				match binding:
					"interact","ui_accept": _send("use")
					"pause","ui_cancel": _send("cancel")
					"move_left","ui_left": _send("left")
					_: _send("right")
			return

func close() -> void:
	if closed: return
	closed = true
	hide()
	if is_instance_valid(hud):
		hud.set_process_input(old_input)
		hud.set_process_unhandled_input(old_unhandled)
		if was_visible and not hud._gameplay_surface_blocked(): hud.hud_root.show()
	if is_instance_valid(router) and router.get_context() == CONTEXT: router.set_gameplay_context()
	queue_free()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_PAUSED] and not closed and is_inside_tree():
		command.emit("cancel")

func _exit_tree() -> void:
	if not closed: close()
