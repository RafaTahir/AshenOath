extends CanvasLayer

signal toggle_requested
signal skip_requested
signal advance_requested
signal pace_requested

const Layout = preload("res://scripts/hud_layout_policy.gd")
const Style = preload("res://scripts/hud_visual_style.gd")

var hud: CanvasLayer
var router: Node
var pause_button: Button
var skip_button: Button
var advance_button: Button
var pace_button: Button
var manual_pace := false
var actions: Array[Button] = []
var navigated := false
var caption_text := ""
var caption: Label
var caption_panel: Panel
var bar: GridContainer
var caption_pager: HBoxContainer
var earlier_button: Button
var later_button: Button
var page_number: Label
var seen_captions := PackedStringArray()
var live_caption := ""
# Only earlier text has an index. -1 is the actual shot, even when silent.
var reading_index := -1
var focus_before_pause: Button
var navigated_before_pause := false
var restore_advance_focus := false
var finger := -1
var touch_start := Vector2.ZERO
var pressed_button: Button
var drag_margin := 14.0
var device := ""
var revision := -1
var subtitle_style := StyleBoxFlat.new()

func build(owner_hud: CanvasLayer, source: Node) -> void:
	hud = owner_hud
	router = source
	layer = 85
	process_mode = Node.PROCESS_MODE_ALWAYS
	bar = GridContainer.new()
	bar.columns = 3
	add_child(bar)
	advance_button = _button("CinematicAdvance", "Next", advance_requested)
	advance_button.hide()
	pause_button = _button("CinematicPause", "Pause", toggle_requested)
	pace_button = _button("CinematicPace", "Captions · Timed", pace_requested)
	pace_button.hide()
	skip_button = _button("CinematicSkip", "Skip scene", skip_requested)
	skip_button.accessibility_description = "Leave the rest of this scene now."
	skip_button.tooltip_text = skip_button.accessibility_description
	caption_pager = HBoxContainer.new()
	caption_pager.hide()
	add_child(caption_pager)
	earlier_button = Button.new()
	earlier_button.text = "Earlier"
	earlier_button.accessibility_name = "Read the previous caption"
	earlier_button.tooltip_text = earlier_button.accessibility_name
	earlier_button.pressed.connect(_turn_caption.bind(-1))
	caption_pager.add_child(earlier_button)
	page_number = Label.new()
	page_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption_pager.add_child(page_number)
	later_button = Button.new()
	later_button.text = "Later"
	later_button.accessibility_name = "Read the next caption already shown"
	later_button.tooltip_text = later_button.accessibility_name
	later_button.pressed.connect(_turn_caption.bind(1))
	caption_pager.add_child(later_button)
	_update_actions()
	caption_panel = Panel.new()
	caption_panel.name = "CinematicCaptionPanel"
	caption_panel.clip_contents = true
	caption_panel.add_theme_stylebox_override("panel", subtitle_style)
	caption_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(caption_panel)
	caption = Label.new()
	caption.name = "CinematicCaption"
	caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption_panel.add_child(caption)
	caption.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	get_viewport().size_changed.connect(_reflow)
	_reflow()
	pause_button.grab_focus()

func _button(id: String, title: String, action: Signal) -> Button:
	var button := Button.new()
	button.name = id
	button.text = title
	button.pressed.connect(action.emit)
	bar.add_child(button)
	return button

func set_caption(words: String) -> void:
	navigated = false
	reading_index = -1
	live_caption = words
	if not words.is_empty() and (seen_captions.is_empty() or seen_captions[-1] != words):
		seen_captions.append(words)
	_display_caption(words)

func _display_caption(words: String) -> void:
	caption_text = words
	caption.accessibility_name = words
	caption_panel.visible = not words.is_empty()
	_reflow()

func set_pacing(enabled: bool) -> void:
	manual_pace = enabled
	pace_button.accessibility_name = "Cinematic captions · " + ("Manual" if enabled else "Timed")
	pace_button.accessibility_description = "Switch to timed captions for this and future scenes." if enabled else "Wait for Next after each caption in this and future scenes."
	pace_button.tooltip_text = pace_button.accessibility_description
	_reflow()

func set_paused(value: bool) -> void:
	var focused := get_viewport().gui_get_focus_owner() as Button
	finger = -1
	pressed_button = null
	pause_button.text = "Resume" if value else "Pause"
	pace_button.visible = value and is_instance_valid(router.settings_manager) and router.settings_manager.has_method("set_user_option")
	reading_index = -1
	caption_pager.visible = value and _earlier_count() > 0
	if value:
		focus_before_pause = focused if focused in actions else pause_button
		navigated_before_pause = navigated
		if focused == advance_button: pause_button.grab_focus()
	else:
		# Reader navigation belongs to Pause. Restore the live shot's controls,
		# including Next/Finish when the director re-offers a waiting caption.
		navigated = navigated_before_pause
		restore_advance_focus = manual_pace and focus_before_pause == advance_button
		if is_instance_valid(focus_before_pause) and focus_before_pause.is_visible_in_tree():
			focus_before_pause.grab_focus()
		else:
			pause_button.grab_focus()
		focus_before_pause = null
	if caption_pager.visible:
		_show_caption_page()
	else:
		_update_actions()
		_display_caption(live_caption)

