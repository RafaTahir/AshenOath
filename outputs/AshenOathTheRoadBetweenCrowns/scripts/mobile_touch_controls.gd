extends Control

signal gameplay_layout_unavailable(reason: String)
signal gameplay_layout_reason_changed(reason: String)

const TouchLayout = preload("res://scripts/mobile_touch_layout.gd")
const MODE_AUTO := "auto"
const MODE_ON := "on"
const MODE_OFF := "off"
const RELEASE_ACTIONS := ["interact", "pause", "open_inventory", "touch_more", "target_lock", "cycle_arrow", "light_attack", "heavy_attack", "jump", "dodge"]
const ALWAYS_VISIBLE_ACTIONS := ["pause", "fire_bow", "oathfire_beam", "block", "dodge", "jump"]
const CHARGE_ACTIONS := ["fire_bow", "oathfire_beam"]
const TAP_TRAVEL := 8.0
const TAP_MS := 420

var input_router: Node
var hud: CanvasLayer
var touch_mode := MODE_AUTO
var look_sensitivity := 1.0
var force_touch_for_test := false
var touch_capable := false
var move_touch := -1
var look_touch := -1
var move_origin := Vector2.ZERO
var move_value := Vector2.ZERO
var action_touches: Dictionary = {}
var action_centers: Dictionary = {}
var action_radii: Dictionary = {}
var weapon_mode := "sword"
var _combat_controls := false
var _touch_options: Dictionary = {}
var _active_button_geometry: Dictionary = {}
var _charge_cancel: Callable
var _look_tap := ""
var _look_travel := 0.0
var _look_started := 0
var _look_origin := Vector2.ZERO
var _look_pending := Vector2.ZERO
var _guide_visible := false
var _guide_seen := false
var _web_window: JavaScriptObject
var _web_touch_callback: JavaScriptObject
var _web_dispatching := false
var _web_enabled := false
var _interaction_prompt: Dictionary = {}
var _action_targets: Dictionary = {}
var rotate_required := false
var _announced := false
var _visibility_refresh_pending := false
var _display_metrics: Dictionary = {}
var _layout: Dictionary = {}
var _actions: Array[Dictionary] = []
var _cancelled_touches: Dictionary = {}
var _down_touches: Dictionary = {}
var _cancelling := false
var _last_layout_reason := ""
var _layout_unavailable_announced := false

func _ready() -> void:
	name = "MobileTouchControls"
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_process_input(true)
	set_process(false)
	touch_capable = _detect_touch_capability()
	visibility_changed.connect(queue_redraw)
	_update_layout()

func setup(router: Node, hud_node: CanvasLayer, settings: Dictionary) -> void:
	input_router = router
	hud = hud_node
	if not input_router.input_context_changed.is_connected(_on_input_context_changed):
		input_router.input_context_changed.connect(_on_input_context_changed)
	if not input_router.transient_input_reset.is_connected(_on_transient_input_reset):
		input_router.transient_input_reset.connect(_on_transient_input_reset)
	if not input_router.device_changed.is_connected(_on_device_changed):
		input_router.device_changed.connect(_on_device_changed)
	hud.interaction_prompt_changed.connect(_on_interaction_prompt_changed)
	_on_interaction_prompt_changed(hud.get_interaction_prompt_model())
	for layer in [hud.menu_layer, hud.dialogue_layer, hud.inventory_layer, hud.loading_layer]:
		if layer != null and not layer.visibility_changed.is_connected(_on_surface_changed):
			layer.visibility_changed.connect(_on_surface_changed)
	apply_settings(settings)
	_connect_web_touch()
	if is_touch_enabled():
		input_router.activate_touch()
		hud.set_input_device("touch")
	_refresh_visibility()

func set_weapon_mode(mode: String) -> void:
	var next := "bow" if mode == "bow" else "sword"
	if weapon_mode == next:
		return
	# Preserve movement, camera ownership and prompt taps across a loadout change.
	_look_tap = ""
	for index: Variant in action_touches.keys():
		if action_touches[index] in ["fire_bow", "aim_bow", "oathfire_beam", "block"]:
			_cancel_touch(int(index))
	for action: String in ["block", "aim_bow", "oathfire_beam"]:
		input_router.cancel_virtual_action(StringName(action))
	weapon_mode = next
	_update_layout()

