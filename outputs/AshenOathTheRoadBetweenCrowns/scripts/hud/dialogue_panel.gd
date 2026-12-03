extends "res://scripts/hud/hud_component.gd"
## Dialogue panel: explicit view operations; requests leave through typed signals.

const StoryHistoryReader = preload("res://scripts/views/story_history_reader.gd")
var _history_reader: StoryHistoryReader

const ReplyComparison = preload("res://scripts/views/reply_comparison_reader.gd")

func _build_ambient_subtitles() -> void:
	_ambient_panel = PanelContainer.new()
	_ambient_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(_ambient_panel)
	_ambient_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_ambient_panel.anchor_left = 0.16
	_ambient_panel.anchor_right = 0.84
	_ambient_panel.offset_left = 0
	_ambient_panel.offset_right = 0
	_ambient_panel.offset_top = -156
	_ambient_panel.offset_bottom = -74
	_ambient_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_ambient_words = Label.new()
	_ambient_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ambient_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ambient_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ambient_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_ambient_panel.add_child(_ambient_words)
	_ambient_panel.hide()

func ambient_subtitle_available(owner_id: int) -> bool:
	return is_instance_valid(hud_root) and hud_root.is_visible_in_tree() and not _gameplay_surface_blocked() and not view.get_tree().paused and (_ambient_owner == 0 or _ambient_owner == owner_id)

func show_ambient_subtitle(owner_id: int, speaker: String, words: String, duration: float) -> bool:
	if not is_instance_valid(_ambient_panel) or not ambient_subtitle_available(owner_id):
		return false
	var current := _current_settings()
	_ambient_owner = owner_id
	_ambient_remaining = maxf(1.0, duration)
	_ambient_words.text = (speaker + ": " if bool(current.get("subtitle_speaker_names", true)) else "") + words
	_ambient_words.add_theme_font_size_override("font_size", int(20 * clampf(float(current.get("subtitle_scale", 1.0)), 0.9, 1.5)))
	_ambient_panel.add_theme_stylebox_override("panel", HudVisualStyle.dialogue_panel(bool(current.get("high_contrast", false)), clampf(float(current.get("subtitle_background_opacity", 0.55)), 0, 1)))
	_ambient_panel.show()
	_update_process_policy()
	return true

func clear_ambient_subtitle(owner_id: int) -> void:
	if _ambient_owner != owner_id:
		return
	_ambient_remaining = 0.0
	_ambient_owner = 0
	if is_instance_valid(_ambient_panel):
		_ambient_panel.hide()
	_update_process_policy()

func show_opening_scene_action(label: String, action: Callable, focus: bool) -> void:
	hide_opening_scene_skip()
	var button := Button.new()
	button.name = "OpeningSceneSkip"
	button.text = label
	button.custom_minimum_size = Vector2(176, 48)
	button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	button.offset_left = -204
	button.offset_right = -24
	button.offset_top = 24
	button.offset_bottom = 80
	button.pressed.connect(action)
	hud_root.add_child(button)
	if focus: button.grab_focus()

func hide_opening_scene_skip() -> void:
	if not is_instance_valid(hud_root): return
	var button := hud_root.get_node_or_null("OpeningSceneSkip") as Button
	if button != null:
		# A touch pressed callback still belongs to native GUI dispatch. Keep the
		# retiring control in-tree until that dispatch finishes its process checks.
		button.hide()
		button.release_focus()
		button.name = "RetiringOpeningSceneSkip"
		button.queue_free()

func get_dialogue_topic_seen_keys() -> Array[String]:
	return DialogueTopicNavigation.seen_keys(text_history.entries)

func _has_optional_topics() -> bool:
	var rows: Array = dialogue_session_data.get("optional_topics", [])
	return str(dialogue_session_data.get("topic_context_id", "")) != "" and not rows.is_empty()

func _open_dialogue_topics() -> void:
	if str(_topic_navigation.mode) == "primary":
		_capture_dialogue_reading_state()
		var detail: Dictionary = {"key":_decision_selected_key, "text":_decision_details.text, "visible":_decision_details.visible}
		_topic_navigation.remember_primary(dialogue_session_data, dialogue_pages, dialogue_page_index, _dialogue_reading_state, detail)
	if _topic_navigation.primary.is_empty():
		return
	dialogue_speech_interrupted.emit()
	_cancel_dialogue_press()
	_topic_navigation.mode = "list"
	_topic_navigation.requested_id = ""
	_topic_navigation.requested_revision = ""
	_render_dialogue_topic_list()

