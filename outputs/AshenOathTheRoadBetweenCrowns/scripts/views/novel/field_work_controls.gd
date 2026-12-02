extends CanvasLayer
## One input owner for a station or an occupied ferry. The world stays visible.
signal command(action: String)
const Layout = preload("res://scripts/hud_layout_policy.gd")
const Style = preload("res://scripts/hud_visual_style.gd")
const FocusHold = preload("res://scripts/views/novel/field_focus_hold.gd")
const CONTEXT := "field_work"
var host: Node
var focus_hold := FocusHold.new()
var paused_caption := Label.new()
var task_prompt := ""
var previous_scroll := 0
var mouse_action := ""
var router: Node
var hud: Node
var panel := PanelContainer.new()
var scroll := ScrollContainer.new()
var stack := VBoxContainer.new()
var stage_label := Label.new()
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
var touch_scroll := 0.0
var dragging := false
var selected_grip := ""
var labels: Dictionary = {}
var device := ""
var revision := -1

func open(game: Node, prompt: String = "") -> void:
	task_prompt = prompt.strip_edges()
	host = game
	process_mode = Node.PROCESS_MODE_ALWAYS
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
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	panel.add_child(scroll)
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(stack)
	stage_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(stage_label)
	stack.add_child(caption)
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paused_caption.text = "Paused"
	paused_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	paused_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paused_caption.hide()
	stack.add_child(paused_caption)
	stack.add_child(grid)
	for action: String in ["left","right","use","resume","cancel"]:
		var button := Button.new()
		button.focus_mode = Control.FOCUS_ALL if action == "resume" else Control.FOCUS_NONE
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		Style.dialogue_choice(button, true)
		button.pressed.connect(_send.bind(action))
		buttons[action] = button
		grid.add_child(button)
	get_viewport().size_changed.connect(_layout)

func show_step(words: String, left: String, right: String, use: String, number: int = 0, total: int = 0, grip: int = 0) -> void:
	var stage := "Step %d of %d" % [number, total] if total > 1 else ""
	var current_grip := "left" if grip < 0 else ("right" if grip > 0 else "")
	if stage != stage_label.text or current_grip != selected_grip:
		scroll.scroll_vertical = 0
	selected_grip = current_grip
	stage_label.text = stage
	stage_label.visible = not stage.is_empty()
	for id: String in ["left", "right"]:
		var option: Button = buttons[id]
		option.toggle_mode = total > 0
		if option.toggle_mode: option.set_pressed_no_signal(id == selected_grip)
	caption.text = words
	labels = {"left":left, "right":right, "use":use, "cancel":"Step back"}
	_layout()

func show_passage(words: String, back_label: String) -> void:
	if caption.text == words and labels.get("cancel", "") == back_label: return
	stage_label.hide()
	selected_grip = ""
	caption.text = words
	labels = {"cancel":back_label}
	_layout()

