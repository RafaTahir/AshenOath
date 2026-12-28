extends RefCounted

## Each required pack has its own high-water mark. A repeating status, a
## restarted request, or a speculative pack cannot renew the destination wait.
const INACTIVITY_MSEC := 120000

static var _frame := -1
static var _browser: JavaScriptObject
static var _visible_msec := 0
static var _last_return_msec := 0

## Browser animation frames can stop completely in a hidden tab. The shell
## records visibility changes even when Godot cannot execute either edge.
static func clock_msec() -> int:
	if not OS.has_feature("web"): return Time.get_ticks_msec()
	var frame := Engine.get_process_frames()
	if frame != _frame:
		_frame = frame
		if _browser == null: _browser = JavaScriptBridge.get_interface("window")
		if _browser != null and _browser.__ashenOathVisibleNow != null:
			_visible_msec = int(_browser.__ashenOathVisibleNow())
			_last_return_msec = int(_browser.__ashenOathVisibleNow(true))
		else:
			_visible_msec = Time.get_ticks_msec()
	return _visible_msec

var _advanced_at: int
var _packs: Node
var _high_water: Dictionary = {}

func _init(now_msec: int, packs: Node = null, required: Array = []) -> void:
	_advanced_at = now_msec
	_packs = packs
	for id: String in required:
		_high_water[id] = packs.get_progress(id)

func _observe(id: String, progress: float, now_msec: int) -> void:
	if progress > float(_high_water.get(id, 0.0)):
		_high_water[id] = progress
		_advanced_at = now_msec

func stalled(now_msec: int) -> bool:
	if _packs != null:
		for id: String in _high_water:
			_observe(id, _packs.get_progress(id), now_msec)
	return now_msec - maxi(_advanced_at, _last_return_msec) >= INACTIVITY_MSEC

## AOZ1 has distinct wire and native lengths. The shell reports real
## transferred bytes, then restored intervals, before verifying both
## identities. No progress indication can authorize a mount.
func browser_stalled(request: Dictionary, metadata: Dictionary, expected_bytes: int, now_msec: int) -> bool:
	var total := maxi(int(metadata.get("total_bytes", expected_bytes)), 1)
	var received := clampi(int(metadata.get("received_bytes", 0)), 0, total)
	var progress := 0.9 * float(received) / total
	if metadata.get("state") == "verified":
		progress = 0.95
	elif received == total and expected_bytes > 0:
		var restored := clampi(int(metadata.get("restored_bytes", 0)), 0, expected_bytes)
		progress += 0.04 * float(restored) / expected_bytes
	request["progress"] = progress
	_observe("", progress, now_msec)
	return stalled(now_msec)