func _render_dialogue_topic_list() -> void:
	_dialogue_view_generation += 1
	_dialogue_reading_state.clear()
	_decision_selected_key = ""
	_decision_details.visible = false
	dialogue_actions.set_meta("has_decision_options", false)
	var primary: Dictionary = _topic_navigation.primary.get("session", {})
	dialogue_title.text = str(primary.get("name", "Conversation")) + " — Ask more"
	dialogue_title.visible = true
	dialogue_page_label.visible = false
	dialogue_page_label.text = "Optional conversation"
	dialogue_text.text = "Ask about what has already happened."
	if str(_topic_navigation.list_message) != "":
		dialogue_text.text += "\n\n" + str(_topic_navigation.list_message)
	for child in dialogue_actions.get_children():
		dialogue_actions.remove_child(child)
		child.queue_free()
	var seen: Array[String] = get_dialogue_topic_seen_keys()
	var rows: Array = _topic_navigation.rows()
	for raw: Variant in rows:
		if not raw is Dictionary:
			continue
		var row: Dictionary = raw
		var id: String = str(row.get("id", ""))
		if id == "":
			continue
		var recorded: bool = seen.has(str(row.get("history_key", "")))
		var label: String = str(row.get("title", "Ask a question")) + ("\nIn History" if recorded else "")
		var button: Button = _add_topic_navigation_button(label, "topic:" + id, func(topic: Dictionary = row): _request_dialogue_topic(topic))
		button.focus_entered.connect(func(topic: Dictionary = row): _show_dialogue_topic_summary(topic))
		button.mouse_entered.connect(func(topic: Dictionary = row): _show_dialogue_topic_summary(topic))
	_add_topic_navigation_button("Back to Conversation", "topics_back", _return_to_primary_dialogue)
	dialogue_choices_scroll.custom_minimum_size.y = 180.0 if rows.size() > 2 else 154.0
	view.call_deferred("_restore_topic_list_reading", _dialogue_view_generation)
	view.call_deferred("_apply_hud_layout")

func _show_dialogue_topic_summary(row: Dictionary) -> void:
	if str(_topic_navigation.mode) != "list":
		return
	var text: String = str(row.get("title", "")) + "\n\n" + str(row.get("summary", ""))
	if str(_topic_navigation.list_message) != "":
		text += "\n\n" + str(_topic_navigation.list_message)
	if dialogue_text.text != text:
		dialogue_text.text = text
		dialogue_text.scroll_to_line(0)

func _request_dialogue_topic(row: Dictionary) -> void:
	if str(_topic_navigation.mode) != "list" or str(_topic_navigation.requested_id) != "":
		return
	_capture_dialogue_reading_state()
	_topic_navigation.list_reading = _dialogue_reading_state.duplicate(true)
	_topic_navigation.requested_id = str(row.get("id", ""))
	_topic_navigation.requested_revision = str(row.get("revision_key", ""))
	_topic_navigation.list_message = ""
	dialogue_speech_interrupted.emit()
	dialogue_topic_requested.emit(str(_topic_navigation.context_id()), str(_topic_navigation.requested_id), str(_topic_navigation.requested_revision))

func show_dialogue_topic(scene: Dictionary) -> void:
	if str(_topic_navigation.mode) != "list" or _topic_navigation.primary.is_empty():
		return
	if str(scene.get("topic_context_id", "")) != str(_topic_navigation.context_id()):
		return
	if str(scene.get("topic_id", "")) != str(_topic_navigation.requested_id) or str(scene.get("topic_revision", "")) != str(_topic_navigation.requested_revision):
		return
	if not bool(scene.get("read_only", false)):
		dialogue_topic_unavailable(str(_topic_navigation.context_id()))
		return
	var pages: Array = []
	for raw: Variant in scene.get("pages", []):
		if raw is Dictionary and str(raw.get("text", "")).strip_edges() != "":
			var page: Dictionary = raw.duplicate(true)
			page["read_only"] = true
			pages.append(page)
	if pages.is_empty():
		dialogue_topic_unavailable(str(_topic_navigation.context_id()))
		return
	var topic_title: String = "Ask more"
	for raw: Variant in _topic_navigation.rows():
		if raw is Dictionary and str(raw.get("id", "")) == str(scene.get("topic_id", "")):
			topic_title = str(raw.get("title", topic_title))
	# The visible topic heading separates a repeated line from the preceding
	# conversation, so displayed page IDs remain represented in History.
	text_history.record("Ask more", topic_title, "topic", str(scene.get("topic_history_key", "")) + ":heading")
	dialogue_speech_interrupted.emit()
	_cancel_dialogue_press()
	_topic_navigation.mode = "topic"
	dialogue_session_data = scene.duplicate(true)
	dialogue_session_data["actions"] = []
	dialogue_pages = pages
	dialogue_page_index = 0
	_render_dialogue_page()

