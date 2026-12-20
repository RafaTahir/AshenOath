extends RichTextLabel

signal page_changed

const History = preload("res://scripts/dialogue_history.gd")

const CrowMoment = preload("res://scripts/models/painted_crow_moment.gd")
var _crow_revisit: Script
const SeenScenes = preload("res://scripts/models/seen_scene_history.gd")

var _watch: Button
var _game: Node
var _moment_picker: OptionButton
var _moments: Array[Dictionary] = []
var _choosing_moment := false
var _scene_picker: OptionButton
var _visit_button: Button
var _visit_lookup: Callable
var _visit_stop_open := false
var _visit_scroll := 0
var _visit_outer_scroll := 0
var _visit_back_label := ""
var _scene_button: Button
var _outer_scroll: ScrollContainer
var _footer_back: Button
var _leave_history: Button
var _back_label := ""
var _scenes_open := false
var _direct_scene := false
var _scenes: Array[Dictionary] = []
var _scene_index := -1
var _origin_focus: Control
var _origin_scroll := 0
var _restore_outer := false
var _last_stick_step := -250
var _touch_finger := -1
var _touch_start_y := 0.0
var _touch_scroll := 0.0

var _history: History
var _range: Label
var _earlier: Button
var _newer: Button
var _filter: Button
var _paging: HBoxContainer
var _choices_only := false
var _filter_offsets := {}
var _offset := 0
var _generation := 0
var _position_restored := false
var _positions := {false: {}, true: {}}

func _init() -> void:
	name = "HistoryReader"
	set_meta("navigation_key", "history_text")
	set_meta("navigation_scroll", "history_text")
	focus_mode = Control.FOCUS_ALL
	scroll_active = true
	scroll_following = false
	bbcode_enabled = false
	custom_minimum_size = Vector2(0, 410)

func set_scene_controls(scenes_button: Button, outer_scroll: ScrollContainer, footer: Button, leave_history: Button) -> void:
	_scene_button = scenes_button
	_outer_scroll = outer_scroll
	_footer_back = footer
	_leave_history = leave_history

func set_visit_control(button: Button, lookup: Callable) -> void:
	_visit_button = button
	_visit_lookup = lookup
	button.hide()

func set_watch_control(button: Button, host: Node) -> void:
	_watch = button
	_game = host
	_watch.hide()
	_moment_picker = OptionButton.new()
	_moment_picker.name = "RecordedMemoryPassage"
	_moment_picker.set_meta("navigation_key","history_memory_passage")
	_moment_picker.accessibility_name = "Choose a recorded Painted Crow passage"
	_moment_picker.tooltip_text = _moment_picker.accessibility_name
	_moment_picker.fit_to_longest_item = false
	_moment_picker.clip_text = true
	_moment_picker.focus_mode = Control.FOCUS_ALL
	_moment_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_sibling(_moment_picker)
	button.get_parent().move_child(_moment_picker,button.get_index())
	_moment_picker.item_selected.connect(_choose_memory_passage)
	_moment_picker.get_popup().theme = Theme.new()
	_moment_picker.get_popup().about_to_popup.connect(func():
		_moment_picker.get_popup().theme.set_font_size("font_size","PopupMenu",_moment_picker.get_theme_font_size("font_size")))
	_moment_picker.hide()
	get_v_scroll_bar().value_changed.connect(_follow_memory_passage)


func _page_memories(page: Dictionary) -> Array:
	var result := []
	if _choices_only or int(page.total)==0: return result
	var paragraph := 0
	for i in range(int(page.first)-1,int(page.last)):
		var row: Dictionary = _history.entries[i]
		var key := CrowMoment.identity(row)
		if not key.is_empty(): result.append({"key":key,"paragraph":paragraph})
		paragraph += str(row.get("speaker","")).count("\n")+str(row.get("text","")).count("\n")+3
	return result


func _offer_memories(candidates: Array) -> void:
	if not is_instance_valid(_watch): return
	_moments.clear()
	_moment_picker.clear()
	if not candidates.is_empty() and _crow_revisit == null:
		_crow_revisit = load("res://scripts/views/novel/painted_crow_revisit.gd")
	for item: Dictionary in candidates:
		var key := str(item.key)
		if not is_instance_valid(_game) or not _crow_revisit.can_watch(_game.story_state,key): continue
		_moments.append(item)
		_moment_picker.add_item(str(CrowMoment.SHOTS[key][1]))
	_watch.visible = not _moments.is_empty()
	_moment_picker.visible = _moments.size()>1
	if _watch.visible: _select_moment(0)


func _select_moment(index: int) -> void:
	if index<0 or index>=_moments.size(): return
	_moment_picker.select(index)
	var description := "Watch this moment · "+str(CrowMoment.SHOTS[_moments[index].key][1])
	_watch.accessibility_name = description
	_watch.tooltip_text = description