func set_combat_controls(enabled: bool) -> void:
	if _combat_controls != enabled:
		_combat_controls = enabled
		if not enabled:
			for index: Variant in action_touches.keys():
				if action_touches[index] in ["block", "dodge", "aim_bow"]:
					_cancel_touch(int(index))
			if input_router != null:
				input_router.cancel_virtual_action(&"aim_bow")
		_update_layout()

func set_charge_cancel_callback(callback: Callable) -> void:
	_charge_cancel = callback

func _on_interaction_prompt_changed(model: Dictionary) -> void:
	var previous := [_action_enabled("interact"), str(_interaction_prompt.get("verb", ""))]
	_interaction_prompt = model.duplicate(true)
	if previous != [_action_enabled("interact"), str(_interaction_prompt.get("verb", ""))]:
		_update_layout()
	queue_redraw()

var _applied_setting_groups: Dictionary = {}
const SettingsDelta = preload("res://scripts/settings_delta.gd")

func apply_settings(settings: Dictionary) -> void:
	if not SettingsDelta.changed(_applied_setting_groups, "touch", self, settings, ["touch_controls", "touch_look_sensitivity", "touch_show_controls", "touch_guide_seen", "touch_left_handed", "touch_fixed_stick", "touch_button_scale", "touch_button_opacity", "touch_raise_buttons", "touch_pin_jump", "touch_primary"]):
		return
	cancel_active_touches("touch_settings")
	_touch_options = settings.duplicate()
	_guide_seen = bool(settings.get("touch_guide_seen", false))
	touch_mode = str(settings.get("touch_controls", MODE_AUTO)).to_lower()
	if touch_mode not in [MODE_AUTO, MODE_ON, MODE_OFF]:
		touch_mode = MODE_AUTO
	look_sensitivity = clampf(float(settings.get("touch_look_sensitivity", 1.0)), 0.55, 1.55)
	_update_layout()
	_queue_visibility_refresh()

func set_display_metrics(metrics: Dictionary) -> void:
	if metrics == _display_metrics:
		return
	var was_landscape := bool(_layout.get("landscape", true))
	_display_metrics = metrics.duplicate(true)
	_update_layout()
	if was_landscape != bool(_layout.get("landscape", true)) or not bool(_layout.get("playable", false)):
		cancel_active_touches("display_changed")
	_queue_visibility_refresh()

func set_force_touch_for_test(enabled: bool) -> void:
	cancel_active_touches("touch_mode_changed")
	force_touch_for_test = enabled
	if enabled:
		touch_capable = true
	_update_layout()
	_queue_visibility_refresh()

func is_touch_enabled() -> bool:
	return touch_mode == MODE_ON or force_touch_for_test or (touch_mode == MODE_AUTO and touch_capable)

func _gameplay_accepts_touch() -> bool:
	return is_touch_enabled() and hud != null and not get_tree().paused and input_router != null \
		and input_router.is_gameplay_context() and not bool(hud.loading_armed) \
		and hud.loading_layer != null and not hud.loading_layer.visible \
		and hud.menu_layer != null and not hud.menu_layer.visible \
		and hud.dialogue_layer != null and not hud.dialogue_layer.visible \
		and hud.inventory_layer != null and not hud.inventory_layer.visible

func is_gameplay_visible() -> bool:
	return _gameplay_accepts_touch() and (touch_mode != MODE_AUTO or force_touch_for_test or str(input_router.active_device) == "touch")

func _connect_web_touch() -> void:
	if not OS.has_feature("web") or not bool(JavaScriptBridge.eval("typeof window.__ashenOathBindTouch === 'function'", true)):
		return
	_web_window = JavaScriptBridge.get_interface("window")
	_web_touch_callback = JavaScriptBridge.create_callback(_receive_web_touch)
	_web_window.__ashenOathBindTouch(_web_touch_callback)
	_sync_web_touch()

func _sync_web_touch() -> void:
	if _web_window == null:
		return
	var enabled := _gameplay_accepts_touch()
	if enabled != _web_enabled:
		_web_enabled = enabled
		_web_window.__ashenOathTouchGameplay = enabled

