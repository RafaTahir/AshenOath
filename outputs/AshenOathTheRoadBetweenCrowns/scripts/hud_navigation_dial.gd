extends Control

## A north-up local schematic. Geometry and marker knowledge come from the
## gameplay coordinator; this surface invents neither terrain nor discoveries.
var _snapshot: Dictionary = {}
var _high_contrast := false
var _background: DrawLayer
var _frame: DrawLayer

class DrawLayer extends Control:
	var painter: Callable
	func _draw() -> void:
		if painter.is_valid():
			painter.call(self)

func _ready() -> void:
	accessibility_name = "Navigation dial"
	_describe_destinations()
	focus_mode = Control.FOCUS_NONE
	_background = DrawLayer.new()
	_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_background.show_behind_parent = true
	_background.painter = _draw_background
	add_child(_background)
	_frame = DrawLayer.new()
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.painter = _draw_frame
	add_child(_frame)
	resized.connect(_invalidate_layout)
	_invalidate_layout()

func _invalidate_layout() -> void:
	if is_instance_valid(_background):
		_background.queue_redraw()
	if is_instance_valid(_frame):
		_frame.queue_redraw()
	queue_redraw()

func set_snapshot(snapshot: Dictionary) -> void:
	if snapshot == _snapshot:
		return
	var background_changed: bool = snapshot.get("player_xz") != _snapshot.get("player_xz") \
		or snapshot.get("radius_m") != _snapshot.get("radius_m") \
		or snapshot.get("spatial_revision") != _snapshot.get("spatial_revision") \
		or snapshot.get("terrain") != _snapshot.get("terrain")
	if snapshot.get("terrain") is Array and snapshot.terrain.is_read_only():
		_snapshot = snapshot.duplicate()
		_snapshot["markers"] = snapshot.get("markers", []).duplicate(true)
	else:
		_snapshot = snapshot.duplicate(true)
	_describe_destinations()
	if background_changed and is_instance_valid(_background):
		_background.queue_redraw()
	queue_redraw()

func _describe_destinations() -> void:
	var lines := PackedStringArray()
	var zone := str(_snapshot.get("zone_label", "")).strip_edges()
	if not zone.is_empty(): lines.append(zone)
	if _snapshot.get("player_xz") is Vector2:
		for item: Variant in _snapshot.get("markers", []):
			if not item is Dictionary or not item.get("position") is Vector2 or not (item.position as Vector2).is_finite(): continue
			var label := str(item.get("label", "")).strip_edges()
			if label.is_empty(): continue
			if bool(item.get("also_pinned", false)):
				var visit := str(item.get("pinned_label", "")).strip_edges()
				if visit.is_empty() or visit == label:
					lines.append("Tracked and pinned · " + label)
				else:
					lines.append("Tracked · " + label)
					var shared := "same passage" if item.get("kind", "") == "passage" else "same place"
					lines.append("Pinned visit · %s (%s)" % [visit, shared])
			elif bool(item.get("pinned", false)):
				lines.append("Pinned visit · " + label)
			else:
				lines.append("Tracked · " + label)
	var description := "\n".join(lines)
	if tooltip_text != description: tooltip_text = description
	if accessibility_description != description: accessibility_description = description
	# Permit a desktop hover without taking focus or consuming play input.
	mouse_filter = Control.MOUSE_FILTER_IGNORE if description.is_empty() else Control.MOUSE_FILTER_PASS

func set_high_contrast(enabled: bool) -> void:
	if _high_contrast == enabled:
		return
	_high_contrast = enabled
	_invalidate_layout()

func _draw_background(canvas: Control) -> void:
	var span: float = minf(size.x, size.y)
	if span < 24.0:
		return
	var scale: float = span / 170.0
	var center: Vector2 = size * 0.5
	var radius: float = span * 0.5 - 12.0 * scale
	var silver: Color = Color(0.91, 0.93, 0.89) if _high_contrast else Color(0.64, 0.66, 0.61)
	var brass: Color = Color(1.0, 0.83, 0.37) if _high_contrast else Color(0.66, 0.53, 0.30)
	canvas.draw_circle(center + Vector2(0, 3.0 * scale), radius + 9.0 * scale, Color(0, 0, 0, 0.48))
	canvas.draw_circle(center, radius + 7.0 * scale, Color(0.045, 0.049, 0.044, 0.97))
	canvas.draw_circle(center, radius, Color(0.045, 0.058, 0.046, 0.97))
	var clip: PackedVector2Array = _circle_polygon(center, radius)
	var has_position: bool = not _snapshot.is_empty() and _snapshot.get("player_xz") is Vector2
	if has_position:
		var player: Vector2 = _snapshot.get("player_xz", Vector2.ZERO)
		var metres: float = maxf(float(_snapshot.get("radius_m", 22.0)), 1.0)
		var factor: float = radius / metres
		var extent := Vector2.ONE * metres
		var visible_ground := Rect2(player - extent, extent * 2.0)
		for raw_shape: Variant in _snapshot.get("terrain", []):
			if not raw_shape is Dictionary:
				continue
			var bounds: Variant = raw_shape.get("bounds_xz")
			if bounds is Rect2 and not visible_ground.intersects(bounds, true): continue
			var raw_points: Variant = raw_shape.get("points", PackedVector2Array())
			if not raw_points is PackedVector2Array or raw_points.size() < 3:
				continue
			var projected: PackedVector2Array = PackedVector2Array()
			for point: Vector2 in raw_points:
				projected.append(center + (point - player) * factor)
			var kind: String = str(raw_shape.get("kind", "ground"))
			var color: Color = _terrain_color(kind)
			for polygon: PackedVector2Array in Geometry2D.intersect_polygons(projected, clip):
				if polygon.size() < 3 or Geometry2D.triangulate_polygon(polygon).is_empty():
					continue
				canvas.draw_colored_polygon(polygon, color)
				if kind in ["bridge", "obstacle"]:
					var outline: PackedVector2Array = polygon.duplicate()
					outline.append(polygon[0])
					canvas.draw_polyline(outline, Color(0.66, 0.63, 0.46, 0.65) if kind == "bridge" else Color(0.37, 0.38, 0.31, 0.8), maxf(0.75, scale), true)

