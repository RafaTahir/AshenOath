extends Node
## The clock is session-wide. The VFX and life controller belong to one area.
const Clock = preload("res://scripts/day_night_controller.gd")

var _clock: Clock
var _host: Node
var _zone: Node3D
var _view: Node

static func install(view: Node, host: Node) -> void:
	var binding := new()
	binding._clock = host.day_night
	binding._host = host
	binding._zone = host.zone_root
	binding._view = view
	host.tree_exiting.connect(binding._disconnect_clock)
	host.tree_entered.connect(binding._sync)
	binding._zone.visibility_changed.connect(binding._sync)
	binding.tree_entered.connect(binding._sync)
	binding.tree_exiting.connect(binding._disconnect_clock)
	view.add_child(binding)

func _notification(what: int) -> void:
	if what == NOTIFICATION_DISABLED or what == NOTIFICATION_ENABLED:
		_sync()

func _sync() -> void:
	if not is_instance_valid(_clock): return
	if not is_inside_tree() or not is_instance_valid(_host) or not _host.is_inside_tree() or _host.is_queued_for_deletion() \
		or not is_instance_valid(_zone) or not _zone.is_visible_in_tree() or _zone.process_mode == Node.PROCESS_MODE_DISABLED:
		_disconnect_clock()
		return
	if not _clock.weather_changed.is_connected(_view.weather_changed):
		_clock.weather_changed.connect(_view.weather_changed)
		_view.weather_changed(_clock.current_weather)

func _disconnect_clock() -> void:
	if is_instance_valid(_clock) and _clock.weather_changed.is_connected(_view.weather_changed):
		_clock.weather_changed.disconnect(_view.weather_changed)