func _exit_tree() -> void:
	if _web_window != null:
		_web_window.__ashenOathTouchGameplay = false
		_web_window.__ashenOathBindTouch(null)
	_web_touch_callback = null
	_web_window = null

func _receive_web_touch(args: Array) -> void:
	if args.size() != 8:
		return
	var index := int(args[1])
	var shown := Vector2(float(args[6]), float(args[7]))
	var canvas := get_viewport_rect().size
	if minf(shown.x, shown.y) <= 0.0 or minf(canvas.x, canvas.y) <= 0.0:
		return
	var factor := minf(shown.x / canvas.x, shown.y / canvas.y)
	var position := (Vector2(float(args[2]), float(args[3])) - (shown - canvas * factor) * 0.5) / factor
	var motion := Vector2(float(args[4]), float(args[5])) / factor
	_web_dispatching = true
	match str(args[0]):
		"start": _press_touch(index, position)
		"move": _move_touch(index, position, motion)
		"end": _release_touch(index, position, false)
		"cancel": _release_touch(index, position, true)
	_web_dispatching = false

func _consume_touch() -> void:
	if not _web_dispatching:
		get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	# Compatibility for older callers; visibility is otherwise event-driven.
	_refresh_visibility()

func _queue_visibility_refresh() -> void:
	if _visibility_refresh_pending or not is_inside_tree():
		return
	_visibility_refresh_pending = true
	call_deferred("_refresh_visibility")

func _on_surface_changed() -> void:
	cancel_active_touches("touch_surface_changed")
	_layout_unavailable_announced = false
	_sync_web_touch()
	_queue_visibility_refresh()

func _on_input_context_changed(_context: String) -> void:
	_clear_touch_ownership()
	_sync_web_touch()
	if _context != "gameplay":
		_layout_unavailable_announced = false
	_queue_visibility_refresh()

func _on_transient_input_reset(_reason: String) -> void:
	_clear_touch_ownership()
	_queue_visibility_refresh()

func _on_device_changed(_device: String) -> void:
	_clear_touch_ownership()
	_publish_layout_state()
	_queue_visibility_refresh()

func _refresh_visibility() -> void:
	_visibility_refresh_pending = false
	_sync_web_touch()
	var should_show: bool = is_gameplay_visible()
	if visible != should_show:
		if not should_show:
			_clear_touch_ownership()
		visible = should_show
		if visible and not _announced:
			_announced = true
			print("MOBILE_TOUCH: ready landscape=%s viewport=%s" % [not rotate_required, get_viewport_rect().size])
	_guide_visible = should_show and not _guide_seen and bool(_layout.get("playable", false))
	queue_redraw()
	_publish_layout_state()

func gameplay_layout_reason() -> String:
	# Keep this meaningful while paused so Resume can require a usable touch
	# layout without automatically unpausing when orientation becomes usable.
	if input_router == null or str(input_router.active_device) != "touch" or not is_touch_enabled():
		return ""
	return "" if bool(_layout.get("playable", false)) else str(_layout.get("reason", "More space is needed for touch play"))

func _publish_layout_state() -> void:
	var reason: String = gameplay_layout_reason()
	if reason != _last_layout_reason:
		_last_layout_reason = reason
		gameplay_layout_reason_changed.emit(reason)
	if reason == "" or not is_inside_tree() or not is_gameplay_visible():
		_layout_unavailable_announced = false
	elif not _layout_unavailable_announced:
		_layout_unavailable_announced = true
		gameplay_layout_unavailable.emit(reason)

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_update_layout()
		_queue_visibility_refresh()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		cancel_active_touches("focus_lost")

func cancel_active_touches(reason: String) -> void:
	if _cancelling:
		return
	_cancelling = true
	_clear_touch_ownership()
	if input_router != null:
		input_router.reset_transient_input(reason)
	_cancelling = false

func _clear_touch_ownership() -> void:
	var held_actions := action_touches.values()
	for raw_index: Variant in _down_touches:
		_cancelled_touches[int(raw_index)] = true
	move_touch = -1
	look_touch = -1
	move_value = Vector2.ZERO
	_look_tap = ""
	_look_pending = Vector2.ZERO
	action_touches.clear()
	_action_targets.clear()
	_active_button_geometry.clear()
	if input_router != null:
		input_router.clear_virtual_input()
	# Dropping the virtual hold alone is indistinguishable from releasing it.
	if _charge_cancel.is_valid():
		for action: String in CHARGE_ACTIONS:
			if held_actions.has(action):
				_charge_cancel.call(action)
	queue_redraw()