func _choose_memory_passage(index: int) -> void:
	if index<0 or index>=_moments.size(): return
	_select_moment(index)
	_choosing_moment = true
	scroll_to_paragraph(int(_moments[index].paragraph))
	_choosing_moment = false


func _follow_memory_passage(scroll_top: float) -> void:
	if _choosing_moment or _moments.size()<2 or _moment_picker.has_focus() or _watch.has_focus(): return
	var selected := 0
	for i in range(1,_moments.size()):
		var paragraph := int(_moments[i].paragraph)
		if paragraph>=get_paragraph_count() or get_paragraph_offset(paragraph)>scroll_top+1.: break
		selected = i
	_select_moment(selected)


func watch_moment() -> void:
	if not is_instance_valid(_watch) or not _watch.is_visible_in_tree(): return
	var index := _moment_picker.selected
	if index<0 or index>=_moments.size(): return
	var restore := _return_from_moment.bind(_generation,index,get_v_scroll_bar().value,_outer_scroll.scroll_vertical)
	_crow_revisit.from_history(_game,_watch,str(_moments[index].key),restore)


func _return_from_moment(generation: int, index: int, scroll: float, outer: int) -> void:
	if generation!=_generation or not is_visible_in_tree() or not _watch.is_visible_in_tree(): return
	_choosing_moment = true
	_select_moment(index)
	_watch.grab_focus()
	get_v_scroll_bar().value = scroll
	_outer_scroll.scroll_vertical = outer
	_choosing_moment = false
	# ScrollContainer may automatically reveal the newly focused button on the
	# next layout. Restore the reading position after that reveal has settled.
	await get_tree().process_frame
	if generation==_generation and is_visible_in_tree() and _watch.has_focus():
		get_v_scroll_bar().value = scroll
		_outer_scroll.scroll_vertical = outer


func open_visit_stop() -> void:
	if _visit_stop_open: return
	var stop := _visit_stop(true)
	if stop.is_empty():
		_visit_button.hide()
		grab_focus()
		return
	_generation += 1
	_visit_stop_open = true
	_offer_memories([])
	_visit_scroll = int(get_v_scroll_bar().value)
	_visit_outer_scroll = _outer_scroll.scroll_vertical
	_visit_back_label = _footer_back.text
	_scene_picker.hide()
	_visit_button.hide()
	_paging.hide()
	_label_button(_footer_back, "Back to Recorded Visit")
	_range.text = "Unfinished Work"
	accessibility_description = _range.text
	text = str(stop.title) + "\n\n" + str(stop.body)
	get_v_scroll_bar().value = 0
	grab_focus()
	page_changed.emit()

func _visit_stop(include_bearing: bool = false) -> Dictionary:
	if not _visit_lookup.is_valid() or not _scenes_open or _scene_index < 0: return {}
	var id := str(_scenes[_scene_index].get("visit_entry_id", ""))
	if id.is_empty(): return {}
	var stop: Dictionary = _visit_lookup.call(id, include_bearing)
	return stop

func _restore_recorded_visit() -> void:
	_visit_stop_open = false
	_scene_picker.visible = _scenes.size() > 1
	_label_button(_footer_back, _visit_back_label)
	_show_scene(_scene_index)
	var generation := _generation
	await get_tree().process_frame
	if generation != _generation or not is_visible_in_tree(): return
	get_v_scroll_bar().value = _visit_scroll
	if _visit_button.visible: _visit_button.grab_focus()
	_outer_scroll.scroll_vertical = _visit_outer_scroll

func configure(history: History, page_range: Label, earlier: Button, newer: Button, filter_button: Button = null) -> void:
	_history = history
	_range = page_range
	_earlier = earlier
	_newer = newer
	_filter = filter_button
	if _filter != null:
		var header := HBoxContainer.new()
		_range.add_sibling(header)
		if _scene_button == null: _range.reparent(header, false)
		_filter.reparent(header, false)
		_filter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if _scene_button != null:
			_scene_button.reparent(header, false)
			_scene_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_scene_picker = OptionButton.new()
			_scene_picker.name = "SeenSceneTitles"
			_scene_picker.accessibility_name = "Choose a seen scene"
			_scene_picker.tooltip_text = "Choose a seen scene"
			_scene_picker.fit_to_longest_item = false
			_scene_picker.clip_text = true
			_scene_picker.focus_mode = Control.FOCUS_ALL
			_scene_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_scene_picker.item_selected.connect(_show_scene)
			_scene_picker.get_popup().theme = Theme.new()
			_scene_picker.get_popup().about_to_popup.connect(_size_scene_titles)
			header.add_sibling(_scene_picker)
			_scene_picker.hide()
	_paging = HBoxContainer.new()
	earlier.add_sibling(_paging)
	for button: Button in [earlier, newer]:
		button.reparent(_paging, false)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_show_page(_history.page_from_latest(0))

