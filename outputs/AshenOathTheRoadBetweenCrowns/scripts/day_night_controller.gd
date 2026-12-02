extends Node

signal time_changed(world_time_minutes: float, phase: String, day_count: int)
signal phase_changed(phase: String)
signal weather_changed(weather: String)

const FULL_DAY_MINUTES := 1440.0
const CYCLE_SECONDS := 2160.0
const START_TIME_MINUTES := 990.0

var world_time_minutes := START_TIME_MINUTES
var day_count := 0
var time_locked := false
var current_phase := "dusk"
var _tick_accumulator := 0.0
var active_play_seconds := 0.0
var current_weather := "clear"
var rest_clock_revision := 0
var _rest_owner: WeakRef
var _rest_day := 0
var _rest_minute := 0.0
const VISUAL_UPDATE_INTERVAL := 0.2

func _ready() -> void:
	current_phase = _phase_for_time(world_time_minutes)

func _process(delta: float) -> void:
	if time_locked or get_tree().paused:
		return
	_tick_accumulator += delta
	if _tick_accumulator < VISUAL_UPDATE_INTERVAL:
		return
	var elapsed := _tick_accumulator
	_tick_accumulator = 0.0
	var advance := elapsed * FULL_DAY_MINUTES / CYCLE_SECONDS
	if _rest_owner != null:
		if _rest_owner.get_ref() == null:
			_rest_owner = null
		else:
			var remaining := (_rest_day - day_count) * FULL_DAY_MINUTES + _rest_minute - world_time_minutes
			if remaining <= 0.0: return
			if advance >= remaining:
				day_count = _rest_day
				world_time_minutes = _rest_minute
				_emit_time()
				return
	world_time_minutes += advance
	while world_time_minutes >= FULL_DAY_MINUTES:
		world_time_minutes -= FULL_DAY_MINUTES
		day_count += 1
	_emit_time()

func set_time(minutes: float, new_day_count: int = -1) -> void:
	_invalidate_rest()
	world_time_minutes = fposmod(minutes, FULL_DAY_MINUTES)
	if new_day_count >= 0:
		day_count = new_day_count
	_emit_time(true)

func get_time() -> float:
	return world_time_minutes

func set_time_lock(locked: bool) -> void:
	if locked and not time_locked: _invalidate_rest()
	time_locked = locked

func begin_rest_wait(owner: Node, target: Dictionary) -> bool:
	if time_locked or int(target.get("revision", -1)) != rest_clock_revision: return false
	if _rest_owner != null and _rest_owner.get_ref() != null and not owns_rest_wait(owner): return false
	var target_day := int(target.get("day", -1))
	var target_minute := float(target.get("minutes", -1.0))
	if not is_finite(target_minute) or target_minute < 0.0 or target_minute >= FULL_DAY_MINUTES or target_day > day_count + 1: return false
	if target_day < day_count or (target_day == day_count and target_minute < world_time_minutes): return false
	_rest_day = target_day
	_rest_minute = target_minute
	_rest_owner = weakref(owner)
	return true

func owns_rest_wait(owner: Node) -> bool:
	return _rest_owner != null and _rest_owner.get_ref() == owner

func cancel_rest_wait(owner: Node) -> void:
	if owns_rest_wait(owner): _rest_owner = null

func finish_rest_wait(owner: Node) -> bool:
	if time_locked or not owns_rest_wait(owner): return false
	if day_count > _rest_day or (day_count == _rest_day and world_time_minutes > _rest_minute): return false
	_tick_accumulator = 0.0
	set_time(_rest_minute, _rest_day)
	return true

func _invalidate_rest() -> void:
	_rest_owner = null
	rest_clock_revision += 1

func save_state() -> Dictionary:
	return {"world_time_minutes": world_time_minutes, "day_count": day_count, "active_play_seconds":active_play_seconds}

func load_state(data: Dictionary) -> void:
	active_play_seconds = maxf(0.0, float(data.get("active_play_seconds", 0.0)))
	if not is_finite(active_play_seconds): active_play_seconds = 0.0
	set_time(float(data.get("world_time_minutes", START_TIME_MINUTES)), int(data.get("day_count", 0)))

func _emit_time(force_phase: bool = false) -> void:
	var slot := posmod(day_count * 4 + int(world_time_minutes / 360.0), 9)
	var weather := "rain" if slot in [4, 5] else ("clearing" if slot == 6 else "clear")
	if weather != current_weather or force_phase:
		current_weather = weather
		weather_changed.emit(weather)
	var next_phase := _phase_for_time(world_time_minutes)
	if force_phase or next_phase != current_phase:
		current_phase = next_phase
		phase_changed.emit(current_phase)
	time_changed.emit(world_time_minutes, current_phase, day_count)

func _phase_for_time(minutes: float) -> String:
	if minutes >= 330.0 and minutes < 420.0:
		return "dawn"
	if minutes >= 420.0 and minutes < 1110.0:
		return "day"
	if minutes >= 1110.0 and minutes < 1200.0:
		return "dusk"
	return "night"
