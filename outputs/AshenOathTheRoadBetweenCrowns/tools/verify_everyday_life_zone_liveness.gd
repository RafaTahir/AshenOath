extends SceneTree
## Optional-controller lookup and real weather signal path; no world or saves.
const Everyday = preload("res://scripts/everyday_life.gd")
const Presentation = preload("res://scripts/everyday_world_presentation.gd")
const WeatherBinding = preload("res://scripts/views/everyday_weather.gd")
const Clock = preload("res://scripts/day_night_controller.gd")

class HostProbe extends Node:
	var zone_root: Variant
	var day_night: Clock
	var world_vfx: Node
	var player: Node3D

class LifeProbe extends Node:
	var story_dirty := false

class WeatherProbe extends Node:
	var notifications: Array[String] = []
	var last_player: Node3D
	func set_weather(weather: String, actor: Node3D) -> void:
		notifications.append(weather)
		last_player = actor

class ErrorLog extends Logger:
	var errors: Array[String] = []
	func _log_error(_function: String, file: String, line: int, code: String,
			rationale: String, _editor_notify: bool, error_type: int,
			_script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != Logger.ERROR_TYPE_WARNING:
			errors.append("%s:%d %s %s" % [file, line, code, rationale])

var failures: Array[String] = []
var checks := 0
var error_log := ErrorLog.new()

func _initialize() -> void:
	OS.add_logger(error_log)
	_run.call_deferred()

func _run() -> void:
	var owner := Node.new()
	root.add_child(owner)
	var owned_zone := Node3D.new()
	owner.add_child(owned_zone)
	var everyday := Everyday.new()
	owned_zone.add_child(everyday)
	everyday.set_process(false)
	everyday.set_physics_process(false)
	_check(everyday.life() == null, "Unbound everyday service must have no controller")
	var host := HostProbe.new()
	owner.add_child(host)
	var player := Node3D.new()
	owner.add_child(player)
	var weather := WeatherProbe.new()
	owner.add_child(weather)
	host.player = player
	host.world_vfx = weather
	everyday.host = host
	var presentation := Presentation.new()
	presentation.service = everyday
	presentation.host = host
	everyday.add_child(presentation)
	presentation.set_process(false)
	var clock := Clock.new()
	clock.process_mode = Node.PROCESS_MODE_DISABLED
	owner.add_child(clock)
	host.day_night = clock
	host.zone_root = owned_zone
	WeatherBinding.install(presentation, host)
	_check(weather.notifications == [clock.current_weather], "The active zone receives its initial weather")
	weather.notifications.clear()
	host.zone_root = null
	_check(everyday.life() == null, "Unbound zone root must have no controller")
	_notify(clock, weather, 990.0, 0)
	var former := Node3D.new()
	owner.add_child(former)
	host.zone_root = former
	former.free()
	_check(everyday.life() == null, "Freed zone reference must have no controller")
	_notify(clock, weather, 0.0, 1)
	var zone := Node3D.new()
	zone.name = "ReplacementWorld"
	owner.add_child(zone)
	host.zone_root = zone
	_check(everyday.life() == null, "New world without optional life must return null")
	_notify(clock, weather, 720.0, 1)
	var regional := LifeProbe.new()
	regional.name = "RegionalLifeController"
	zone.add_child(regional)
	_check(everyday.life() == regional, "Regional life lookup changed")
	_notify(clock, weather, 0.0, 0)
	_check(regional.story_dirty, "Weather must still dirty an attached regional controller")
	regional.story_dirty = false
	var greyfen := LifeProbe.new()
	greyfen.name = "GreyfenLifeController"
	zone.add_child(greyfen)
	_check(everyday.life() == greyfen, "Greyfen controller lost its existing priority")
	_notify(clock, weather, 0.0, 1)
	_check(greyfen.story_dirty and not regional.story_dirty, "Weather changed controller priority or dirtied both")
	greyfen.free()
	_check(everyday.life() == regional, "Removing Greyfen life must restore the existing regional fallback")
	_notify(clock, weather, 720.0, 1)
	_check(regional.story_dirty, "Regional controller did not resume receiving weather notifications")
	regional.story_dirty = false
	host.zone_root = null
	_check(everyday.life() == null, "Cleared world ownership must not return the former controller")
	_notify(clock, weather, 990.0, 0)
	_check(not regional.story_dirty, "Cleared world ownership still dirtied the old controller")
	_check(weather.last_player == player, "Nullable life lookup changed the existing weather/player notification")
	var weather_count := weather.notifications.size()
	_check(weather_count == 7, "The seven ownership-state weather notifications were not exercised")
	host.zone_root = owned_zone
	owned_zone.hide()
	owned_zone.process_mode = Node.PROCESS_MODE_DISABLED
	clock.load_state({"world_time_minutes": 0, "day_count": 1})
	_check(weather.notifications.size() == weather_count and not clock.weather_changed.is_connected(presentation.weather_changed),
		"The cached zone is unsubscribed while Continue restores the clock")
	owned_zone.show()
	_check(weather.notifications.size() == weather_count, "The visible but suspended preview stays inactive")
	owned_zone.process_mode = Node.PROCESS_MODE_PAUSABLE
	_check(weather.notifications.size() == weather_count + 1 and weather.notifications.back() == "rain",
		"Reactivating the cached zone applies the weather missed while dormant exactly once")
	owner.remove_child(owned_zone)
	clock.load_state({"world_time_minutes": 720, "day_count": 1})
	_check(weather.notifications.size() == weather_count + 1, "Detaching the zone also releases its weather subscription")
	owner.add_child(owned_zone)
	_check(weather.notifications.size() == weather_count + 2 and weather.notifications.back() == "clearing",
		"Reattaching the zone restores its current weather")
	host.free()
	clock.load_state({"world_time_minutes": 990, "day_count": 0})
	_check(not clock.weather_changed.is_connected(presentation.weather_changed) and weather.notifications.size() == weather_count + 2,
		"A freed construction host receives no callback while the outgoing presentation is still alive")
	_check(everyday.life() == null, "Released host must not be dereferenced")
	owner.free()
	await process_frame
	if not error_log.errors.is_empty():
		failures.append("Engine errors observed: %d" % error_log.errors.size())
	print("EVERYDAY LIFE ZONE LIVENESS: %s checks=%d weather_notifications=%d engine_errors=%d" % [
		"PASS" if failures.is_empty() else "FAIL", checks, weather_count, error_log.errors.size()])
	quit(0 if failures.is_empty() else 1)

func _notify(clock: Clock, weather: WeatherProbe, minutes: float, day: int) -> void:
	var expected := weather.notifications.size() + 1
	clock.set_time(minutes, day)
	_check(weather.notifications.size() == expected, "Real weather signal stopped while optional world life was unavailable")
	_check(weather.notifications.back() == clock.current_weather, "Weather signal lost its authored value")

func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error(message)