func toggle_choices() -> void:
	if _scenes_open or _filter == null or not is_visible_in_tree(): return
	_remember_position()
	_filter_offsets[_choices_only] = _offset
	_choices_only = not _choices_only
	var label := "Show All" if _choices_only else "Show Choices"
	_label_button(_filter, label)
	_show_page(_history.page_from_latest(int(_filter_offsets.get(_choices_only, 0)), _choices_only))

func turn_page(step: int) -> void:
	if not is_visible_in_tree(): return
	if _scenes_open:
		var index := clampi(_scene_index - step, 0, maxi(0, _scenes.size() - 1))
		if not _scenes.is_empty() and index != _scene_index: _show_scene(index)
		return
	var page := _history.page_from_latest(_offset + step, _choices_only)
	if int(page.offset) == _offset: return
	_remember_position()
	_show_page(page)

func _remember_position() -> void:
	if _position_restored:
		_positions[_choices_only][_offset] = get_v_scroll_bar().value

func _show_page(page: Dictionary) -> void:
	if is_instance_valid(_visit_button): _visit_button.hide()
	_generation += 1
	_position_restored = false
	_offset = int(page.offset)
	var total := int(page.total)
	if total == 0:
		_range.text = "No choices yet" if _choices_only else "No entries yet"
	elif page.first == page.last:
		_range.text = "%s %d of %d" % ["Choice" if _choices_only else "Entry", page.first, total]
	else:
		_range.text = "%s %d–%d of %d" % ["Choices" if _choices_only else "Entries", page.first, page.last, total]
	accessibility_description = _range.text
	text = str(page.text)
	_offer_memories(_page_memories(page))
	var focused := get_viewport().gui_get_focus_owner()
	_earlier.visible = total > History.PAGE_SIZE
	_newer.visible = _earlier.visible
	_paging.visible = _earlier.visible
	_earlier.disabled = not bool(page.earlier)
	_newer.disabled = not bool(page.newer)
	if (focused == _earlier and _earlier.disabled) or (focused == _newer and _newer.disabled):
		grab_focus()
	page_changed.emit()
	_restore_position.call_deferred(_generation)

func _restore_position(generation: int) -> void:
	if not is_visible_in_tree(): return
	await get_tree().process_frame
	if generation != _generation or not is_visible_in_tree() or _scenes_open: return
	var bar := get_v_scroll_bar()
	bar.value = float(_positions[_choices_only].get(_offset, bar.max_value if _offset == 0 else 0.0))
	_position_restored = true

	if _restore_outer:
		_outer_scroll.scroll_vertical = _origin_scroll
		_restore_outer = false

func open_seen_scenes(scene_id: String = "", latest_passage: bool = false) -> void:
	if _scenes_open or not is_visible_in_tree(): return
	_scenes.clear()
	for scene: Dictionary in SeenScenes.collect(_history.entries):
		if scene_id.is_empty() or scene.get("id", "") == scene_id:
			_scenes.append(scene)
	_direct_scene = not scene_id.is_empty()
	if _direct_scene and _scenes.is_empty(): return
	_remember_position()
	_origin_scroll = _outer_scroll.scroll_vertical
	_origin_focus = get_viewport().gui_get_focus_owner()
	_back_label = _footer_back.text
	_scenes_open = true
	(_filter.get_parent() as Control).hide()
	_leave_history.hide()
	for index in _scenes.size():
		_scene_picker.add_item("%d. %s" % [index + 1, _scenes[index].title])
	_scene_picker.visible = _scenes.size() > 1
	_label_button(_footer_back, _leave_history.text if _direct_scene else "Back to Story History")
	_label_button(_earlier, "Earlier Scene")
	_label_button(_newer, "Newer Scene")
	_show_scene(_scenes.size() - 1)
	if latest_passage and _direct_scene:
		var paragraph := int(_scenes.back().get("last_cinematic_paragraph", 0))
		if paragraph > 0: _open_at_passage.call_deferred(paragraph, _generation)

func _open_at_passage(paragraph: int, generation: int) -> void:
	if not is_inside_tree(): return
	await get_tree().process_frame
	if generation == _generation and _scenes_open and is_visible_in_tree():
		scroll_to_paragraph(paragraph)
		for i in _moments.size():
			if int(_moments[i].paragraph)==paragraph: _select_moment(i)

func _size_scene_titles() -> void:
	_scene_picker.get_popup().theme.set_font_size("font_size", "PopupMenu", _scene_picker.get_theme_font_size("font_size"))

