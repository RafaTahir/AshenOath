extends RichTextLabel

const SourceTextLibrary = preload("res://scripts/source_text.gd")

var _scroll: ScrollContainer
var _back: Button
var _last_stick_step_ms := -250

func bind_reader(scroll: ScrollContainer, back: Button, focus_key: String, heading: String) -> void:
	fit_content = true
	scroll_active = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	set_meta("layout_font_role", "body")
	_scroll = scroll
	_back = back
	_scroll.focus_mode = Control.FOCUS_ALL
	_scroll.set_meta("navigation_key", focus_key)
	_scroll.accessibility_name = heading
	_scroll.gui_input.connect(_scroll_input)
	_scroll.focus_next = _scroll.get_path_to(_back)
	_scroll.focus_neighbor_right = _scroll.focus_next
	_back.focus_previous = _back.get_path_to(_scroll)
	_back.focus_neighbor_top = _back.focus_previous
	_back.focus_neighbor_left = _back.focus_previous

## Read the pages already displayed within this conversation. The live page
## index, voice, reply buttons and saved Story History stay with the HUD.
func show_earlier_lines(pages: Array, current_index: int, fallback_speaker: String, show_speakers: bool) -> void:
	bbcode_enabled = true
	var latest := 0
	for i in range(mini(current_index, pages.size())):
		var page: Variant = pages[i]
		if i > 0: add_text("\n\n")
		latest = get_paragraph_count() - 1
		var speaker := str(page.get("speaker", fallback_speaker)) if page is Dictionary else fallback_speaker
		var line := str(page.get("text", "")) if page is Dictionary else str(page)
		if show_speakers and not speaker.is_empty():
			_bold(speaker)
			add_text("\n")
		append_text(SourceTextLibrary.localize(line))
	if latest > 0: _open_at.call_deferred(latest)

func _open_at(paragraph: int) -> void:
	if not is_inside_tree(): return
	await get_tree().process_frame
	if not is_visible_in_tree() or not is_instance_valid(_scroll) or not _scroll.has_focus(): return
	# Page offsets are local to this label. Account for the menu title and
	# the outer ScrollContainer padding before aligning the previous line.
	var in_scroll := _scroll.get_global_transform_with_canvas().affine_inverse() * get_global_transform_with_canvas()
	var point := in_scroll * Vector2(0.0, get_paragraph_offset(paragraph))
	_scroll.scroll_vertical += roundi(point.y)

func _bold(words: String) -> void:
	push_bold()
	add_text(words)
	pop()

func _scroll_input(event: InputEvent) -> void:
	if not _scroll.has_focus(): return
	var direction := 0
	var by_page := event is InputEventJoypadButton or event is InputEventJoypadMotion
	if event.is_action_pressed("ui_page_down", true):
		direction = 1
		by_page = true
	elif event.is_action_pressed("ui_page_up", true):
		direction = -1
		by_page = true
	elif event.is_action_pressed("ui_down", true):
		direction = 1
	elif event.is_action_pressed("ui_up", true):
		direction = -1
	else:
		return
	_scroll.accept_event()
	if event is InputEventJoypadMotion:
		var now := Time.get_ticks_msec()
		if now - _last_stick_step_ms < 230: return
		_last_stick_step_ms = now
	var bar := _scroll.get_v_scroll_bar()
	var bottom := maxf(bar.min_value, bar.max_value - bar.page)
	if direction > 0 and bar.value >= bottom - 1.0:
		_back.grab_focus()
		return
	var line := float(get_theme_font("normal_font").get_height(get_theme_font_size("normal_font_size")))
	var step := maxf(line, bar.page - line) if by_page else line
	bar.value = clampf(bar.value + direction * step, bar.min_value, bottom)