func _input(event: InputEvent) -> void:
	if input_router == null or _web_enabled:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_press_touch(event.index, event.position)
		else:
			_release_touch(event.index, event.position, event.canceled)
	elif event is InputEventScreenDrag:
		_move_touch(event.index, event.position, event.relative)

func _press_touch(index: int, position: Vector2) -> void:
	touch_capable = true
	if not _gameplay_accepts_touch():
		return
	input_router.activate_touch()
	_cancelled_touches.erase(index)
	_refresh_visibility()
	if not visible:
		return
	if _owns_touch(index):
		_cancel_touch(index)
		_cancelled_touches.erase(index)
	_down_touches[index] = true
	if _guide_visible:
		_guide_visible = false
		_guide_seen = true
		if input_router.settings_manager != null:
			input_router.settings_manager.mark_touch_guide_seen()
		queue_redraw()
		# Let a player's first movement drag work. Dismissing with the other
		# thumb is never an attack or interaction.
		var move_region: Rect2 = _layout.get("move_region", Rect2())
		if move_region.has_point(position) and move_touch < 0:
			# A prompt under the guide must never capture this first drag.
			_begin_move(index, position)
		elif look_touch < 0:
			_begin_look(index, position, "")
		else:
			_cancelled_touches[index] = true
		_consume_touch()
		return
	_begin_touch(index, position)

func _release_touch(index: int, position: Vector2, cancelled: bool) -> void:
	_down_touches.erase(index)
	if _cancelled_touches.erase(index):
		if input_router.is_gameplay_context():
			_consume_touch()
	elif _owns_touch(index):
		_end_touch(index, position, cancelled)

func _move_touch(index: int, position: Vector2, relative: Vector2) -> void:
	if _cancelled_touches.has(index):
		if input_router.is_gameplay_context():
			_consume_touch()
	elif visible and is_gameplay_visible() and _owns_touch(index):
		_drag_touch(index, position, relative)

func _owns_touch(index: int) -> bool:
	return index == move_touch or index == look_touch or action_touches.has(index)

func _begin_touch(index: int, position: Vector2) -> void:
	var nearest_action := ""
	var nearest_distance := INF
	var unit: float = maxf(float(_layout.get("unit_scale", 1.0)), 0.001)
	for row: Dictionary in _actions:
		var action: String = str(row.get("id", ""))
		if row.has("rect"):
			if Rect2(row.rect).has_point(position):
				nearest_action = action
				break
			continue
		var distance: float = position.distance_to(Vector2(row.get("center", Vector2.ZERO)))
		if distance <= float(row.get("radius", 0.0)) + 4.0 * unit and distance < nearest_distance:
			nearest_action = action
			nearest_distance = distance
	if nearest_action in ["light_attack", "heavy_attack"]:
		if look_touch < 0:
			_begin_look(index, position, nearest_action)
		_consume_touch()
		return
	if nearest_action != "":
		var action := nearest_action
		if not _action_enabled(action):
			_consume_touch()
			return
		var already_held: bool = action_touches.values().has(action)
		action_touches[index] = action
		_active_button_geometry[index] = {"center": action_centers[action], "radius": action_radii[action], "origin": position}
		if action == "interact":
			_active_button_geometry[index]["rect"] = _layout.get("prompt_rect", Rect2())
			_action_targets[index] = int(_interaction_prompt.get("target_instance_id", 0))
		if not already_held and action not in RELEASE_ACTIONS:
			input_router.set_virtual_action(StringName(action), true)
		queue_redraw()
		_consume_touch()
		return
	if not bool(_layout.get("playable", false)):
		return
	var move_region: Rect2 = _layout.get("move_region", Rect2())
	var look_region: Rect2 = _layout.get("look_region", Rect2())
	if move_region.has_point(position) and move_touch < 0:
		_begin_move(index, position)
	elif look_region.has_point(position) and look_touch < 0:
		var attack := str(_touch_options.get("touch_primary", "light_attack"))
		_begin_look(index, position, attack if weapon_mode == "sword" and attack in ["light_attack", "heavy_attack"] else "")
	else:
		return
	_consume_touch()

