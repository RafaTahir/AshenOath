extends "res://scripts/hud/hud_component.gd"
## Quest panel: explicit view operations; requests leave through typed signals.

var _work_owner: Node
var _work_bar: ProgressBar
var _available_after_work: Dictionary = {}

func begin_timed_work(owner_node: Node, words: String) -> void:
	if not is_instance_valid(owner_node) or not is_instance_valid(prompt_back): return
	if not is_instance_valid(_work_owner):
		_available_after_work = _interaction_prompt_model.duplicate(true)
	_work_owner = owner_node
	if not is_instance_valid(_work_bar):
		_work_bar = ProgressBar.new()
		_work_bar.name = "StoryWorkProgress"
		_work_bar.accessibility_name = "Work progress"
		_work_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_work_bar.show_percentage = false
		_work_bar.max_value = 100.0
		prompt_back.add_child(_work_bar)
		_work_bar.anchor_left = 0.2
		_work_bar.anchor_right = 0.8
		_work_bar.anchor_top = 1.0
		_work_bar.anchor_bottom = 1.0
		_work_bar.offset_left = 0.0
		_work_bar.offset_right = 0.0
		_work_bar.offset_bottom = 0.0
		var track := StyleBoxFlat.new()
		track.bg_color = Color("161819")
		_work_bar.add_theme_stylebox_override("background", track)
		_work_bar.add_theme_stylebox_override("fill", StyleBoxFlat.new())
	var fill := _work_bar.get_theme_stylebox("fill") as StyleBoxFlat
	fill.bg_color = Color.WHITE if high_contrast else Color("ddc68b")
	_work_bar.offset_top = -maxf(3.0, roundf(3.0 * float(state._layout_policy.get("unit_scale", 1.0))))
	_work_bar.step = 25.0 if reduced_motion else 1.0
	_work_bar.value = 0.0
	_work_bar.show()
	_show_interaction_prompt({"available":false, "timed_work":true, "fallback_text":words})

func advance_timed_work(owner_node: Node, fraction: float) -> void:
	if owner_node == _work_owner and is_instance_valid(_work_bar):
		var amount := clampf(fraction, 0.0, 1.0) * _work_bar.max_value
		_work_bar.value = floorf(amount / _work_bar.step) * _work_bar.step

func end_timed_work(owner_node: Node) -> void:
	if owner_node != _work_owner: return
	_work_owner = null
	if is_instance_valid(_work_bar): _work_bar.hide()
	_show_interaction_prompt(_available_after_work)
	_available_after_work = {}

func set_prompt(text: String) -> void:
	raw_prompt = text
	var clean := _format_input_text(text.strip_edges())
	if clean.begins_with("E  "):
		clean = "[E]  " + clean.trim_prefix("E  ")
	elif clean.begins_with("E - "):
		clean = "[E]  " + clean.trim_prefix("E - ")
	if prompt_label.text != clean:
		prompt_label.text = clean
	prompt_label.visible = raw_prompt != "" and not _gameplay_surface_blocked()
	if prompt_back != null:
		prompt_back.visible = prompt_label.visible
	_refresh_touch_message_visibility()

func set_interaction_prompt(model: Dictionary) -> void:
	if is_instance_valid(_work_owner):
		# Input-device changes re-submit the visible prompt. Keep the latest
		# genuine world target so its current binding returns when work ends.
		if not model.get("timed_work", false): _available_after_work = model.duplicate(true)
		return
	_show_interaction_prompt(model)

func _show_interaction_prompt(model: Dictionary) -> void:
	var changed_model := model != _interaction_prompt_model
	_interaction_prompt_model = model.duplicate(true)
	if changed_model:
		interaction_prompt_changed.emit(_interaction_prompt_model.duplicate(true))
	if model.is_empty():
		set_prompt("")
		return
	var fallback := str(model.get("fallback_text", model.get("fallback", model.get("text", ""))))
	if not bool(model.get("available", true)):
		set_prompt(fallback if fallback != "" else str(model.get("subject", "")))
		return
	var binding := str(model.get("binding", ""))
	if input_source != null and input_source.has_method("describe_action"):
		var descriptor: Dictionary = input_source.describe_action("interact")
		binding = str(descriptor.get("binding", binding))
	if input_device == "touch":
		binding = ""
	var key_label := "[" + binding + "] " if binding != "" else ""
	var authored := str(model.get("action_text", "")).strip_edges()
	if not authored.is_empty():
		set_prompt(key_label + authored)
		return
	var verb := str(model.get("verb", ""))
	var subject := str(model.get("subject", ""))
	if verb == "":
		set_prompt(fallback)
		return
	set_prompt("%s%s%s" % [key_label, verb, " " + subject if subject != "" else ""])

