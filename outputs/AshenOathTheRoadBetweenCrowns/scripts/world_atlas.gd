extends VBoxContainer

const Manifest = preload("res://scripts/world_sector_manifest.gd")
const Routes = preload("res://scripts/story_route_catalog.gd")
var current := ""
var next_on_route := ""
var _selected := ""
var _visit: Dictionary = {}
var _quests: Variant
var _story: Variant
var discovered: Dictionary = {}
var guidance: Label
var detail: Label
var chart := preload("res://scripts/views/atlas_route_chart.gd").new()
var scroll: ScrollContainer
var model: Dictionary
var _guidance_scroll := ScrollContainer.new()
var _guidance_limit := 128.0
var _legend := Label.new()
var _atlas_bar := HFlowContainer.new()
var _detail_scroll: ScrollContainer

func configure(zone: String, known: Dictionary, revision: int = 1, navigation: Dictionary = {}, quests: Variant = null, story: Variant = null, visit_entry: Dictionary = {}) -> void:
	current = Manifest.canonical(zone)
	_quests = quests
	_story = story
	discovered = known.duplicate()
	discovered[current] = true
	model = Manifest.atlas(revision)
	next_on_route = str(navigation.get("next_zone", ""))
	_visit = _mapped_visit(visit_entry, navigation)
	add_child(_atlas_bar)
	_add_map_shortcut("My location", current)
	if not next_on_route.is_empty() and next_on_route != current and model.positions.has(next_on_route):
		_add_map_shortcut("Next on route", next_on_route)
	if not _visit.is_empty():
		_add_map_shortcut("Pinned visit", str(_visit.zone), "pinned_visit", str(_visit.summary))
	_legend.text = "Solid passage · Dashed legacy journey"
	_legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_legend.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_atlas_bar.add_child(_legend)
	guidance = Label.new()
	guidance.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	guidance.add_theme_color_override("font_color", Color("#efd7a2"))
	guidance.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_guidance_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_guidance_scroll)
	_guidance_scroll.add_child(guidance)
	_guidance_scroll.set_meta("navigation_key", "atlas:guidance")
	_guidance_scroll.set_meta("navigation_scroll", "atlas:guidance")
	_guidance_scroll.gui_input.connect(_scroll_reading.bind(_guidance_scroll, guidance))
	guidance.minimum_size_changed.connect(_fit_guidance)
	if str(navigation.get("scope", "exploration")) != "exploration":
		var lines := PackedStringArray()
		var heading := "quest_title" if navigation.get("scope") == "destination" and navigation.get("quest_title", "") != "" else "action"
		for field: String in [heading, "route_hint"]:
			var value := str(navigation.get(field, "")).strip_edges()
			if value != "" and value not in lines:
				lines.append(value)
		var landmark := str(navigation.get("landmark", ""))
		if landmark != "":
			lines.append("Landmark · " + landmark)
		guidance.text = "\n".join(lines)
	if not _visit.is_empty():
		if not guidance.text.is_empty():
			guidance.text = "Tracked quest · " + guidance.text + "\n\n"
		guidance.text += str(_visit.summary)
	_guidance_scroll.accessibility_name = "Atlas guidance"
	_guidance_scroll.accessibility_description = guidance.text
	_guidance_scroll.visible = guidance.text != ""
	_fit_guidance()
	scroll = ScrollContainer.new(); scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL; scroll.follow_focus = true; add_child(scroll)
	scroll.add_child(chart)
	chart.location_selected.connect(_select)
	chart.configure(model, current, discovered, next_on_route, _visit)
	var focus: Button = chart.buttons.get(current)
	_detail_scroll = ScrollContainer.new(); _detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; _detail_scroll.custom_minimum_size.y = 88; add_child(_detail_scroll)
	detail = Label.new(); detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _detail_scroll.add_child(detail)
	_detail_scroll.set_meta("navigation_key", "atlas:route_details")
	_detail_scroll.set_meta("navigation_scroll", "atlas:route_details")
	_detail_scroll.accessibility_name = "Selected place"
	_detail_scroll.gui_input.connect(_scroll_reading.bind(_detail_scroll, detail))
	detail.minimum_size_changed.connect(_fit_details)
	_detail_scroll.resized.connect(_fit_details)
	_select(current)
	if focus != null: scroll.call_deferred("ensure_control_visible",focus)

func _mapped_visit(entry: Dictionary, navigation: Dictionary) -> Dictionary:
	var zone := Manifest.canonical(str(entry.get("destination_zone", "")))
	var action := str(entry.get("action", "")).strip_edges()
	if entry.get("status") != "underway" or not str(entry.get("id", "")).begins_with("visit:") or not model.positions.has(zone) or action.is_empty(): return {}
	var destination := Routes.zone_name(zone)
	var place := str(entry.get("route_hint", "")).strip_edges()
	if place.is_empty():
		place = destination
	elif not place.contains(destination):
		place = destination + " · " + place
	var summary := "Pinned visit · %s\n%s\n%s" % [str(entry.title), place, action]
	var shares_quest := str(navigation.get("scope", "exploration")) != "exploration" and Manifest.canonical(str(navigation.get("destination_zone", ""))) == zone
	return {"zone":zone, "summary":summary, "shares_quest":shares_quest}