func dialogue_topic_unavailable(context_id: String) -> void:
	if str(_topic_navigation.mode) != "list" or context_id != str(_topic_navigation.context_id()):
		return
	var available_rows: Array = []
	for raw: Variant in _topic_navigation.rows():
		if raw is Dictionary and str(raw.get("id", "")) != str(_topic_navigation.requested_id):
			available_rows.append(raw)
	var session: Dictionary = _topic_navigation.primary.get("session", {})
	session["optional_topics"] = available_rows
	_topic_navigation.primary["session"] = session
	_topic_navigation.requested_id = ""
	_topic_navigation.requested_revision = ""
	_topic_navigation.list_message = "That topic is no longer available in this conversation."
	_render_dialogue_topic_list()

func _return_to_primary_dialogue() -> void:
	if _topic_navigation.primary.is_empty():
		return
	var snapshot: Dictionary = _topic_navigation.primary.duplicate(true)
	dialogue_speech_interrupted.emit()
	_cancel_dialogue_press()
	_topic_navigation.reset()
	dialogue_session_data = snapshot.get("session", {})
	dialogue_pages = snapshot.get("pages", [])
	dialogue_page_index = int(snapshot.get("page", 0))
	_render_dialogue_page(false, false, false)
	var detail: Dictionary = snapshot.get("detail", {})
	_decision_selected_key = str(detail.get("key", ""))
	_decision_details.text = str(detail.get("text", ""))
	_decision_details.visible = bool(detail.get("visible", false))
	_dialogue_reading_state = Dictionary(snapshot.get("reading", {})).duplicate(true)
	view.call_deferred("_restore_primary_topic_return", _dialogue_view_generation)
	view.call_deferred("_apply_hud_layout")

func _restore_primary_topic_return(generation: int) -> void:
	await view.get_tree().process_frame
	if generation == _dialogue_view_generation and str(_topic_navigation.mode) == "primary" and dialogue_layer.visible:
		_restore_dialogue_reading_state()

func _restore_topic_list_reading(generation: int) -> void:
	await view.get_tree().process_frame
	if generation != _dialogue_view_generation or str(_topic_navigation.mode) != "list" or not dialogue_layer.visible:
		return
	var reading: Dictionary = _topic_navigation.list_reading
	var focus_key: String = str(reading.get("focus", ""))
	var restored: bool = false
	for control: Control in _dialogue_focus_controls():
		if str(control.get_meta("dialogue_focus_key", "")) == focus_key:
			control.grab_focus()
			restored = true
			break
	if not restored:
		_focus_first_enabled(dialogue_actions)
	dialogue_choices_scroll.scroll_vertical = int(reading.get("choices_scroll", 0))
	_dialogue_body_scroll.scroll_vertical = int(reading.get("body_scroll", 0))
	dialogue_text.get_v_scroll_bar().value = float(reading.get("subtitle_scroll", 0.0))

func _add_topic_navigation_button(label: String, key: String, callback: Callable) -> Button:
	var button: Button = Button.new()
	button.text = label
	button.set_meta("dialogue_focus_key", key)
	button.focus_entered.connect(_hide_decision_detail)
	button.mouse_entered.connect(_hide_decision_detail)
	button.process_mode = Node.PROCESS_MODE_ALWAYS
	button.focus_mode = Control.FOCUS_ALL
	button.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	_style_button(button)
	preload("res://scripts/views/dialogue_button_dispatch.gd").bind_pressed(button, callback)
	dialogue_actions.add_child(button)
	return button

func show_dialogue(data: Dictionary) -> void:
	prepare_gameplay_ui()
	view.get_tree().paused = true
	_topic_navigation.reset()
	if active_menu in ["compare_replies", "earlier_lines"] or (active_menu == "text_history" and _dialogue_review_open):
		menu_layer.hide()
		active_menu = ""
		_set_internal_canvas(GAMEPLAY_SIZE)
	if _dialogue_review_open:
		_dialogue_review_open = false
		dialogue_review_changed.emit(false)
	_dialogue_reading_state.clear()
	_set_ui_pointer("dialogue")
	dialogue_closing = false
	dialogue_layer.visible = true
	prompt_label.visible = false
	hint_label.visible = false
	if toast_tween != null and toast_tween.is_running():
		toast_tween.kill()
	toast_label.visible = false
	toast_label.modulate = Color(1, 1, 1, 1)
	dialogue_session_data = data.duplicate(true)
	dialogue_pages.clear()
	for page in data.get("pages", []):
		if typeof(page) == TYPE_DICTIONARY and str(page.get("text", "")).strip_edges() != "":
			dialogue_pages.append(page)
	if dialogue_pages.is_empty():
		dialogue_pages.append({"speaker": str(data.get("name", "Unknown")), "text": "..."})
	dialogue_page_index = 0
	_render_dialogue_page()