func _begin_move(index: int, position: Vector2) -> void:
	move_touch = index
	move_origin = _move_center() if bool(_touch_options.get("touch_fixed_stick", false)) else position
	_update_move(position)

func _begin_look(index: int, position: Vector2, action: String) -> void:
	look_touch = index
	_look_tap = action
	_look_started = Time.get_ticks_msec()
	_look_origin = position
	_look_travel = 0.0
	_look_pending = Vector2.ZERO

func _tap_action(action: String) -> void:
	input_router.set_virtual_action(StringName(action), true)
	input_router.set_virtual_action(StringName(action), false)

func _drag_touch(index: int, position: Vector2, drag_delta: Vector2) -> void:
	if index == move_touch:
		_update_move(position)
	elif index == look_touch:
		var unit: float = maxf(float(_layout.get("unit_scale", 1.0)), 0.001)
		_look_travel += drag_delta.length() / unit
		_look_pending += drag_delta / unit
		if _look_tap.is_empty() or _look_travel >= TAP_TRAVEL:
			input_router.add_touch_look_delta(_look_pending * look_sensitivity)
			_look_pending = Vector2.ZERO
	elif action_touches.has(index):
		var action: String = str(action_touches[index])
		if action == "fire_bow":
			var unit := maxf(float(_layout.get("unit_scale", 1.0)), 0.001)
			input_router.add_touch_look_delta(drag_delta / unit * look_sensitivity)
		elif action in RELEASE_ACTIONS:
			var origin := Vector2(_active_button_geometry[index].origin)
			var unit := maxf(float(_layout.get("unit_scale", 1.0)), 0.001)
			if origin.distance_to(position) >= TAP_TRAVEL * unit:
				_cancel_touch(index)
				var move_region: Rect2 = _layout.get("move_region", Rect2())
				if move_region.has_point(origin) and move_touch < 0:
					_cancelled_touches.erase(index)
					_begin_move(index, origin)
					_update_move(position)
				elif look_touch < 0:
					_cancelled_touches.erase(index)
					_begin_look(index, position, "")
					input_router.add_touch_look_delta((position - origin) / unit * look_sensitivity)
	queue_redraw()
	_consume_touch()

func _inside_pressed_button(index: int, position: Vector2) -> bool:
	var geometry: Dictionary = _active_button_geometry.get(index, {})
	if geometry.has("rect"):
		return Rect2(geometry.rect).has_point(position)
	var tolerance := 8.0 * float(_layout.get("unit_scale", 1.0))
	return not geometry.is_empty() and position.distance_to(Vector2(geometry.center)) <= float(geometry.radius) + tolerance

func _action_enabled(action: String) -> bool:
	return action != "interact" or (bool(_interaction_prompt.get("available", false)) and int(_interaction_prompt.get("target_instance_id", 0)) != 0)

func _cancel_touch(index: int) -> void:
	_cancelled_touches[index] = true
	_end_touch(index, Vector2.ZERO, true)

func _end_touch(index: int, position: Vector2, cancelled: bool = false) -> void:
	if index == move_touch:
		move_touch = -1
		move_value = Vector2.ZERO
		input_router.set_virtual_axes(Vector2.ZERO, Vector2.ZERO)
	elif index == look_touch:
		look_touch = -1
		if not cancelled and is_gameplay_visible() and not _look_tap.is_empty() \
				and _look_travel < TAP_TRAVEL and position.distance_to(_look_origin) < TAP_TRAVEL * float(_layout.get("unit_scale", 1.0)) \
				and Time.get_ticks_msec() - _look_started <= TAP_MS:
			_tap_action(_look_tap)
		_look_tap = ""
	elif action_touches.has(index):
		var action: String = str(action_touches[index])
		var target_id: int = int(_action_targets.get(index, 0))
		action_touches.erase(index)
		_action_targets.erase(index)
		if not action_touches.values().has(action):
			if action in RELEASE_ACTIONS:
				if not cancelled and visible and is_gameplay_visible() and _inside_pressed_button(index, position):
					if action in ["target_lock", "cycle_arrow", "jump", "dodge"]:
						_tap_action(action)
					else:
						input_router.request_virtual_action(action, target_id)
			else:
				if cancelled:
					input_router.cancel_virtual_action(StringName(action))
					if action in CHARGE_ACTIONS and _charge_cancel.is_valid():
						_charge_cancel.call(action)
				else:
					input_router.set_virtual_action(StringName(action), false)
	_active_button_geometry.erase(index)
	queue_redraw()
	_consume_touch()

