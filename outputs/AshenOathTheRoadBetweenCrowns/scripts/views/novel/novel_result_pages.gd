extends Node

## The compact HUD keeps the active Use prompt, notices and touch targets.
## Earned pages take only their own visible time from the reader's clock.
const READER := "NovelResultPages"
var hud: CanvasLayer
var receipt: Dictionary
var passages: Array[PackedStringArray] = []
var cursor := 0
var next_word := 0
var page := ""
var rendered_page := ""
var expected_hint := ""
var remaining := 0.0
var last_layout := Vector4.ZERO
var shared_line: Label
var result_source := ""
var result_words_shown := 0
var away_in_menu := false

static func present(layer: Node, view: CanvasLayer, result: String, prompt: String, earned: Dictionary) -> void:
	if result.strip_edges().is_empty() and prompt.strip_edges().is_empty(): return
	dismiss(layer)
	var reader := new()
	reader.name = READER
	reader.hud = view
	reader.receipt = earned
	if not result.strip_edges().is_empty():
		reader.result_source = preload("res://scripts/models/novel_visit_history.gd").source(earned.scene, int(earned.step) - 1, "result")
	reader.process_mode = Node.PROCESS_MODE_ALWAYS
	for words: String in [result.strip_edges(), prompt.strip_edges()]:
		if not words.is_empty(): reader.passages.append(words.split(" ", false))
	layer.add_child(reader)
	reader._show_page()

static func dismiss(layer: Node) -> void:
	var reader := layer.get_node_or_null(READER)
	if reader != null:
		layer.remove_child(reader)
		reader.queue_free()

func _layout(label: Label) -> Vector4:
	return Vector4(label.size.x, label.size.y, label.max_lines_visible, label.get_theme_font_size("font_size"))

func _page_label() -> Label:
	var source: Label = hud.hint_label
	if not bool(hud.state._layout_policy.get("compact", false)):
		if shared_line != null: shared_line.hide()
		return source
	# On short displays the normal slot can belong to the Use prompt. The
	# band between the vitals and XP row also leaves the tracker unobscured.
	if shared_line == null:
		shared_line = source.duplicate(0) as Label
		shared_line.name = "CompactStoryResult"
		shared_line.max_lines_visible = 1
		shared_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud.hud_root.add_child(shared_line)
	var font_size := source.get_theme_font_size("font_size")
	if shared_line.get_theme_font_size("font_size") != font_size:
		shared_line.add_theme_font_size_override("font_size", font_size)
	var gap := 4.0 * float(hud.state._layout_policy.unit_scale)
	var safe: Rect2 = hud.state._layout_policy.safe_rect
	var left := safe.position.x + 3.0 * gap
	var right := safe.end.x - 3.0 * gap
	if hud.tracker_back.visible: right = minf(right, hud.tracker_back.position.x - gap)
	shared_line.size = Vector2(right - left, shared_line.get_line_height() + gap)
	var bottom: float = minf(hud.xp_label.position.y, hud.prompt_label.position.y) - gap
	shared_line.position = Vector2(left, bottom - shared_line.size.y)
	return shared_line

func _show_page() -> void:
	var label := _page_label()
	last_layout = _layout(label)
	var words: PackedStringArray = passages.front()
	page = ""
	next_word = cursor
	var sentence_end := cursor
	while next_word < words.size():
		var candidate := words[next_word] if page.is_empty() else page + " " + words[next_word]
		label.text = hud._format_input_text(candidate)
		if not page.is_empty() and label.get_line_count() > maxi(1, label.max_lines_visible): break
		page = candidate
		next_word += 1
		if page.ends_with(".") or page.ends_with("?”") or page.ends_with(".”"):
			sentence_end = next_word
	if next_word < words.size() and sentence_end - cursor >= 3:
		next_word = sentence_end
	elif words.size() - next_word in [1, 2] and next_word - cursor >= 4:
		next_word = cursor + ceili(float(words.size() - cursor) * 0.5)
	page = " ".join(words.slice(cursor, next_word))
	rendered_page = hud._format_input_text(page)
	label.text = rendered_page
	remaining = maxf(2.8, 1.0 + float(next_word - cursor) / 2.65)
	expected_hint = "" if label == shared_line else page
	hud.set_guidance_hint(expected_hint, INF)
	if label == shared_line: _present_compact()

func _present_compact() -> bool:
	var notice: Dictionary = hud.state._notice_active
	var critical: bool = notice.get("category") in ["error", "unavailable"]
	var danger: bool = hud._status_remaining > 0.0 and hud.state._status_kind in ["danger", "parry", "block", "hurt", "stamina", "victory"]
	if critical or danger or (not notice.is_empty() and not hud.state.toasts_suppressed):
		var priority: Label = hud.status_label if danger and not critical else hud.toast_label
		# The shortest layout can hide both the notice and hint behind Use.
		shared_line.text = priority.text
		shared_line.visible = not priority.visible
		return false
	shared_line.text = rendered_page
	shared_line.show()
	return shared_line.is_visible_in_tree()

func _process(delta: float) -> void:
	var layer := get_parent()
	if get_tree().paused and layer.result_belongs_to_visit(receipt):
		var game: Node = layer.game
		if not hud.loading_armed and not game._journey_load_pending() and game.input_router.get_context() in ["pause", "journal", "settings", "controls", "remap"]:
			away_in_menu = true
			if is_instance_valid(shared_line): shared_line.hide()
			return
	if not layer._result_is_current(receipt):
		dismiss(layer)
		return
	if away_in_menu:
		away_in_menu = false
		if not hud.raw_hint.is_empty() and hud.raw_hint != expected_hint:
			dismiss(layer)
			return
		# The menu hid the HUD and cleared its hint. Rebind the same words
		# and restart the visible clock where the reader left it.
		var time_left := remaining
		var old_layout := last_layout
		_show_page()
		if old_layout == last_layout: remaining = time_left
		return
	if hud.raw_hint != expected_hint:
		dismiss(layer)
		return
	var label := _page_label()
	if _layout(label) != last_layout: _show_page()
	if label == shared_line and not _present_compact(): return
	if not label.is_visible_in_tree(): return
	if not result_source.is_empty() and next_word > result_words_shown and label.text == rendered_page:
		result_words_shown = next_word
		var visible_words := " ".join(passages[0].slice(0, next_word))
		hud.text_history.record_visible_outcome(str(receipt.scene.title), visible_words, result_source)
	remaining -= delta
	if remaining > 0.0: return
	cursor = next_word
	if cursor >= passages[0].size():
		passages.pop_front()
		result_source = ""
		cursor = 0
	if passages.is_empty():
		dismiss(get_parent())
	else:
		_show_page()

func _exit_tree() -> void:
	if is_instance_valid(shared_line):
		shared_line.hide()
		shared_line.queue_free()
	if not expected_hint.is_empty() and is_instance_valid(hud) and hud.is_inside_tree() and hud.raw_hint == expected_hint:
		hud.set_guidance_hint("", 0.0)
