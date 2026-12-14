extends "res://scripts/startup_loading_view.gd"
## Only deliberate, still-unready travel takes over the screen. Source physics,
## destination preparation and the existing input owner keep running.
var _target := ""
var _scope_id := 0
var _render_total := 0
var _router: Node
var _last_status := ""

func begin(host: Node, target: String, abandon: Callable) -> void:
	_target = target
	name = "RoadPassage"
	host.hud.add_child(self)
	_router = host.input_router
	_router.set_ui_context("menu")
	_title.text = host._zone_display_name(target)
	_retry.text = "Stay here"
	_retry.disabled = false
	retry_requested.connect(abandon, CONNECT_ONE_SHOT)
	_retry.show()
	_retry.grab_focus()
	apply_accessibility(host.hud.reduced_motion,host.hud.high_contrast)
	fit_to_hud(host.hud._layout_policy)
	_next_slide_msec -= 5200

func fit_to_hud(policy: Dictionary) -> void:
	if policy.has("safe_rect"): apply_layout(policy)

func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		retry_requested.emit()

func finish() -> void:
	hide()
	if is_instance_valid(_router) and _router.get_context() == "menu" and not get_tree().paused:
		_router.set_gameplay_context()
	queue_free()

func refresh(roads: Node, host: Node) -> void:
	# Weighted work units. Downloads use actual byte counts. No timer advances
	# the bar. Construction, render groups and ground have separate budgets.
	var packs: Node = host.runtime_packs
	var extra: Array[String] = host._zone_encounter_packs(_target)
	if packs != null and not packs.zone_packs_ready(_target, extra):
		_display("Downloading", 0.55 * packs.zone_pack_progress(_target, extra))
		return
	if roads.preparing_zone_id() != _target:
		var ratio := 0.0
		if is_instance_valid(roads.streaming_service):
			ratio = roads.streaming_service.get_progress(_target)
		_display("Preparing the road", 0.55 + 0.10 * ratio)
		return
	var generation: int = roads._neighbor_scope.get_instance_id()
	if generation != _scope_id:
		_scope_id = generation
		_render_total = 0
	match roads._neighbor_state:
		"render_pending":
			_render_total = maxi(_render_total, roads._render_nodes.size())
			var done := 1.0 - float(roads._render_nodes.size()) / maxi(1, _render_total)
			_display("Preparing the view", 0.85 + 0.13 * done)
		"support_pending", "ready":
			_display("Joining the road", 0.99)
		_:
			_display("Building the crossing", 0.65 + 0.20 * float(roads._neighbor_step) / (roads._construction_steps() + 9))

func _display(phase: String, ratio: float) -> void:
	var percent := clampi(floori(ratio * 100.0), 0, 99)
	var message := "%s   %d%%" % [phase, percent]
	if message == _last_status: return
	_last_status = message
	_phase.text = message
	_bar.indeterminate = false
	_bar.value = percent
	_layout()
	_bar.custom_minimum_size.y = maxf(8.0,_bar.custom_minimum_size.y)
