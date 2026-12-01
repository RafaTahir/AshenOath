extends VBoxContainer

const Manifest = preload("res://scripts/world_sector_manifest.gd")
const Routes = preload("res://scripts/story_route_catalog.gd")
var current := ""
var discovered: Dictionary = {}
var guidance: Label
var detail: Label
var chart := preload("res://scripts/views/atlas_route_chart.gd").new()
var scroll: ScrollContainer
var model: Dictionary
var _guidance_scroll := ScrollContainer.new()
var _guidance_limit := 128.0
var _legend := Label.new()
var _detail_scroll: ScrollContainer

func configure(zone: String, known: Dictionary, revision: int = 1, navigation: Dictionary = {}) -> void:
	current = Manifest.canonical(zone)
	discovered = known.duplicate()
	discovered[current] = true
	model = Manifest.atlas(revision)
	_legend.text = "Road Atlas · Route diagram"
	add_child(_legend)
	guidance = Label.new()
	guidance.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	guidance.add_theme_color_override("font_color", Color("#efd7a2"))
	guidance.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_guidance_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_guidance_scroll)
	_guidance_scroll.add_child(guidance)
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
	_guidance_scroll.visible = guidance.text != ""
	_fit_guidance()
	scroll = ScrollContainer.new(); scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL; scroll.follow_focus = true; add_child(scroll)
	scroll.add_child(chart)
	chart.location_selected.connect(_select)
	chart.configure(model, current, discovered, str(navigation.get("next_zone", "")))
	var focus: Button = chart.buttons.get(current)
	_detail_scroll = ScrollContainer.new(); _detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; _detail_scroll.custom_minimum_size.y = 88; add_child(_detail_scroll)
	detail = Label.new(); detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _detail_scroll.add_child(detail)
	_select(current)
	if focus != null: scroll.call_deferred("ensure_control_visible",focus)

func apply_layout(policy: Dictionary) -> void:
	var unit := float(policy.get("unit_scale", 1.0))
	var font_size := int(policy.fonts.caption)
	_legend.add_theme_font_size_override("font_size", font_size)
	guidance.add_theme_font_size_override("font_size", font_size)
	detail.add_theme_font_size_override("font_size", font_size)
	var short_screen := float(policy.display_usable_size.y) < 420.0
	_legend.visible = not short_screen
	_guidance_limit = float(policy.journal.reader_height) * 0.38
	_fit_guidance()
	_detail_scroll.custom_minimum_size.y = (48.0 if short_screen else 88.0) * unit
	chart.apply_layout(unit, font_size)

func _fit_guidance() -> void:
	var height := guidance.get_combined_minimum_size().y
	_guidance_scroll.custom_minimum_size.y = minf(height, _guidance_limit)
	_guidance_scroll.focus_mode = Control.FOCUS_ALL if height > _guidance_limit else Control.FOCUS_NONE

func focus_current() -> void:
	var target: Button = chart.buttons.get(current)
	if target != null: target.grab_focus()

func _select(id: String) -> void:
	var names: Array[String] = []
	var landmarks: Array[String] = []
	for link: Dictionary in model.links:
		var other := ""
		if str(link.source) == id: other = str(link.target)
		elif str(link.target) == id and bool(link.get("return",false)): other = str(link.source)
		if other != "":
			names.append(Routes.zone_name(other) + (" (legacy journey)" if bool(link.journey) else ""))
			var landmark := Manifest.road_landmark(id, other)
			if not landmark.is_empty(): landmarks.append(str(landmark.name))
	var suffix := "Current location." if id == current else ("Visited." if discovered.has(id) else "Not yet visited; no encounters or secrets revealed.")
	if model.get("districts",{}).has(id): suffix += " A district within Greyfen, not a separate world."
	if model.get("phases",{}).has(id): suffix += " Greyfen's civic assembly, after the last witness is heard."
	detail.text = "%s | %s\nOutward routes (some story-gated): %s" % [Routes.zone_name(id),suffix,", ".join(names)]
	if not landmarks.is_empty(): detail.text += "\nRoad landmarks: " + "; ".join(landmarks)
	detail.text += "\nSolid lines are connected passages. Dashes mark the legacy return journey. Distances are schematic."
	_detail_scroll.scroll_vertical = 0