func _reveal_subtitle() -> void:
	if _subtitle_tween != null:
		_subtitle_tween.kill()
	dialogue_text.modulate = Color.WHITE
	dialogue_title.modulate = Color.WHITE
	if reduced_motion or flash_reduction: return
	dialogue_text.modulate.a = 0.0
	dialogue_title.modulate.a = 0.0
	_subtitle_tween = view.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	_subtitle_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_subtitle_tween.tween_property(dialogue_text, "modulate:a", 1.0, 0.15)
	_subtitle_tween.tween_property(dialogue_title, "modulate:a", 1.0, 0.15)

func _render_dialogue_page(record_history: bool = true, announce_page: bool = true, focus_page: bool = true) -> void:
	if announce_page:
		dialogue_speech_interrupted.emit()
	if focus_page:
		_dialogue_body_scroll.scroll_vertical = 0
		dialogue_text.scroll_to_line(0)
	_dialogue_view_generation += 1
	_dialogue_reading_state.clear()
	_cancel_dialogue_press()
	_decision_selected_key = ""
	_decision_details.visible = false
	dialogue_actions.set_meta("has_decision_options", false)
	var page: Variant = dialogue_pages[dialogue_page_index]
	var page_speaker: String = str(dialogue_session_data.get("name", "Unknown"))
	var page_speaker_id: String = ""
	if page is Dictionary:
		page_speaker = str(page.get("speaker", dialogue_session_data.get("name", "Unknown")))
		page_speaker_id = str(page.get("speaker_id", ""))
		dialogue_title.text = page_speaker
		dialogue_text.text = SourceText.localize(str(page.get("text", "...")))
	else:
		dialogue_title.text = page_speaker
		dialogue_text.text = str(page)
	dialogue_title.visible = subtitle_speaker_names
	if record_history and (not page is Dictionary or bool(page.get("record_in_history", true))):
		if page is Dictionary and page.has("novel_line_kind"):
			preload("res://scripts/models/novel_dialogue_page.gd").record(text_history, page, dialogue_text.get_parsed_text())
		else:
			text_history.record(page_speaker, dialogue_text.get_parsed_text(), "speech", str(page.get("text_id", "")) if page is Dictionary else "")
	var reading_topic: bool = str(_topic_navigation.mode) == "topic"
	dialogue_page_label.text = "%d / %d" % [dialogue_page_index + 1, dialogue_pages.size()]
	dialogue_page_label.accessibility_name = "Page %d of %d" % [dialogue_page_index + 1, dialogue_pages.size()]
	dialogue_page_label.visible = dialogue_pages.size() > 1
	if announce_page:
		_reveal_subtitle()
	if announce_page:
		dialogue_page_changed.emit(page_speaker, page_speaker_id, dialogue_page_index, dialogue_pages.size())
	for child in dialogue_actions.get_children():
		dialogue_actions.remove_child(child)
		child.queue_free()
	if dialogue_page_index < dialogue_pages.size() - 1:
		_add_topic_navigation_button("Continue", "continue", func():
			dialogue_page_index += 1
			_render_dialogue_page()
		)
		_add_earlier_lines_action()
		if reading_topic:
			_add_topic_navigation_button("Back to Topics", "topic_back", _open_dialogue_topics)
		dialogue_choices_scroll.custom_minimum_size.y = 128.0 if reading_topic else 96.0
		if focus_page:
			_focus_after_rebuild(dialogue_actions)
		view.call_deferred("_apply_hud_layout")
		return
	if reading_topic:
		_add_topic_navigation_button("Back to Topics", "topic_back", _open_dialogue_topics)
		_add_topic_navigation_button("Back to Conversation", "topics_back", _return_to_primary_dialogue)
		_add_earlier_lines_action()
		dialogue_choices_scroll.custom_minimum_size.y = 128.0
		if focus_page:
			_focus_after_rebuild(dialogue_actions)
		view.call_deferred("_apply_hud_layout")
		return
	var actions: Array = dialogue_session_data.get("actions", [])
	var compare_rows: Array[Dictionary] = []
	var first_decision: Dictionary = {}
	var found_first_enabled := false
	for raw_action: Variant in actions:
		if not raw_action is Dictionary:
			continue
		var action: Dictionary = raw_action
		var model: Dictionary = action.get("decision_model", {})
		var committing: bool = not model.is_empty() or str(action.get("type", "")) in ["story_choice", "ending", "final_choice", "resolve_side_quest"]
		if committing and model.is_empty():
			model = {"label":str(action.get("label", "This choice")), "commitment":StoryJournalPresenter.decision_preview(action), "available":true}
		if committing:
			dialogue_actions.set_meta("has_decision_options", true)
		var button: Button = Button.new()
		var choice_key: String = str(model.get("option_key", action.get("choice_id", action.get("label", "continue"))))
		button.set_meta("dialogue_focus_key", "action:" + choice_key)
		button.text = ("Commit: " if committing else "") + str(action.get("label", "Continue"))
		button.tooltip_text = PreparationPanel.decision_text(model) if committing else button.text
		button.disabled = not bool(model.get("available", true)) or not bool(action.get("available", true))
		if committing:
			compare_rows.append(ReplyComparison.row(action, model, button.disabled))
		if not button.disabled and not found_first_enabled:
			found_first_enabled = true
			first_decision = model
		if button.disabled:
			var reason := str(action.get("unavailable_reason", model.get("reason", ""))).strip_edges()
			if reason.is_empty():
				reason = "Complete the current step first."
			button.text += "\n" + reason
			button.tooltip_text = reason
		button.process_mode = Node.PROCESS_MODE_ALWAYS
		button.focus_mode = Control.FOCUS_ALL
		button.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
		_style_button(button)
		if committing:
			button.focus_entered.connect(func(detail: Dictionary = model): _show_decision_detail(detail))
			button.mouse_entered.connect(func(detail: Dictionary = model): _show_decision_detail(detail))
		else:
			button.focus_entered.connect(_hide_decision_detail)
			button.mouse_entered.connect(_hide_decision_detail)
		preload("res://scripts/views/dialogue_button_dispatch.gd").bind_pressed(button, func(action_data: Dictionary = action, is_commitment: bool = committing):
			if not _close_dialogue_surface(false):
				return
			if not is_commitment and bool(action_data.get("record_in_history", true)):
				text_history.record("Kael", str(action_data.get("label", "Continue")), "question", str(action_data.get("choice_id", "")))
			dialogue_closed.emit()
			action_selected.emit(action_data)
		)
		dialogue_actions.add_child(button)
	if compare_rows.size() >= 2:
		_add_topic_navigation_button("Compare replies", "compare_replies", _show_reply_comparison.bind(compare_rows))
	if actions.is_empty():
		_add_dialogue_close()
	_add_earlier_lines_action()
	if _has_optional_topics():
		_add_topic_navigation_button("Ask more", "ask_more", _open_dialogue_topics)
	dialogue_choices_scroll.custom_minimum_size.y = 154.0 if dialogue_actions.get_child_count() > 2 else 112.0
	if not first_decision.is_empty():
		_show_decision_detail(first_decision)
	if focus_page:
		# The Continue button from the preceding speech has just retired.
		# Read the last line before another press can choose a commitment.
		if dialogue_page_index > 0 and bool(dialogue_actions.get_meta("has_decision_options", false)) and input_device != "touch":
			dialogue_text.grab_focus()
		else:
			_focus_after_rebuild(dialogue_actions)
	view.call_deferred("_apply_hud_layout")