func _earlier_count() -> int:
	# The current caption is already on screen. During a silent shot every
	# previously displayed caption can be requested, including the first.
	return seen_captions.size() - (0 if live_caption.is_empty() else 1)

func _turn_caption(step: int) -> void:
	if not caption_pager.visible: return
	var live := _earlier_count()
	var from := live if reading_index < 0 else reading_index
	var target := clampi(from + step, 0, live)
	reading_index = -1 if target == live else target
	_show_caption_page()

func _show_caption_page() -> void:
	var focused := get_viewport().gui_get_focus_owner()
	var past := reading_index >= 0
	var back_to_shot := past and reading_index + 1 == _earlier_count()
	earlier_button.disabled = past and reading_index == 0
	later_button.disabled = not past
	later_button.text = "Back" if back_to_shot else "Later"
	later_button.accessibility_name = "Back to the paused shot" if back_to_shot else "Read the next caption already shown"
	later_button.tooltip_text = later_button.accessibility_name
	if focused == earlier_button and earlier_button.disabled:
		later_button.grab_focus()
	elif focused == later_button and later_button.disabled:
		earlier_button.grab_focus()
	var number := reading_index + 1 if past else seen_captions.size()
	var has_words := past or not live_caption.is_empty()
	page_number.tooltip_text = "Caption %d of %d" % [number, seen_captions.size()] if has_words else "Paused shot"
	page_number.accessibility_name = page_number.tooltip_text
	_update_actions()
	_display_caption(seen_captions[reading_index] if past else live_caption)

func offer_advance(available: bool, last: bool = false) -> void:
	# The director re-offers a waiting shot on Resume. While paused only
	# Earlier and Later should change the caption being read.
	available = available and not get_tree().paused
	if available == advance_button.visible: return
	var focus := get_viewport().gui_get_focus_owner()
	if pressed_button == advance_button: pressed_button = null
	advance_button.text = "Finish" if last else "Next"
	advance_button.accessibility_name = "Finish after the final caption" if last else "Continue past this caption"
	advance_button.accessibility_description = live_caption
	advance_button.tooltip_text = advance_button.accessibility_name
	advance_button.visible = available
	_update_actions()
	if available and (restore_advance_focus or (not navigated and (focus == null or focus == pause_button))):
		restore_advance_focus = false
		advance_button.grab_focus()
	elif not available and focus == advance_button:
		pause_button.grab_focus()
	_reflow()

func _update_actions() -> void:
	actions.clear()
	for button: Button in [advance_button, pause_button, pace_button, skip_button, earlier_button, later_button]:
		if button.is_visible_in_tree() and not button.disabled:
			actions.append(button)
	for i in actions.size():
		var button := actions[i]
		var previous := button.get_path_to(actions[posmod(i - 1, actions.size())])
		var next := button.get_path_to(actions[(i + 1) % actions.size()])
		button.focus_neighbor_left = previous
		button.focus_previous = previous
		button.focus_neighbor_right = next
		button.focus_next = next

