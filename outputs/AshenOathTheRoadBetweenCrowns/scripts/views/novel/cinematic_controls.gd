extends CanvasLayer

signal toggle_requested
signal skip_requested

const Layout = preload("res://scripts/hud_layout_policy.gd")
const Style = preload("res://scripts/hud_visual_style.gd")

var hud: CanvasLayer
var router: Node
var pause_button: Button
var skip_button: Button
var caption_text := ""
var caption: Label
var caption_panel: Panel
var bar: HBoxContainer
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
	bar = HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_END
	add_child(bar)
	pause_button = _button("CinematicPause", "Pause", toggle_requested)
	skip_button = _button("CinematicSkip", "Skip scene", skip_requested)
	pause_button.focus_neighbor_right = pause_button.get_path_to(skip_button)
	skip_button.focus_neighbor_left = skip_button.get_path_to(pause_button)
	pause_button.focus_next = pause_button.get_path_to(skip_button)
	skip_button.focus_next = skip_button.get_path_to(pause_button)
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
	caption_text = words
	caption_panel.visible = not words.is_empty()
	_reflow()

func set_paused(value: bool) -> void:
	pause_button.text = "Resume" if value else "Pause"
	_reflow()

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
	for button: Button in [pause_button, skip_button]:
		Style.dialogue_choice(button, true)
		button.add_theme_font_size_override("font_size", int(metrics.fonts.button))
		button.custom_minimum_size = Vector2(float(metrics.button_min_height) * 1.45, float(metrics.button_min_height))
	bar.add_theme_constant_override("separation", roundi(gap))
	bar.reset_size()
	bar.position = Vector2(safe.end.x - gap - bar.size.x, safe.position.y + gap)
	Style.label_color(caption, Color("#fff5df"), contrast)
	var opacity := float(settings.get("subtitle_background_opacity", 0.55))
	subtitle_style.bg_color = Color(0.025, 0.029, 0.032, 0.98 if contrast else opacity)
	subtitle_style.set_corner_radius_all(roundi(4.0 * float(metrics.unit_scale)))
	var font := caption.get_theme_font("font")
	var font_size := int(metrics.fonts.body)
	var max_width := minf(safe.size.x - 2.0 * gap, 840.0 * float(metrics.unit_scale))
	var max_height := maxf(1.0, safe.end.y - bar.get_rect().end.y - 2.0 * gap)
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
	caption_panel.position = Vector2(safe.get_center().x - caption_panel.size.x * 0.5, safe.end.y - gap - caption_panel.size.y)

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
		if router.accept_event(event, action, "cinematic"): toggle_requested.emit()
	elif event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		var current := get_viewport().gui_get_focus_owner() as Button
		if current in [pause_button, skip_button] and router.accept_event(event, &"ui_accept", "cinematic"): current.pressed.emit()
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		get_viewport().set_input_as_handled()
		var current := get_viewport().gui_get_focus_owner()
		(skip_button if current == pause_button else pause_button).grab_focus()

func _touch(event: InputEventScreenTouch) -> void:
	if event.pressed and finger == -1:
		router.activate_touch()
		for button: Button in [pause_button, skip_button]:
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
		if not event.canceled and confirmed != null and confirmed.get_global_rect().has_point(event.position):
			confirmed.pressed.emit()