func _process(_delta: float) -> void:
	if closed or not is_instance_valid(router): return
	if router.get_context() != CONTEXT or (focus_hold.held and focus_hold.has_other_owner(host)):
		command.emit("cancel")
	elif focus_hold.held and not get_tree().paused:
		get_tree().paused = true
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
	var frame := Style.dialogue_panel(bool(settings.get("high_contrast", false)), 0.90).duplicate() as StyleBox
	var padding := maxf(2.0, gap * 0.75)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		frame.set_content_margin(side, padding)
	panel.add_theme_stylebox_override("panel", frame)
	grid.add_theme_constant_override("h_separation", roundi(gap))
	grid.add_theme_constant_override("v_separation", roundi(gap))
	stack.add_theme_constant_override("separation", roundi(gap))
	var inner := maxf(1.0, width - padding * 2.0 - scroll.get_v_scroll_bar().get_combined_minimum_size().x)
	var font_size := int(metrics.fonts.button)
	stage_label.add_theme_font_size_override("font_size", int(metrics.fonts.caption))
	caption.add_theme_font_size_override("font_size", font_size)
	var words: Label = paused_caption if focus_hold.held else caption
	if focus_hold.held: buttons.resume.accessibility_description = _resume_description()
	paused_caption.visible = focus_hold.held
	caption.visible = not focus_hold.held
	paused_caption.add_theme_font_size_override("font_size", font_size)
	var actions: Dictionary = {"resume":"Resume", "cancel":labels.cancel} if focus_hold.held else labels
	var four_fit := actions.size() == 4
	var bindings := {"left":"move_left", "right":"move_right", "use":"interact", "resume":"interact", "cancel":"pause"}
	for action: String in buttons:
		var button: Button = buttons[action]
		button.visible = actions.has(action)
		if not button.visible: continue
		var prefix := "" if device == "touch" else str(router.action_label(bindings[action])) + "  "
		button.text = prefix + str(actions[action])
		button.tooltip_text = button.text
		button.accessibility_name = str(actions[action])
		button.add_theme_font_size_override("font_size", font_size)
		var chrome := button.get_theme_stylebox("normal").get_minimum_size().x
		if button.get_theme_font("font").get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + chrome > (inner - gap * 3.0) * 0.25:
			four_fit = false
	grid.columns = 4 if four_fit else mini(2, actions.size())
	var cell_width := maxf(1.0, floorf((inner - gap * (grid.columns - 1)) / grid.columns))
	var total_height := words.get_theme_font("font").get_multiline_string_size(words.text, HORIZONTAL_ALIGNMENT_LEFT, inner, font_size).y + gap
	if stage_label.visible: total_height += stage_label.get_minimum_size().y + gap
	var row_height := 0.0
	var index := 0
	for action: String in buttons:
		var button: Button = buttons[action]
		if not button.visible: continue
		var inset := button.get_theme_stylebox("normal").get_minimum_size()
		var words_width := maxf(1.0, cell_width - inset.x)
		var words_height := button.get_theme_font("font").get_multiline_string_size(button.text, HORIZONTAL_ALIGNMENT_CENTER, words_width, font_size).y
		var height := maxf(float(metrics.button_min_height), ceilf(words_height + inset.y + 2.0))
		button.custom_minimum_size = Vector2(cell_width, height)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_height = maxf(row_height, height)
		index += 1
		if index % grid.columns == 0 or index == actions.size():
			total_height += row_height + (gap if index < actions.size() else 0.0)
			row_height = 0.0
	var available := maxf(1.0, safe.size.y - gap * 2.0)
	panel.size = Vector2(width, minf(available, ceilf(total_height + padding * 2.0)))
	panel.position = Vector2(safe.get_center().x - panel.size.x * 0.5, safe.end.y - panel.size.y - gap)

func _resume_description() -> String:
	var lines := PackedStringArray()
	if not task_prompt.is_empty(): lines.append(task_prompt.trim_suffix(".") + ".")
	if stage_label.visible: lines.append(stage_label.text + ".")
	if labels.has(selected_grip): lines.append("You chose “%s”." % str(labels[selected_grip]))
	lines.append(caption.text)
	return " ".join(lines)

func _touches_button(action: String, point: Vector2) -> bool:
	return scroll.get_global_rect().has_point(point) and buttons.has(action) and buttons[action].visible and buttons[action].get_global_rect().has_point(point)

func _send(action: String) -> void:
	if closed or router.get_context() != CONTEXT or not focus_hold.foreground(): return
	if focus_hold.held:
		if focus_hold.has_other_owner(host): return
		if action == "resume":
			focus_hold.release(host)
			_layout()
			scroll.set_deferred("scroll_vertical", previous_scroll)
		elif action == "cancel":
			command.emit(action)
	elif labels.has(action):
		command.emit(action)