func _show_decision_detail(model: Dictionary) -> void:
	if _decision_details == null or model.is_empty():
		return
	var key: String = str(model.get("option_key", model.get("label", "")))
	if key == _decision_selected_key and _decision_details.visible:
		return
	var was_visible := _decision_details.visible
	_decision_selected_key = key
	_decision_details.text = "BEFORE YOU COMMIT\n" + PreparationPanel.decision_text(model)
	_decision_details.visible = true
	_decision_details.scroll_to_line(0)
	if not was_visible:
		view.call_deferred("_apply_hud_layout")

func _hide_decision_detail() -> void:
	if not is_instance_valid(_decision_details) or not _decision_details.visible:
		return
	_decision_selected_key = ""
	_decision_details.hide()
	_decision_details.text = ""
	view.call_deferred("_apply_hud_layout")

func _focus_decision_reader(page_index: int, generation: int = -1) -> void:
	await view.get_tree().process_frame
	if (generation < 0 or generation == _dialogue_view_generation) and dialogue_layer.visible and dialogue_page_index == page_index and _decision_details.visible:
		_decision_details.grab_focus()

func show_decision_result(receipt: Dictionary) -> void:
	var receipt_id: String = str(receipt.get("id", ""))
	if receipt_id == "":
		return
	var source_id: String = "decision:" + receipt_id + ":" + str(receipt.get("stage", "recorded"))
	for raw: Variant in text_history.entries:
		if raw is Dictionary and str(raw.get("source_id", "")) == source_id:
			return
	var title: String = str(receipt.get("title", "Commitment recorded"))
	var body: String = str(receipt.get("body", ""))
	var next_action: String = str(receipt.get("next_action", ""))
	var recorded: String = title + "\n" + body
	if next_action != "":
		recorded += "\nNext: " + next_action
	text_history.record("Kael — recorded decision", recorded, "choice", source_id)
	post_notice(title + ("\n" + body if body != "" else ""), "story", 6.0, source_id)