func apply_layout(policy: Dictionary) -> void:
	var unit := float(policy.get("unit_scale", 1.0))
	var font_size := int(policy.fonts.caption)
	_legend.add_theme_font_size_override("font_size", font_size)
	guidance.add_theme_font_size_override("font_size", font_size)
	detail.add_theme_font_size_override("font_size", font_size)
	var short_screen := float(policy.display_usable_size.y) < 420.0
	_legend.visible = not short_screen and not bool(policy.get("compact", false))
	for child in _atlas_bar.get_children():
		if child is Button:
			child.add_theme_font_size_override("font_size", font_size)
	_guidance_limit = float(policy.journal.reader_height) * 0.38
	_fit_guidance()
	_detail_scroll.custom_minimum_size.y = minf((72.0 if short_screen else 116.0) * unit, float(policy.journal.reader_height) * 0.39)
	chart.apply_layout(unit, font_size)

func _fit_guidance() -> void:
	var height := guidance.get_combined_minimum_size().y
	_guidance_scroll.custom_minimum_size.y = minf(height, _guidance_limit)
	_guidance_scroll.focus_mode = Control.FOCUS_ALL if height > _guidance_limit else Control.FOCUS_NONE

func _add_map_shortcut(title: String, id: String, key: String = "", description: String = "") -> void:
	var button := Button.new()
	button.text = title
	button.tooltip_text = "Center map on " + Routes.zone_name(id)
	button.accessibility_name = title + " · " + Routes.zone_name(id)
	button.accessibility_description = description if not description.is_empty() else button.tooltip_text
	if not description.is_empty(): button.tooltip_text += "\n" + description
	button.set_meta("navigation_key", "atlas:shortcut:" + (key if not key.is_empty() else id))
	button.pressed.connect(_center_place.bind(id))
	_atlas_bar.add_child(button)

func _center_place(id: String) -> void:
	var button: Button = chart.buttons.get(id)
	if button == null:
		return
	button.grab_focus()
	var offset := button.get_rect().get_center() - scroll.size * 0.5
	scroll.scroll_horizontal = roundi(offset.x)
	scroll.scroll_vertical = roundi(offset.y)

func focus_current() -> void:
	var target: Button = chart.buttons.get(current)
	if target != null: target.grab_focus()

func _select(id: String) -> void:
	if id == _selected or not is_instance_valid(detail):
		return
	_selected = id
	var status := "Visited" if discovered.has(id) else "Unvisited"
	if id == current:
		status = "You are here"
	if id == next_on_route:
		status += " · Next on your route"
	var pinned: bool = _visit.get("zone", "") == id
	if pinned and _visit.shares_quest: status += " · Tracked quest destination"
	var lines := PackedStringArray(["%s · %s" % [Routes.zone_name(id), status]])
	if pinned: lines.append(str(_visit.summary))
	if model.get("districts", {}).has(id):
		lines.append("District of Greyfen")
	if model.get("phases", {}).has(id):
		lines.append("Greyfen's civic assembly")
	var outward := PackedStringArray()
	for link: Dictionary in model.links:
		var other := ""
		if str(link.source) == id:
			other = str(link.target)
		elif str(link.target) == id and bool(link.get("return", false)):
			other = str(link.source)
		if other.is_empty():
			continue
		var destination := Routes.zone_name(other)
		var edge := Manifest.connection_between(id, other)
		if edge.is_empty():
			edge = Manifest.edge_between(id, other)
		var direction := str(edge.get("id", ""))
		if direction in ["north", "south", "east", "west"]:
			destination = direction.capitalize() + " · " + destination
		var landmark := Manifest.road_landmark(id, other)
		if not landmark.is_empty():
			var name_on_road := str(landmark.name)
			if name_on_road.begins_with("The "):
				name_on_road = "the " + name_on_road.substr(4)
			destination += " via " + name_on_road
		if bool(link.journey):
			destination += " (legacy journey)"
		if id == current and _story != null and _quests != null and not edge.is_empty() and not Manifest.edge_available(edge, _quests, _story):
			destination += " (closed for now)"
		if id == current and other == next_on_route:
			outward.insert(0, "Next on your route · " + destination)
		else:
			outward.append(destination)
	if not outward.is_empty():
		lines.append("Routes from here")
		lines.append_array(outward)
		lines.append("Some passages open later in the story.")
	else:
		lines.append("No outward passage marked.")
	detail.text = "\n".join(lines)
	_detail_scroll.accessibility_description = detail.text
	_detail_scroll.scroll_vertical = 0
	_fit_details.call_deferred()

func _fit_details() -> void:
	_detail_scroll.focus_mode = Control.FOCUS_ALL if detail.get_combined_minimum_size().y > _detail_scroll.size.y else Control.FOCUS_NONE

func _scroll_reading(event: InputEvent, pane: ScrollContainer, words: Label) -> void:
	if not pane.has_focus(): return
	var line := float(words.get_theme_font_size("font_size") * 2)
	var page := maxf(line, pane.size.y - line)
	var before := pane.scroll_vertical
	if event.is_action_pressed("ui_page_down", true):
		pane.scroll_vertical += roundi(page)
	elif event.is_action_pressed("ui_page_up", true):
		pane.scroll_vertical -= roundi(page)
	elif event.is_action_pressed("ui_down", true):
		pane.scroll_vertical += roundi(line)
	elif event.is_action_pressed("ui_up", true):
		pane.scroll_vertical -= roundi(line)
	else:
		return
	if before != pane.scroll_vertical: pane.accept_event()