func _input(event: InputEvent) -> void:
	if closed or not is_instance_valid(router) or router.get_context() != CONTEXT: return
	if not focus_hold.foreground():
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch:
		get_viewport().set_input_as_handled()
		if event.pressed and finger == -1:
			finger = event.index
			touch_start = event.position
			touch_scroll = scroll.scroll_vertical
			dragging = false
			touched = ""
			for key: String in buttons:
				if _touches_button(key, event.position): touched = key
		elif not event.pressed and finger == event.index:
			var key := touched
			finger = -1
			touched = ""
			if not event.canceled and not dragging and event.position.distance_to(touch_start) <= drag_margin and _touches_button(key, event.position):
				_send(key)
		return
	if event is InputEventScreenDrag:
		get_viewport().set_input_as_handled()
		if event.index == finger and (dragging or event.position.distance_to(touch_start) > drag_margin):
			dragging = true
			touched = ""
			if scroll.get_global_rect().has_point(touch_start):
				scroll.scroll_vertical = roundi(touch_scroll + touch_start.y - event.position.y)
		return
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		get_viewport().set_input_as_handled()
		return
	# A release from the click that lost focus must not resume or abandon a job.
	if focus_hold.held and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		if event.pressed:
			mouse_action = ""
			for action: String in ["resume", "cancel"]:
				if _touches_button(action, event.position): mouse_action = action
		else:
			var pressed_action := mouse_action
			mouse_action = ""
			if not event.canceled and _touches_button(pressed_action, event.position): _send(pressed_action)
		return
	# The four actions keep their original bindings. Vertical navigation is
	# available to read wrapped choices on short displays and at large type.
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		var bar := scroll.get_v_scroll_bar()
		if bar.max_value - bar.min_value > bar.page + 1.0:
			for id: String in ["ui_page_up", "ui_page_down", "ui_up", "ui_down"]:
				if not event.is_action_pressed(id, true): continue
				get_viewport().set_input_as_handled()
				if router.accept_event(event, id, CONTEXT):
					router.guard_event_until_release(event)
					var sign_value := -1.0 if id in ["ui_up", "ui_page_up"] else 1.0
					var line := float(caption.get_line_height())
					var step := line if event is InputEventKey and id in ["ui_up", "ui_down"] else maxf(line, bar.page - line)
					bar.value += sign_value * step
				return
	for binding: String in ["interact","pause","ui_cancel","move_left","move_right","ui_left","ui_right","ui_accept"]:
		if event.is_action_pressed(binding):
			get_viewport().set_input_as_handled()
			if router.accept_event(event,binding,CONTEXT):
				router.guard_event_until_release(event)
				match binding:
					"interact","ui_accept": _send("resume" if focus_hold.held else "use")
					"pause","ui_cancel": _send("cancel")
					"move_left","ui_left": _send("left")
					_: _send("right")
			return

func close() -> void:
	if closed: return
	closed = true
	focus_hold.release(host)
	hide()
	if is_instance_valid(hud):
		hud.set_process_input(old_input)
		hud.set_process_unhandled_input(old_unhandled)
		if was_visible and not hud._gameplay_surface_blocked(): hud.hud_root.show()
	if is_instance_valid(router) and router.get_context() == CONTEXT and not (is_instance_valid(hud) and hud._gameplay_surface_blocked()): router.set_gameplay_context()
	queue_free()

func is_work_paused() -> bool:
	return focus_hold.held

func keeps_work_on(what: int) -> bool:
	if closed or not is_instance_valid(router) or router.get_context() != CONTEXT: return false
	return what == NOTIFICATION_APPLICATION_FOCUS_OUT or (what == NOTIFICATION_PAUSED and focus_hold.held)

func _notification(what: int) -> void:
	if closed or not is_inside_tree() or not is_instance_valid(host) or not is_instance_valid(router) or router.get_context() != CONTEXT: return
	if what == NOTIFICATION_PAUSED:
		if not focus_hold.held: command.emit("cancel")
		return
	if what not in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_IN, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_RESUMED]: return
	var was_foreground := focus_hold.foreground()
	var was_held := focus_hold.held
	focus_hold.observe(what, host)
	if was_foreground != focus_hold.foreground():
		finger = -1
		touched = ""
		dragging = false
		mouse_action = ""
		router.reset_transient_input("field_focus")
	if focus_hold.held and not was_held:
		previous_scroll = scroll.scroll_vertical
		_layout()
		scroll.scroll_vertical = 0
	if focus_hold.held and focus_hold.foreground() and not was_foreground:
		buttons.resume.grab_focus()

func _exit_tree() -> void:
	if not closed: close()
