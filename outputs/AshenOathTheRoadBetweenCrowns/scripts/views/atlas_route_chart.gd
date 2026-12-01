extends Control

signal location_selected(id: String)

const Routes = preload("res://scripts/story_route_catalog.gd")
const ROAD_INK := Color(0.55, 0.62, 0.49, 0.8)
const JOURNEY_INK := Color(0.64, 0.50, 0.30)
const TRACKED_INK := Color("#efc36f")
const BUTTON_SIZE := Vector2(140, 52)
# Lantern Reach sits at x=25 in the schematic. Leave room for its whole button.
const LEFT_MARGIN := Vector2(50, 0)

var buttons: Dictionary = {}
var _model: Dictionary
var _current := ""
var _next := ""
var _unit := 1.0

func configure(model: Dictionary, current: String, discovered: Dictionary, next: String) -> void:
	_model = model
	_current = current
	_next = next
	for id: String in model.positions:
		var button := Button.new()
		button.text = Routes.zone_name(id)
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var status := "Visited" if discovered.has(id) else "Not yet visited"
		if id == current:
			status = "Current location"
		if id == next:
			status += " · Next on your route"
		button.tooltip_text = button.text + " · " + status
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.025, 0.04, 0.035, 0.98)
		style.border_color = Color(0.75, 0.65, 0.39) if discovered.has(id) else Color(0.25, 0.32, 0.29)
		style.set_border_width_all(3 if id == current else 1)
		if id == next:
			style.set_border_width_all(2)
			style.border_color = TRACKED_INK
		button.add_theme_stylebox_override("normal", style)
		button.pressed.connect(location_selected.emit.bind(id))
		buttons[id] = button
		add_child(button)
	apply_layout(1.0, 16)

func apply_layout(unit: float, font_size: int) -> void:
	_unit = unit
	custom_minimum_size = (Vector2(790, 1040) + LEFT_MARGIN) * unit
	for id: String in buttons:
		var point: Array = _model.positions[id]
		var center := Vector2(float(point[0]), float(point[1])) + LEFT_MARGIN
		var button: Button = buttons[id]
		button.add_theme_font_size_override("font_size", font_size)
		button.size = BUTTON_SIZE * unit
		button.position = center * unit - button.size / 2.0
	queue_redraw()

func _draw() -> void:
	var tracked: Dictionary = {}
	for link: Dictionary in _model.get("links", []):
		var source := str(link.source)
		var target := str(link.target)
		if not buttons.has(source) or not buttons.has(target):
			continue
		if (_current == source and _next == target) or (_current == target and _next == source and bool(link.get("return", false))):
			tracked = link
		else:
			_draw_passage(source, target, link, false)
	if not tracked.is_empty():
		_draw_passage(_current, _next, tracked, true)

func _draw_passage(source: String, target: String, link: Dictionary, tracked: bool) -> void:
	var start: Vector2 = buttons[source].get_rect().get_center()
	var end: Vector2 = buttons[target].get_rect().get_center()
	var ink := JOURNEY_INK if bool(link.journey) else ROAD_INK
	if tracked:
		ink = TRACKED_INK
	var width := (3.0 if tracked else 2.0) * _unit
	if bool(link.journey):
		draw_dashed_line(start, end, ink, width, 9.0 * _unit, true)
	else:
		draw_line(start, end, ink, width, true)
	if tracked or not bool(link.get("return", false)):
		var direction := start.direction_to(end)
		var tip := start.lerp(end, 0.54)
		var base := tip - direction * 11.0 * _unit
		var wing := direction.orthogonal() * 7.0 * _unit
		draw_polyline(PackedVector2Array([base + wing, tip, base - wing]), ink, width, true)