func _show_scene(index: int) -> void:
	if _visit_stop_open or not _scenes_open or index >= _scenes.size(): return
	_generation += 1
	_scene_index = index
	_touch_finger = -1
	if index < 0:
		_range.text = "Seen Scenes"
		text = "The scenes you watch and visits you hear will appear here."
	else:
		_scene_picker.select(index)
		if _direct_scene and bool(_scenes[index].get("has_visit_dialogue", false)):
			_range.text = "Recorded visit"
		elif _direct_scene:
			_range.text = "Recorded conversation" if _scenes[index].id == SeenScenes.COAT_SCENE_ID else "Recorded scene"
		else:
			_range.text = "Seen Scenes · %d of %d" % [index + 1, _scenes.size()]
		text = str(_scenes[index].text)
	_offer_memories(_scenes[index].get("crow_moments",[]) if index>=0 else [])
	accessibility_description = _range.text
	_earlier.disabled = index <= 0
	_newer.disabled = index >= _scenes.size() - 1
	_paging.visible = _scenes.size() > 1
	_earlier.visible = _paging.visible
	_newer.visible = _paging.visible
	if is_instance_valid(_visit_button):
		var stop := _visit_stop()
		_visit_button.visible = not stop.is_empty()
		if _visit_button.visible:
			_visit_button.accessibility_name = "Open journal stop · " + str(stop.title)
	get_v_scroll_bar().value = 0
	grab_focus()
	page_changed.emit()

func back_to_history() -> bool:
	if _visit_stop_open:
		_restore_recorded_visit()
		return true
	if is_instance_valid(_moment_picker) and _moment_picker.get_popup().visible:
		_moment_picker.get_popup().hide()
		_moment_picker.grab_focus()
		return true
	if not _scenes_open: return false
	if _scene_picker.get_popup().visible:
		_scene_picker.get_popup().hide()
		_scene_picker.grab_focus()
		return true
	if _direct_scene: return false
	_scenes_open = false
	_scenes.clear()
	_scene_picker.hide()
	_scene_picker.clear()
	_touch_finger = -1
	(_filter.get_parent() as Control).show()
	_leave_history.show()
	_label_button(_footer_back, _back_label)
	_label_button(_earlier, "Earlier")
	_label_button(_newer, "Newer")
	_restore_outer = true
	_show_page(_history.page_from_latest(_offset, _choices_only))
	if is_instance_valid(_origin_focus) and _origin_focus.is_visible_in_tree():
		_origin_focus.grab_focus()
	else:
		_scene_button.grab_focus()
	return true

static func _label_button(button: Button, label: String) -> void:
	button.text = label
	button.tooltip_text = label
	var wrapped := button.get_node_or_null("MenuButtonText") as Label
	if wrapped != null: wrapped.text = label

func _gui_input(event: InputEvent) -> void:
	if not _scenes_open: return
	var bar := get_v_scroll_bar()
	if event is InputEventScreenTouch:
		if event.pressed and _touch_finger < 0 and bar.max_value > bar.page:
			_touch_finger = event.index
			_touch_start_y = event.position.y
			_touch_scroll = bar.value
			accept_event()
		elif not event.pressed and event.index == _touch_finger:
			_touch_finger = -1
			accept_event()
		return
	if event is InputEventScreenDrag and event.index == _touch_finger:
		bar.value = _touch_scroll + _touch_start_y - event.position.y
		accept_event()
		return
	if not has_focus(): return
	var direction := 0
	var by_page := event is InputEventJoypadButton or event is InputEventJoypadMotion
	if event.is_action_pressed("ui_page_down", true) or event.is_action_pressed("ui_page_up", true):
		direction = 1 if event.is_action_pressed("ui_page_down", true) else -1
		by_page = true
	elif event.is_action_pressed("ui_down", true):
		direction = 1
	elif event.is_action_pressed("ui_up", true):
		direction = -1
	else:
		return
	accept_event()
	if event is InputEventJoypadMotion:
		var now := Time.get_ticks_msec()
		if now - _last_stick_step < 230: return
		_last_stick_step = now
	var bottom := maxf(bar.min_value, bar.max_value - bar.page)
	if direction < 0 and bar.value <= bar.min_value + 1.0:
		if _scene_picker.visible: _scene_picker.grab_focus()
		else: _footer_back.grab_focus()
	elif direction > 0 and bar.value >= bottom - 1.0:
		if is_instance_valid(_moment_picker) and _moment_picker.visible: _moment_picker.grab_focus()
		elif is_instance_valid(_watch) and _watch.visible: _watch.grab_focus()
		elif not _earlier.disabled: _earlier.grab_focus()
		elif not _newer.disabled: _newer.grab_focus()
		else: _footer_back.grab_focus()
	else:
		var line := float(get_theme_font("normal_font").get_height(get_theme_font_size("normal_font_size")))
		var step := maxf(line, bar.page - line) if by_page else line
		bar.value = clampf(bar.value + direction * step, bar.min_value, bottom)