func _build_dialogue() -> void:
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	dialogue_layer.add_child(box)
	_dialogue_header = HBoxContainer.new()
	box.add_child(_dialogue_header)
	dialogue_title = Label.new()
	dialogue_title.name = "DialogueSpeakerName"
	dialogue_title.set_meta("layout_font_role", "caption")
	dialogue_title.clip_text = true
	dialogue_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dialogue_header.add_child(dialogue_title)
	dialogue_page_label = Label.new()
	dialogue_page_label.name = "DialoguePageCounter"
	dialogue_page_label.set_meta("layout_font_role", "caption")
	dialogue_page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	dialogue_page_label.add_theme_color_override("font_color", Color(0.62, 0.54, 0.40))
	_dialogue_header.add_child(dialogue_page_label)
	_dialogue_history_button = Button.new()
	_dialogue_history_button.text = "History"
	_dialogue_history_button.set_meta("dialogue_focus_key", "history")
	_dialogue_history_button.set_meta("layout_font_role", "caption")
	_dialogue_history_button.focus_mode = Control.FOCUS_ALL
	_dialogue_history_button.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	_dialogue_history_button.pressed.connect(func(): show_text_history("dialogue"))
	_dialogue_header.add_child(_dialogue_history_button)
	_dialogue_back_button = Button.new()
	_dialogue_back_button.text = "Back"
	_dialogue_back_button.set_meta("dialogue_focus_key", "back")
	_dialogue_back_button.set_meta("layout_font_role", "caption")
	_dialogue_back_button.focus_mode = Control.FOCUS_ALL
	_dialogue_back_button.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	_dialogue_back_button.pressed.connect(request_back)
	_dialogue_header.add_child(_dialogue_back_button)
	_dialogue_body_scroll = ScrollContainer.new()
	_dialogue_body_scroll.name = "ConversationBodyScroll"
	_dialogue_body_scroll.set_meta("navigation_scroll", "dialogue_body")
	_dialogue_body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_dialogue_body_scroll.follow_focus = true
	_dialogue_body_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_dialogue_body_scroll)
	_dialogue_body = VBoxContainer.new()
	_dialogue_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dialogue_body.add_theme_constant_override("separation", 8)
	_dialogue_body_scroll.add_child(_dialogue_body)
	dialogue_text = RichTextLabel.new()
	dialogue_text.name = "DialogueSubtitleText"
	dialogue_text.set_meta("layout_font_role", "subtitle")
	dialogue_text.bbcode_enabled = true
	dialogue_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dialogue_text.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	dialogue_text.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	dialogue_text.add_theme_constant_override("outline_size", 2)
	dialogue_text.add_theme_constant_override("shadow_offset_y", 2)
	dialogue_text.focus_mode = Control.FOCUS_ALL
	dialogue_text.set_meta("dialogue_focus_key", "text")
	dialogue_text.scroll_active = true
	dialogue_text.fit_content = false
	_dialogue_body.add_child(dialogue_text)
	_decision_details = RichTextLabel.new()
	_decision_details.name = "KnownDecisionStakes"
	_decision_details.set_meta("layout_font_role", "body")
	_decision_details.focus_mode = Control.FOCUS_ALL
	_decision_details.set_meta("dialogue_focus_key", "decision_details")
	_decision_details.scroll_active = true
	_decision_details.fit_content = false
	_decision_details.add_theme_constant_override("line_separation", 4)
	_decision_details.visible = false
	_dialogue_body.add_child(_decision_details)
	dialogue_actions = VBoxContainer.new()
	dialogue_actions.name = "DialogueChoices"
	dialogue_actions.process_mode = Node.PROCESS_MODE_ALWAYS
	dialogue_actions.add_theme_constant_override("separation", 8)
	dialogue_choices_scroll = ScrollContainer.new()
	dialogue_choices_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dialogue_choices_scroll.follow_focus = true
	dialogue_actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dialogue_body.add_child(dialogue_choices_scroll)
	dialogue_choices_scroll.add_child(dialogue_actions)

func _cancel_dialogue_press() -> void:
	_dialogue_pending_button = null
	_dialogue_pending_source = ""

func _dialogue_pointer_hits(button: Button, point: Vector2) -> bool:
	if not button.get_global_rect().has_point(point):
		return false
	for ancestor: Control in dialogue_layer.find_children("*", "Control", true, false):
		if ancestor != button and ancestor.is_ancestor_of(button) and ancestor.clip_contents and not ancestor.get_global_rect().has_point(point):
			return false
	return true

func _add_dialogue_close() -> void:
	var close = Button.new()
	close.text = "Close"
	close.set_meta("dialogue_focus_key", "close")
	close.process_mode = Node.PROCESS_MODE_ALWAYS
	close.focus_mode = Control.FOCUS_ALL
	close.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	_style_button(close)
	preload("res://scripts/views/dialogue_button_dispatch.gd").bind_pressed(close, func():
		if not _close_dialogue_surface():
			return
		dialogue_closed.emit()
	)
	dialogue_actions.add_child(close)

