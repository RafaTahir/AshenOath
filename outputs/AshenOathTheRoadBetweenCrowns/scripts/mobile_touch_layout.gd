extends RefCounted

const HudLayoutPolicy = preload("res://scripts/hud_layout_policy.gd")

static func build(canvas_size: Vector2, display: Dictionary = {}, weapon_mode: String = "sword", options: Dictionary = {}) -> Dictionary:
	var common: Dictionary = HudLayoutPolicy.resolve(canvas_size, display, 1.0, "touch")
	var unit: float = maxf(float(common.get("unit_scale", 1.0)), 0.001)
	var safe: Rect2 = common.get("safe_rect", Rect2(Vector2.ZERO, canvas_size))
	var shown: Vector2 = common.get("display_size", canvas_size)
	var usable: Vector2 = common.get("display_usable_size", safe.size / unit)
	var landscape: bool = shown.x / maxf(shown.y, 1.0) >= 1.28
	var compact: bool = usable.x < 620.0 or usable.y < 360.0
	var playable: bool = bool(common.get("valid", false)) and usable.x >= 230.0 and usable.y >= 148.0
	var mirrored := bool(options.get("touch_left_handed", false))
	var size_factor := clampf(float(options.get("touch_button_scale", 1.0)), 1.0, 1.15)
	var nav_radius := 24.0 * size_factor
	var actions: Array[Dictionary] = []
	var reserved: Array[Rect2] = []
	var nav_center := Vector2(safe.end.x - (nav_radius + 8.0) * unit, safe.position.y + (nav_radius + 8.0) * unit)
	_add_button(actions, reserved, safe, mirrored, "pause", "MENU", nav_center, nav_radius * unit)
	var move_width := safe.size.x * 0.5
	var controls_width := 192.0
	var controls_height := 118.0
	var move_center := Vector2(safe.position.x + 70.0 * unit, safe.end.y - 69.0 * unit)
	var move_region: Rect2 = Rect2()
	var look_region: Rect2 = Rect2()
	var center_rect := Rect2()
	var prompt_rect := Rect2()
	var message_rect := Rect2()
	var controls_rect := Rect2()
	var shared_message_prompt: bool = false
	if playable:
		var spacing := 2.0 * nav_radius + 8.0
		var bottom := safe.end.y - (nav_radius + 8.0 + (10.0 if bool(options.get("touch_raise_buttons", false)) else 0.0)) * unit
		var edge := safe.end.x - (nav_radius + 10.0) * unit
		var lower := Vector2(edge, bottom)
		var primary := lower - Vector2(spacing * unit, 0.0)
		var upper := lower - Vector2(0.0, spacing * unit)
		var in_combat := bool(options.get("combat", false))
		var attack := "fire_bow" if weapon_mode == "bow" else str(options.get("touch_primary", "light_attack"))
		var label := str({"fire_bow": "DRAW", "light_attack": "STRIKE", "heavy_attack": "HEAVY", "oathfire_beam": "OATH"}.get(attack, "STRIKE"))
		_add_button(actions, reserved, safe, mirrored, attack, label, primary, nav_radius * unit)
		if in_combat:
			_add_button(actions, reserved, safe, mirrored, "dodge", "DODGE", lower, nav_radius * unit)
			if weapon_mode != "bow":
				_add_button(actions, reserved, safe, mirrored, "block", "GUARD", upper, nav_radius * unit)
			elif bool(options.get("touch_show_controls", false)) and upper.y - nav_center.y >= (2.0 * nav_radius + 8.0) * unit:
				# Optional independent sighting uses the sword guard slot.
				# The quiet HUD keeps its single drag-to-draw action.
				_add_button(actions, reserved, safe, mirrored, "aim_bow", "AIM", upper, nav_radius * unit)
		if bool(options.get("touch_pin_jump", false)):
			_add_button(actions, reserved, safe, mirrored, "jump", "JUMP", primary - Vector2(spacing * unit, 0.0), nav_radius * unit)
		move_region = Rect2(safe.position, Vector2(move_width, safe.size.y))
		look_region = Rect2(safe.position + Vector2(move_width, 0), Vector2(safe.size.x - move_width, safe.size.y))
		controls_rect = Rect2(safe.end - Vector2(controls_width, controls_height) * unit, Vector2(controls_width, controls_height) * unit)
		center_rect = Rect2(safe.position, safe.size)
		var text_width := minf(340.0 * unit, safe.size.x * 0.54)
		var prompt_height := 53.0 * unit
		prompt_rect = Rect2(Vector2(safe.get_center().x - text_width * 0.5, safe.end.y - 72.0 * unit), Vector2(text_width, prompt_height))
		message_rect = Rect2(Vector2(prompt_rect.position.x, safe.position.y + 55.0 * unit), Vector2(text_width, 62.0 * unit))
		# The HUD and touch input build this rectangle independently. Reserve
		# either handedness, the raised row and the largest optional jump target.
		var max_radius := 24.0 * 1.15
		var hit_slop := 4.0
		var edge_column := (10.0 + 2.0 * max_radius + hit_slop + 4.0) * unit
		var full_row := edge_column + (4.0 * max_radius + 16.0) * unit
		if prompt_rect.position.x - safe.position.x < full_row:
			var corridor_width := safe.size.x - 2.0 * full_row
			if corridor_width >= text_width - 12.0 * unit:
				prompt_rect.size.x = corridor_width
			else:
				prompt_rect.position.y = safe.end.y - (8.0 + 10.0 + 2.0 * max_radius + hit_slop + 2.0) * unit - prompt_height
				prompt_rect.size.x = minf(text_width, safe.size.x - 2.0 * edge_column)
			prompt_rect.position.x = safe.get_center().x - prompt_rect.size.x * 0.5
		shared_message_prompt = prompt_rect.intersects(message_rect)
		if bool(options.get("interact", false)):
			# The actual text is the control. Its displayed rect is shared with the HUD.
			actions.push_front({"id": "interact", "label": "", "center": prompt_rect.get_center(), "radius": 24.0 * unit, "rect": prompt_rect})
	if mirrored:
		move_center.x = safe.end.x - (move_center.x - safe.position.x)
		move_region.position.x = safe.end.x - (move_region.end.x - safe.position.x)
		look_region.position.x = safe.end.x - (look_region.end.x - safe.position.x)
	return {
		"valid": bool(common.get("valid", false)), "safe_rect": safe, "unit_scale": unit,
		"display_size": shown, "display_usable_size": usable, "landscape": landscape,
		"playable": playable, "compact": compact, "reason": "" if playable else "More visible screen space is needed for touch play", "weapon_mode":weapon_mode,
		"actions": actions, "move_center": move_center, "move_radius": 32.0 * unit,
		"move_travel": 32.0 * unit, "move_knob_radius": 12.0 * unit,
		"move_region": move_region, "look_region": look_region, "reserved_rects": reserved,
		"controls_rect":controls_rect, "center_rect":center_rect, "prompt_rect":prompt_rect, "message_rect":message_rect,
		"shared_message_prompt": shared_message_prompt,
		"bottom_reserved_display": controls_height if playable else 0.0
	}

static func _add_button(actions: Array[Dictionary], reserved: Array[Rect2], safe: Rect2, mirrored: bool, id: String, label: String, at: Vector2, radius: float) -> void:
	var center := at
	if mirrored:
		center.x = safe.end.x - (at.x - safe.position.x)
	actions.append({"id": id, "label": label, "center": center, "radius": radius})
	reserved.append(Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0))