func get_interaction_prompt_model() -> Dictionary:
	return _interaction_prompt_model.duplicate(true)

func set_tracker(text: String) -> void:
	if _tracker_source == text:
		return
	_tracker_source = text
	_refresh_story_focus()

func set_navigation_model(model: Dictionary) -> void:
	if model == _navigation_model:
		return
	_navigation_model = model.duplicate(true)
	_refresh_story_focus()

func _refresh_story_focus() -> void:
	if tracker_title_label == null:
		return
	var formatted := _format_tracker_text(_tracker_source)
	var lines: PackedStringArray = formatted.split("\n", false)
	var story_title := str(lines[0]).to_upper() if not lines.is_empty() else "THE ROAD AHEAD"
	var category := str(_navigation_model.get("category","")).to_upper()
	if not category.is_empty(): story_title = category + " · " + story_title
	var action := str(_navigation_model.get("action", ""))
	if action == "":
		action = str(lines[1]) if lines.size() > 1 else "Consult your journal for the next known lead."
	var changed_reading_size := tracker_title_label.text != story_title or tracker_label.text != action
	tracker_title_label.text = story_title
	tracker_label.text = action
	tracker_label.tooltip_text = action
	tracker_caption_label.text = "Next step"
	tracker_footer_label.text = "%s  JOURNAL" % _action_label("open_inventory")
	var route := route_caption(false)
	var shown_route := route_caption(bool(_layout_policy.get("compact", false)))
	var captions_changed := tracker_route_label.text.is_empty() != shown_route.is_empty()
	tracker_route_label.text = shown_route
	var purpose := str(_navigation_model.get("purpose", ""))
	tracker_route_label.tooltip_text = route + ("\n" + purpose if purpose != "" else "")
	var work_lines: Array[String] = []
	var work: Array = _navigation_model.get("nearby_work", [])
	for index in range(mini(work.size(), 2)):
		var entry: Dictionary = work[index] if typeof(work[index]) == TYPE_DICTIONARY else {}
		var title := str(entry.get("title", ""))
		if title != "":
			work_lines.append(title)
	captions_changed = captions_changed or tracker_work_label.text.is_empty() != work_lines.is_empty()
	tracker_work_label.text = "Nearby: " + " · ".join(work_lines) if not work_lines.is_empty() else ""
	var primary := str(_navigation_model.get("primary", ""))
	if primary != "":
		compass_label.text = primary
	if changed_reading_size or captions_changed:
		_queue_responsive_layout()

func route_caption(compact: bool) -> String:
	return preload("res://scripts/views/hud_quest_tracker_layout.gd").caption(_navigation_model, compact)

func _fit_tracker_height() -> void:
	# Preserve primary reading text; secondary guidance uses the remaining room.
	_apply_hud_layout()

func set_compass(text: String) -> void:
	if _navigation_model.is_empty():
		compass_label.text = text.replace(" | ", "   ·   ")

func set_world_navigation(snapshot: Dictionary) -> void:
	if is_instance_valid(_navigation_dial):
		_navigation_dial.call("set_snapshot", snapshot)

func set_world_clock(minutes: float, phase: String, _day_count: int = 0) -> void:
	var clock_minutes: int = posmod(int(floor(minutes)), 1440)
	var text: String = "%02d:%02d · %s" % [floori(float(clock_minutes) / 60.0), clock_minutes % 60, phase.capitalize()]
	if text == _world_clock_text:
		return
	_world_clock_text = text
	if is_instance_valid(_world_clock_label):
		_world_clock_label.text = text

func _format_tracker_text(text: String) -> String:
	if text == "":
		return ""
	var lines = text.split("\n", false)
	if lines.size() <= 1:
		return text
	var title = str(lines[0]).to_upper()
	var objective = str(lines[1]).replace("- ", "").strip_edges()
	return "%s\n%s" % [title, _objective_with_verb(objective)]

func _objective_with_verb(objective: String) -> String:
	if objective.begins_with("Speak") or objective.begins_with("Follow") or objective.begins_with("Inspect") or objective.begins_with("Survive") or objective.begins_with("Return"):
		return objective
	if objective.begins_with("Investigate"):
		return "Inspect " + objective.trim_prefix("Investigate ")
	if objective.begins_with("Find"):
		return objective
	if objective.begins_with("Kill") or objective.begins_with("Defeat"):
		return "Survive: " + objective
	return objective