func _close_dialogue_surface(resume_world: bool = true) -> bool:
	if _dialogue_review_open:
		_dialogue_review_open = false
		dialogue_review_changed.emit(false)
	# Hide the surface before notifying game logic so a delayed browser event
	# cannot activate a stale button while the zone is being rebuilt.
	if dialogue_closing or dialogue_layer == null or not dialogue_layer.visible:
		return false
	dialogue_closing = true
	hide_menus()
	view.get_tree().paused = not resume_world
	return true

func _focused_dialogue_button() -> Button:
	if dialogue_actions == null:
		return null
	for child in dialogue_actions.get_children():
		if child is Button and not (child as Button).disabled:
			return child as Button
	return null

func get_current_dialogue_page() -> Dictionary:
	if str(_topic_navigation.mode) == "list":
		return {}
	if dialogue_page_index < 0 or dialogue_page_index >= dialogue_pages.size():
		return {}
	var page: Variant = dialogue_pages[dialogue_page_index]
	return page.duplicate(true) if typeof(page) == TYPE_DICTIONARY else {"speaker": dialogue_title.text, "text": str(page)}

func save_text_history() -> Array:
	return text_history.save_state()

func load_text_history(raw: Variant) -> void:
	text_history.load_state(raw)

const HISTORY_BACK_LABELS := {
	"pause":"Back to Pause", "dialogue":"Back to Conversation", "journal:return":"Back to On Return",
	"journal:work":"Back to Unfinished Work", "journal:evidence":"Back to Evidence", "journal:preparation":"Back to Preparation"
}

func show_text_history(back_target: String = "pause", scene_id: String = "", latest_passage: bool = false) -> void:
	var box := _open_reading_menu("text_history", "Story History", back_target)
	var page_range := _add_menu_text(box, "")
	var reader := StoryHistoryReader.new()
	_history_reader = reader
	box.add_child(reader)
	var stop := _add_menu_button(box, "Open journal stop", reader.open_visit_stop, false, "history_visit_stop")
	reader.set_visit_control(stop, view.journal_reader_view.history_visit_stop)
	var watch := _add_menu_button(box, "Watch this moment", reader.watch_moment, false, "history_watch_moment")
	reader.set_watch_control(watch,_game_owner)
	var earlier := _add_menu_button(box, "Earlier", reader.turn_page.bind(1), false, "history_earlier")
	var newer := _add_menu_button(box, "Newer", reader.turn_page.bind(-1), false, "history_newer")
	var filter_button := _add_menu_button(box, "Show Choices", reader.toggle_choices, false, "history_filter")
	var scenes_button := _add_menu_button(box, "Seen Scenes", reader.open_seen_scenes, false, "seen_scenes")
	var return_label := str(HISTORY_BACK_LABELS.get(back_target, "Back"))
	var leave_history := _add_menu_button(box, return_label, _return_from_history)
	reader.set_scene_controls(scenes_button, _menu_scroll, _menu_back_button, leave_history)
	reader.configure(text_history, page_range, earlier, newer, filter_button)
	reader.page_changed.connect(_queue_responsive_layout)
	if not scene_id.is_empty():
		navigation.screens["text_history"] = {"focus": "history_text", "scrolls": {"menu": 0}}
		reader.open_seen_scenes(scene_id, latest_passage)

func _add_earlier_lines_action() -> void:
	if dialogue_page_index > 0:
		_add_topic_navigation_button("Read earlier lines", "earlier_lines", _show_earlier_lines)

func _show_earlier_lines() -> void:
	if dialogue_page_index <= 0 or dialogue_closing or not dialogue_layer.is_visible_in_tree(): return
	var box := _open_reading_menu("earlier_lines", "Earlier lines", "dialogue")
	_dialogue_reading_state["focus"] = "earlier_lines"
	var reader := preload("res://scripts/views/conversation_readback.gd").new()
	box.add_child(reader)
	_menu_back_button.text = "Back to Conversation"
	reader.bind_reader(_menu_scroll, _menu_back_button, "earlier_lines_text", "Earlier lines")
	reader.show_earlier_lines(dialogue_pages, dialogue_page_index, str(dialogue_session_data.get("name", "")), subtitle_speaker_names)
	navigation.screens["earlier_lines"] = {"focus": "earlier_lines_text", "scrolls": {"menu": 0}}
	_menu_scroll.grab_focus()