func _reflow() -> void:
	if not is_instance_valid(caption): return
	var settings: Dictionary = router.settings_manager.settings if router.settings_manager != null else {}
	var display: Dictionary = hud.state._display_metrics
	revision = int(display.get("revision", 0))
	device = router.active_device
	var metrics := Layout.resolve(get_viewport().get_visible_rect().size, display, float(settings.get("subtitle_scale", 1.0)), device)
	var safe: Rect2 = metrics.safe_rect
	var gap := float(metrics.gap)
	drag_margin = 14.0 * float(metrics.unit_scale)
	var contrast := bool(settings.get("high_contrast", false))
	for button: Button in [advance_button, pause_button, pace_button, skip_button, earlier_button, later_button]:
		Style.dialogue_choice(button, true)
		button.add_theme_font_size_override("font_size", int(metrics.fonts.button))
		button.custom_minimum_size = Vector2(float(metrics.button_min_height) * 1.45, float(metrics.button_min_height))
	var mode := "Manual" if manual_pace else "Timed"
	pace_button.text = "Captions · " + mode
	bar.add_theme_constant_override("h_separation", roundi(gap))
	bar.add_theme_constant_override("v_separation", roundi(gap * 0.5))
	bar.columns = 2 + int(advance_button.visible) + int(pace_button.visible)
	var room := maxf(1.0, safe.size.x - 2.0 * gap)
	bar.reset_size()
	if pace_button.visible and bar.size.x > room:
		pace_button.text = "Captions\n" + mode
		bar.reset_size()
	while bar.columns > 1 and bar.size.x > room:
		bar.columns -= 1
		bar.reset_size()
	bar.position = Vector2(safe.end.x - gap - bar.size.x, safe.position.y + gap)
	Style.label_color(caption, Color("#fff5df"), contrast)
	var opacity := float(settings.get("subtitle_background_opacity", 0.55))
	subtitle_style.bg_color = Color(0.025, 0.029, 0.032, 0.98 if contrast else opacity)
	subtitle_style.set_corner_radius_all(roundi(4.0 * float(metrics.unit_scale)))
	var font := caption.get_theme_font("font")
	var font_size := int(metrics.fonts.body)
	var max_width := minf(safe.size.x - 2.0 * gap, 840.0 * float(metrics.unit_scale))
	page_number.add_theme_font_size_override("font_size", int(metrics.fonts.caption))
	page_number.add_theme_constant_override("outline_size", maxi(2, roundi(3.0 * float(metrics.unit_scale))))
	page_number.add_theme_color_override("font_outline_color", Color(0.035, 0.03, 0.025))
	page_number.text = page_number.tooltip_text
	if bool(metrics.compact) and caption_pager.visible and (reading_index >= 0 or not live_caption.is_empty()):
		var number := reading_index + 1 if reading_index >= 0 else seen_captions.size()
		page_number.text = "%d / %d" % [number, seen_captions.size()]
	Style.label_color(page_number, Color("#fff5df"), contrast)
	caption_pager.add_theme_constant_override("separation", roundi(gap * 0.5))
	caption_pager.reset_size()
	var pager_height := caption_pager.size.y + gap if caption_pager.visible else 0.0
	var max_height := maxf(1.0, safe.end.y - bar.get_rect().end.y - 2.0 * gap - pager_height)
	var paragraph := TextParagraph.new()
	paragraph.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	var padding := Vector2.ZERO
	var text_box := Vector2.ZERO
	# A portrait display can letterbox the 16:9 canvas into a short strip.
	# Keep the player's preferred type size whenever the full caption fits.
	while true:
		padding = Vector2(0.75, 0.32) * font_size
		paragraph.clear()
		paragraph.width = maxf(1.0, max_width - 2.0 * padding.x)
		paragraph.add_string(caption_text, font, font_size)
		text_box = paragraph.get_size().ceil()
		if text_box.y + 2.0 * padding.y <= max_height or font_size <= 12: break
		font_size = maxi(12, floori(font_size * 0.9))
	var lines := PackedStringArray()
	for line in paragraph.get_line_count():
		var span := paragraph.get_line_range(line)
		lines.append(caption_text.substr(span.x, span.y - span.x).strip_edges())
	caption.add_theme_font_size_override("font_size", font_size)
	caption.add_theme_constant_override("line_spacing", 0)
	caption.text = "\n".join(lines)
	caption.position = padding
	caption.size = text_box
	caption_panel.size = text_box + padding * 2.0
	caption_panel.position = Vector2(safe.get_center().x - caption_panel.size.x * 0.5, safe.end.y - gap - caption_panel.size.y - pager_height)
	caption_pager.position = Vector2(safe.get_center().x - caption_pager.size.x * 0.5, safe.end.y - gap - caption_pager.size.y)

func _process(_delta: float) -> void:
	if is_instance_valid(router) and (device != router.active_device or revision != int(hud.state._display_metrics.get("revision", 0))):
		_reflow()


func _input(event: InputEvent) -> void:
	if not visible or not is_instance_valid(router) or router.get_context() != "cinematic": return
	if event is InputEventScreenTouch:
		get_viewport().set_input_as_handled()
		_touch(event)
	elif event is InputEventScreenDrag:
		get_viewport().set_input_as_handled()
		if event.index == finger and event.position.distance_to(touch_start) > drag_margin: pressed_button = null
	elif event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		var action := &"pause" if event.is_action_pressed("pause") else &"ui_cancel"
		if router.accept_event(event, action, "cinematic"):
			router.guard_event_until_release(event)
			if event.is_action_pressed("ui_cancel") and caption_pager.visible and reading_index >= 0:
				reading_index = -1
				_show_caption_page()
				earlier_button.grab_focus()
			else:
				toggle_requested.emit()
	elif event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		var current := get_viewport().gui_get_focus_owner() as Button
		if current in actions and router.accept_event(event, &"ui_accept", "cinematic"):
			router.guard_event_until_release(event)
			current.pressed.emit()
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		get_viewport().set_input_as_handled()
		navigated = true
		var index := actions.find(get_viewport().gui_get_focus_owner())
		var step := -1 if event.is_action_pressed("ui_left") else 1
		actions[posmod(index + step, actions.size())].grab_focus()
	elif event.is_action_pressed("ui_focus_next") or event.is_action_pressed("ui_focus_prev"):
		navigated = true

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		finger = -1
		pressed_button = null

func _touch(event: InputEventScreenTouch) -> void:
	if event.pressed and finger == -1:
		router.activate_touch()
		for button: Button in actions:
			if button.get_global_rect().has_point(event.position):
				finger = event.index
				touch_start = event.position
				pressed_button = button
				button.grab_focus()
				return
	elif not event.pressed and event.index == finger:
		var confirmed := pressed_button
		finger = -1
		pressed_button = null
		if not event.canceled and confirmed in actions and confirmed.get_global_rect().has_point(event.position):
			confirmed.pressed.emit()
