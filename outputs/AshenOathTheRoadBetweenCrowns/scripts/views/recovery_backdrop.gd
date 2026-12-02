extends TextureRect
class_name RecoveryBackdrop

const Manifest = preload("res://scripts/world_sector_manifest.gd")
const Revision = preload("res://scripts/campaign_revision.gd")
const Routes = preload("res://scripts/story_route_catalog.gd")
const Chart = preload("res://scripts/views/atlas_route_chart.gd")
const GREYFEN = preload("res://assets_external/ui/greyfen_menu_stylized.png")
const GROUND := Color("#172024")
static var _maps: Dictionary = {}
var _map: Dictionary = {}
var _destination := ""
var _revision := 0

static func show_for(layer: Control, model: Dictionary) -> void:
	if not is_instance_valid(layer): return
	var backdrop := layer.get_node_or_null("RecoveryBackdrop") as RecoveryBackdrop
	if backdrop != null: backdrop.set_destination(model)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	resized.connect(queue_redraw)

func set_destination(model: Dictionary) -> void:
	var summary: Dictionary = model.get("summary", {}) if model.get("summary") is Dictionary else {}
	var zone := _recorded_place(summary) if bool(model.get("available", false)) else ""
	var revision := Revision.EXPANDED if zone in Revision.NEW_ZONES else Revision.LEGACY
	var recorded_revision: Variant = summary.get("campaign_revision")
	if (recorded_revision is int or recorded_revision is float) and int(recorded_revision) == Revision.EXPANDED:
		revision = Revision.EXPANDED
	if zone == _destination and revision == _revision: return
	_destination = zone
	_revision = revision
	texture = null
	_map = {}
	if not zone.is_empty():
		if not _maps.has(revision): _maps[revision] = Manifest.atlas(revision)
		var atlas: Dictionary = _maps[revision]
		if atlas.get("positions", {}).has(zone):
			_map = atlas
			# Cemetery is a Greyfen district and Assembly a phase of Greyfen.
			if zone == "greyfen" or atlas.get("districts", {}).get(zone) == "greyfen" or atlas.get("phases", {}).get(zone) == "greyfen":
				texture = GREYFEN
	queue_redraw()

static func _recorded_place(summary: Dictionary) -> String:
	if summary.has("zone_id"):
		var id: Variant = summary.zone_id
		return Manifest.canonical(id) if id is String else ""
	# Cached summaries before zone_id store the display name from this same
	# catalog. Accept an exact match only; unknown older places stay unmarked.
	var place := str(summary.get("place", ""))
	for id: String in Routes.ZONE_NAMES:
		if Routes.zone_name(id) == place: return id
	return ""

func _draw() -> void:
	if texture == null: draw_rect(Rect2(Vector2.ZERO, size), GROUND)
	if _map.is_empty() or size.x < 1.0 or size.y < 1.0: return
	var positions: Dictionary = _map.positions
	var selected := _point(positions[_destination])
	var bounds := Rect2(selected, Vector2.ZERO)
	for coords: Array in positions.values(): bounds = bounds.expand(_point(coords))
	if bounds.size.x <= 0.0 or bounds.size.y <= 0.0: return
	# Use the same fixed layout as the player's route atlas. Neighboring saves
	# move the pin across this map while the map itself stays still.
	var gutter := minf(size.x, size.y) * 0.065
	var area := Rect2(Vector2(gutter, gutter), Vector2(size.x * (0.53 if size.x > size.y else 0.90), size.y - 2.0 * gutter))
	var scale_factor := minf(area.size.x / bounds.size.x, area.size.y / bounds.size.y)
	var origin := area.get_center() - bounds.get_center() * scale_factor
	var unit := clampf(minf(size.x, size.y) / 650.0, 0.70, 1.55)
	for link: Dictionary in _map.links:
		var a := origin + _point(positions[link.source]) * scale_factor
		var b := origin + _point(positions[link.target]) * scale_factor
		if link.journey:
			draw_dashed_line(a, b, Color(Chart.JOURNEY_INK, 0.58), unit, 7.0 * unit, true)
		else:
			draw_line(a, b, Color(Chart.ROAD_INK, 0.48), unit, true)
	for coords: Array in positions.values():
		draw_circle(origin + _point(coords) * scale_factor, 2.8 * unit, Chart.ROAD_INK, true, -1.0, true)
	var pin := origin + selected * scale_factor
	draw_circle(pin, 10.0 * unit, GROUND, true, -1.0, true)
	draw_arc(pin, 10.0 * unit, 0.0, TAU, 36, Chart.TRACKED_INK, 1.8 * unit, true)
	draw_circle(pin, 4.0 * unit, Chart.TRACKED_INK, true, -1.0, true)

static func _point(coords: Array) -> Vector2:
	return Vector2(float(coords[0]), float(coords[1]))