func _update_move(position: Vector2) -> void:
	var travel: float = maxf(float(_layout.get("move_travel", 44.0)), 1.0)
	# Keep a floating stick within one radius of the thumb. A long drag
	# should take the same distance to stop or reverse as a short one.
	var offset := position - move_origin
	if not bool(_touch_options.get("touch_fixed_stick", false)) and offset.length_squared() > travel * travel:
		offset = offset.limit_length(travel)
		move_origin = position - offset
	move_value = (offset / travel).limit_length(1.0)
	var magnitude := move_value.length()
	move_value = move_value.normalized() * ((magnitude - 0.08) / 0.92) if magnitude > 0.08 else Vector2.ZERO
	input_router.set_virtual_axes(move_value, Vector2.ZERO)
	queue_redraw()

func _release_all() -> void:
	_clear_touch_ownership()

func _update_layout() -> void:
	var canvas_size: Vector2 = get_viewport_rect().size
	if canvas_size.x <= 0 or canvas_size.y <= 0:
		return
	var display: Dictionary = _display_metrics
	if display.is_empty():
		var native_size: Vector2i = DisplayServer.window_get_size()
		display = {"width": native_size.x if native_size.x > 0 else canvas_size.x, "height": native_size.y if native_size.y > 0 else canvas_size.y}
	var options := _touch_options.duplicate()
	options["combat"] = _combat_controls
	options["interact"] = _action_enabled("interact")
	options["interact_verb"] = _interaction_prompt.get("verb", "")
	_layout = TouchLayout.build(canvas_size, display, weapon_mode, options)
	rotate_required = not bool(_layout.get("landscape", true))
	_actions.clear()
	action_centers.clear()
	action_radii.clear()
	for raw_action: Variant in _layout.get("actions", []):
		if not raw_action is Dictionary:
			continue
		var row: Dictionary = raw_action
		_actions.append(row)
		action_centers[str(row.get("id", ""))] = row.get("center", Vector2.ZERO)
		action_radii[str(row.get("id", ""))] = float(row.get("radius", 0.0))
	_publish_layout_state()
	queue_redraw()

func _draw() -> void:
	if not visible:
		return
	var unit: float = maxf(float(_layout.get("unit_scale", 1.0)), 0.001)
	var safe: Rect2 = _layout.get("safe_rect", get_viewport_rect())
	if not bool(_layout.get("playable", false)):
		draw_rect(safe, Color(0.015, 0.018, 0.021, 0.90))
		_draw_centered_label(safe.get_center(), str(_layout.get("reason", "More space is needed for touch play")), maxi(12, int(18.0 * unit)))
		_draw_centered_label(safe.get_center() + Vector2(0, 28.0 * unit), "Open Menu for options", maxi(12, int(14.0 * unit)))
	elif move_touch >= 0 or (bool(_touch_options.get("touch_show_controls", false)) and bool(_touch_options.get("touch_fixed_stick", false))):
		var center := move_origin if move_touch >= 0 else _move_center()
		var radius := float(_layout.get("move_radius", 32.0))
		draw_circle(center, radius, Color(0.03, 0.04, 0.05, 0.16))
		draw_arc(center, radius, 0.0, TAU, 36, Color(0.8, 0.73, 0.58, 0.42), unit, true)
		draw_circle(center + move_value * radius, 12.0 * unit, Color(0.80, 0.73, 0.58, 0.60))
	var show_hints := bool(_touch_options.get("touch_show_controls", false))
	var opacity := clampf(float(_touch_options.get("touch_button_opacity", 0.30)), 0.15, 0.75)
	for row: Dictionary in _actions:
		var action := str(row.id)
		var held := action_touches.values().has(action)
		var show_action := action in ALWAYS_VISIBLE_ACTIONS
		if action == "interact" or (not held and not show_action and not show_hints):
			continue
		var center := Vector2(row.center)
		# The hit areas stay at least 48 CSS pixels across even in quiet mode.
		if not held and not show_hints:
			var tint := Color(0.96, 0.90, 0.78, clampf(opacity + 0.24, 0.45, 0.95))
			if action == "pause":
				for line: int in range(-1, 2):
					draw_line(center + Vector2(-6, 4 * line) * unit, center + Vector2(6, 4 * line) * unit, tint, 1.5 * unit, true)
			else:
				_draw_centered_label(center, str(row.label), maxi(9, roundi(10.0 * unit)), tint.a)
			continue
		var radius := (19.0 if held else 15.0) * unit
		draw_circle(center, radius, Color(0.04, 0.045, 0.05, minf(opacity + 0.22, 0.95) if held else opacity))
		if held:
			draw_arc(center, radius, 0.0, TAU, 32, Color(0.86, 0.76, 0.56, 0.81), unit, true)
		var caption := "LOOSE" if action == "fire_bow" and held else str(row.label)
		_draw_centered_label(center, caption, maxi(9, roundi(10.0 * unit)))
	if _guide_visible:
		_draw_guide(safe, unit)