func _draw_frame(canvas: Control) -> void:
	var span: float = minf(size.x, size.y)
	if span < 24.0:
		return
	var scale: float = span / 170.0
	var center: Vector2 = size * 0.5
	var radius: float = span * 0.5 - 12.0 * scale
	var silver: Color = Color(0.91, 0.93, 0.89) if _high_contrast else Color(0.64, 0.66, 0.61)
	var brass: Color = Color(1.0, 0.83, 0.37) if _high_contrast else Color(0.66, 0.53, 0.30)
	canvas.draw_arc(center, radius, 0, TAU, 96, brass, maxf(1.0, 1.2 * scale), true)
	canvas.draw_arc(center, radius + 5.0 * scale, 0, TAU, 96, silver, maxf(1.0, 1.5 * scale), true)
	for index: int in range(24):
		var angle: float = TAU * float(index) / 24.0 - PI * 0.5
		var direction: Vector2 = Vector2(cos(angle), sin(angle))
		var length: float = 5.0 if index % 6 == 0 else 2.0
		canvas.draw_line(center + direction * (radius + 1.0 * scale), center + direction * (radius + length * scale), silver, maxf(0.8, scale), true)
	var font: Font = ThemeDB.fallback_font
	var font_size: int = maxi(10, int(12.0 * scale))
	var north_width: float = font.get_string_size("N", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var north_position: Vector2 = center + Vector2(-north_width * 0.5, -radius - 1.0 * scale)
	canvas.draw_circle(center + Vector2(0, -radius - 5.0 * scale), 8.0 * scale, Color(0.045, 0.049, 0.044, 1.0))
	canvas.draw_string(font, north_position, "N", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, silver)

func _draw() -> void:
	var span: float = minf(size.x, size.y)
	if span < 24.0:
		return
	var scale: float = span / 170.0
	var center: Vector2 = size * 0.5
	var radius: float = span * 0.5 - 12.0 * scale
	var silver: Color = Color(0.91, 0.93, 0.89) if _high_contrast else Color(0.64, 0.66, 0.61)
	var brass: Color = Color(1.0, 0.83, 0.37) if _high_contrast else Color(0.66, 0.53, 0.30)
	if not _snapshot.is_empty() and _snapshot.get("player_xz") is Vector2:
		var player: Vector2 = _snapshot.player_xz
		var factor: float = radius / maxf(float(_snapshot.get("radius_m", 22.0)), 1.0)
		var primary := Vector2.INF
		var pin := {}
		for marker: Variant in _snapshot.get("markers", []):
			if not marker is Dictionary or not marker.get("position") is Vector2 or not (marker.position as Vector2).is_finite(): continue
			if bool(marker.get("pinned", false)) and not bool(marker.get("also_pinned", false)):
				pin = marker
			else:
				primary = _draw_marker(marker, center, radius, player, factor, scale, brass)
		if not pin.is_empty(): _draw_marker(pin, center, radius, player, factor, scale, brass, primary)
		var forward: Vector2 = _snapshot.get("player_forward", Vector2.UP)
		if forward.length_squared() < 0.001:
			forward = Vector2.UP
		forward = forward.normalized()
		var side: Vector2 = Vector2(-forward.y, forward.x)
		var arrow: PackedVector2Array = PackedVector2Array([center + forward * 8.0 * scale, center - forward * 5.0 * scale + side * 5.0 * scale, center - forward * 2.0 * scale, center - forward * 5.0 * scale - side * 5.0 * scale])
		draw_circle(center, 10.0 * scale, Color(0.025, 0.029, 0.025, 0.7))
		draw_colored_polygon(arrow, Color(0.96, 0.95, 0.86))

func _terrain_color(kind: String) -> Color:
	var colors: Dictionary = {
		"ground": Color(0.18, 0.205, 0.145, 1.0),
		"road": Color(0.36, 0.315, 0.20, 1.0),
		"water": Color(0.085, 0.17, 0.18, 1.0),
		"bridge": Color(0.48, 0.39, 0.25, 1.0),
		"obstacle": Color(0.09, 0.10, 0.078, 1.0)
	}
	var color: Color = colors.get(kind, colors["ground"])
	if _high_contrast and kind in ["road", "bridge"]:
		color = color.lightened(0.2)
	return color

func _circle_polygon(center: Vector2, radius: float) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for index: int in range(64):
		var angle: float = TAU * float(index) / 64.0
		points.append(center + Vector2(cos(angle), sin(angle)) * radius)
	return points

func _draw_marker(marker: Dictionary, center: Vector2, radius: float, player: Vector2, factor: float, scale: float, brass: Color, primary: Vector2 = Vector2.INF) -> Vector2:
	var position: Vector2 = marker.position
	var offset := (position - player) * factor
	var rim := maxf(radius - 9.0 * scale, 1.0)
	var off_map := offset.length() > rim
	var anchor := center + offset.limit_length(rim)
	var bearing := offset.normalized() if not offset.is_zero_approx() else Vector2.UP
	var up := bearing if off_map else Vector2.UP
	var right := Vector2(-up.y, up.x)
	var shared := bool(marker.get("also_pinned", false))
	var pin := bool(marker.get("pinned", false)) or shared
	var shown := _clear_marker_point(anchor, center, rim, bearing, primary, scale)
	var backing := Color("#121713")
	if not shown.is_equal_approx(anchor):
		# Both symbols retain their true locations or outward bearings even
		# when they need space around Kael or another destination at the rim.
		var start := anchor
		if primary.is_finite() and primary.distance_to(anchor) < 7.0 * scale:
			start = anchor.move_toward(shown, 9.0 * scale)
		draw_line(start, shown, backing, maxf(2.0, 3.0 * scale), true)
		draw_line(start, shown, Color("#c5c9ae"), maxf(1.0, 1.15 * scale), true)
	draw_circle(shown, (8.2 if shared else 7.1) * scale, backing)
	var passage := str(marker.get("kind", "")) == "passage"
	if pin:
		var ink := Color("#f0ffff") if _high_contrast else Color("#98d9ce")
		var ribbon_scale := scale * (1.16 if shared else 1.0)
		var outline := PackedVector2Array()
		if off_map:
			# Hollow arrow with a notched tail. The tracked route keeps its
			# filled triangular point, even when both use the same passage.
			outline.append(shown + up * 6.8 * ribbon_scale)
			outline.append(shown + (right * 5.8 - up * 4.8) * ribbon_scale)
			outline.append(shown - up * 2.1 * ribbon_scale)
			outline.append(shown + (-right * 5.8 - up * 4.8) * ribbon_scale)
		else:
			outline.append(shown + (-right * 4.8 + up * 5.9) * ribbon_scale)
			outline.append(shown + (right * 4.8 + up * 5.9) * ribbon_scale)
			outline.append(shown + (right * 4.8 - up * 5.8) * ribbon_scale)
			outline.append(shown - up * 2.8 * ribbon_scale)
			outline.append(shown + (-right * 4.8 - up * 5.8) * ribbon_scale)
		outline.append(outline[0])
		draw_polyline(outline, ink, maxf(1.35, 1.7 * scale), true)
		if not shared:
			if passage and not off_map: draw_circle(shown, 1.45 * scale, ink)
			return shown
	var glyph_scale := (0.59 if shared else 1.0) * scale
	var middle := shown + up * (1.2 * scale if shared else 0.0)
	var points := PackedVector2Array()
	if off_map:
		points.append(middle + up * 6.0 * glyph_scale)
		points.append(middle + (right * 4.0 - up * 4.0) * glyph_scale)
		points.append(middle + (-right * 4.0 - up * 4.0) * glyph_scale)
	else:
		points = PackedVector2Array([middle + up * 5.0 * glyph_scale, middle + right * 5.0 * glyph_scale, middle - up * 5.0 * glyph_scale, middle - right * 5.0 * glyph_scale])
	draw_colored_polygon(points, brass.lightened(0.2))
	if passage and not off_map: draw_circle(middle, 1.8 * glyph_scale, backing)
	return shown

func _clear_marker_point(anchor: Vector2, center: Vector2, rim: float, bearing: Vector2, primary: Vector2, scale: float) -> Vector2:
	var clearance := 18.0 * scale
	if anchor.distance_to(center) < clearance:
		var outside_player := center + bearing * clearance
		if not primary.is_finite() or outside_player.distance_to(primary) >= clearance: return outside_player
	elif not primary.is_finite() or anchor.distance_to(primary) >= clearance:
		return anchor
	# Prefer a shift along the same bearing. Only nearby, separate markers
	# need the side alternatives. The leader stays attached to the true point.
	var radial := -bearing if anchor.distance_to(center) > rim * 0.65 else bearing
	var side := Vector2(-radial.y, radial.x)
	for direction: Vector2 in [radial, -radial, side, -side]:
		var point := center + (anchor - center + direction * (clearance + 1.0 * scale)).limit_length(rim)
		if point.distance_to(center) >= clearance and (not primary.is_finite() or point.distance_to(primary) >= clearance):
			return point
	return anchor