func _show_reply_comparison(rows: Array[Dictionary]) -> void:
	if not dialogue_layer.is_visible_in_tree() or dialogue_closing or rows.size() < 2:
		return
	var box := _open_reading_menu("compare_replies", "Compare replies", "dialogue")
	_dialogue_reading_state["focus"] = "compare_replies"
	var reader := ReplyComparison.new()
	box.add_child(reader)
	_menu_back_button.text = "Back to Conversation"
	reader.configure(rows, _menu_scroll, _menu_back_button, dialogue_title.text if subtitle_speaker_names else "", dialogue_text.get_parsed_text())
	navigation.screens["compare_replies"] = {"focus": "reply_comparison_text", "scrolls": {"menu": 0}}
	_menu_scroll.grab_focus()

func _open_reading_menu(screen: String, title: String, back_target: String) -> VBoxContainer:
	if back_target == "dialogue":
		_capture_dialogue_reading_state()
		_cancel_dialogue_press()
		_dialogue_review_open = true
		dialogue_review_changed.emit(true)
	elif back_target.begins_with("journal:") and HISTORY_BACK_LABELS.has(back_target):
		_capture_inventory_state()
		inventory_layer.hide()
	library_back_target = back_target
	active_menu = screen
	dialogue_layer.visible = false
	_set_internal_canvas(Vector2i(MENU_SIZE))
	_set_ui_pointer("pause")
	_clear_menu()
	menu_layer.visible = true
	navigation.screens.erase(screen)
	return _menu_box(title)

func _return_from_history() -> void:
	if active_menu == "text_history" and is_instance_valid(_history_reader) and _history_reader.back_to_history(): return
	var from_current_conversation := active_menu in ["compare_replies", "earlier_lines"]
	_capture_menu_state()
	if library_back_target == "dialogue":
		menu_layer.visible = false
		active_menu = ""
		_set_internal_canvas(GAMEPLAY_SIZE)
		_set_ui_pointer("dialogue")
		dialogue_layer.visible = true
		_dialogue_review_open = false
		dialogue_review_changed.emit(false)
		if from_current_conversation:
			_restore_dialogue_reading_state()
		view.call_deferred("_restore_dialogue_reading_state")
	elif library_back_target.begins_with("journal:") and HISTORY_BACK_LABELS.has(library_back_target) and not _journal_context.is_empty():
		menu_layer.hide()
		active_menu = ""
		show_inventory(_journal_context.inventory, _journal_context.quests, _journal_context.state, _journal_context.progression, library_back_target.trim_prefix("journal:"))
	else:
		_return_from_library()

func _capture_dialogue_reading_state() -> void:
	var focused := view.get_viewport().gui_get_focus_owner()
	_dialogue_reading_state = {"page": dialogue_page_index, "subtitle_scroll": dialogue_text.get_v_scroll_bar().value, "choices_scroll": dialogue_choices_scroll.scroll_vertical, "focus": str(focused.get_meta("dialogue_focus_key", "history")) if focused != null else "history"}
	_dialogue_reading_state["decision_scroll"] = _decision_details.get_v_scroll_bar().value
	_dialogue_reading_state["body_scroll"] = _dialogue_body_scroll.scroll_vertical

func _restore_dialogue_reading_state() -> void:
	if not dialogue_layer.visible:
		return
	if not _dialogue_reading_state.is_empty() and int(_dialogue_reading_state.get("page", -1)) == dialogue_page_index:
		dialogue_text.get_v_scroll_bar().value = float(_dialogue_reading_state.get("subtitle_scroll", 0.0))
		_decision_details.get_v_scroll_bar().value = float(_dialogue_reading_state.get("decision_scroll", 0.0))
		dialogue_choices_scroll.scroll_vertical = int(_dialogue_reading_state.get("choices_scroll", 0))
		_dialogue_body_scroll.scroll_vertical = int(_dialogue_reading_state.get("body_scroll", 0))
		for control in _dialogue_focus_controls():
			if str(control.get_meta("dialogue_focus_key", "")) == str(_dialogue_reading_state.get("focus", "")):
				control.grab_focus()
				return
	_focus_first_enabled(dialogue_actions)

func _dialogue_focus_controls() -> Array[Control]:
	var controls: Array[Control] = []
	if is_instance_valid(_dialogue_history_button) and _dialogue_history_button.is_visible_in_tree():
		controls.append(_dialogue_history_button)
	if is_instance_valid(_dialogue_back_button) and _dialogue_back_button.is_visible_in_tree():
		controls.append(_dialogue_back_button)
	if is_instance_valid(dialogue_text) and dialogue_text.is_visible_in_tree():
		controls.append(dialogue_text)
	if is_instance_valid(_decision_details) and _decision_details.is_visible_in_tree():
		controls.append(_decision_details)
	for child in dialogue_actions.get_children():
		if child is Button and not child.is_queued_for_deletion() and not child.disabled and child.is_visible_in_tree():
			controls.append(child)
	return controls