func _draw_guide(safe: Rect2, unit: float) -> void:
	var center := safe.get_center()
	var panel := Rect2(center - Vector2(minf(safe.size.x * 0.48, 197.0 * unit), 73.0 * unit), Vector2(minf(safe.size.x * 0.96, 394.0 * unit), 146.0 * unit))
	draw_rect(panel, Color(0.035, 0.04, 0.04, 0.95))
	var mirrored := bool(_touch_options.get("touch_left_handed", false))
	var move_side := "Right" if mirrored else "Left"
	var action_side := "left" if mirrored else "right"
	var text_size := maxi(10, roundi(minf(15.0, panel.size.x / unit / 19.0) * unit))
	var fire_hint := "Tap %s to strike. Drag to look." % action_side
	if weapon_mode == "bow":
		fire_hint = "Hold DRAW, drag to aim, release."
	elif _touch_options.get("touch_primary") == "oathfire_beam":
		fire_hint = "Drag to look. Hold OATH to cast."
	_draw_centered_label(center - Vector2(0, 55.0 * unit), "Touch controls", roundi(19.0 * unit))
	_draw_centered_label(center - Vector2(0, 31.0 * unit), "%s thumb: drag to move" % move_side, text_size)
	_draw_centered_label(center - Vector2(0, 11.0 * unit), fire_hint, text_size)
	_draw_centered_label(center + Vector2(0, 9.0 * unit), "Tap the prompt to talk or use.", text_size)
	_draw_centered_label(center + Vector2(0, 29.0 * unit), "Dodge below Guard." if weapon_mode != "bow" else "Dodge in the %s corner." % action_side, text_size)
	_draw_centered_label(center + Vector2(0, 49.0 * unit), "Tap the three lines to pause." if not _touch_options.get("touch_show_controls", false) else "Tap Menu to pause.", text_size)

func _draw_centered_label(center: Vector2, text: String, font_size: int, alpha: float = 1.0) -> void:
	var font: Font = ThemeDB.fallback_font
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, center + Vector2(-width * 0.5, font_size * 0.34), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0.96, 0.90, 0.78, alpha))

func _move_center() -> Vector2:
	return _layout.get("move_center", Vector2.ZERO)

func get_layout_snapshot() -> Dictionary:
	var result: Dictionary = _layout.duplicate(true)
	result["viewport"] = get_viewport_rect().size
	result["rotate_required"] = rotate_required
	result["actions"] = action_centers.duplicate(true)
	result["radii"] = action_radii.duplicate(true)
	return result

func _detect_touch_capability() -> bool:
	if OS.has_feature("mobile"):
		return true
	if OS.has_feature("web"):
		var result: Variant = JavaScriptBridge.eval("Boolean((navigator.maxTouchPoints||0)>0 || new URLSearchParams(location.search).has('touch'))", true)
		return bool(result)
	return DisplayServer.is_touchscreen_available()
