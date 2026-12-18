extends RefCounted

## One actor's source-space measurements, resolved once into world metres.
## The data on the shared prepared scene and its clips stays immutable.
var clips: Dictionary = {}
var scale := 1.0
var bands: Dictionary = {}
var active_band := Vector4.ZERO
var has_pads := false
var _last_left := -1.0
var _last_right := -1.0

func bind(actor: Node, rig: Skeleton3D, measurements: Dictionary) -> void:
	clips = measurements
	var cursor: Node = rig
	var frame := Basis.IDENTITY
	while cursor != null:
		if cursor is Node3D:
			frame = cursor.basis * frame
		if cursor == actor:
			break
		cursor = cursor.get_parent()
	scale = maxf(frame.y.length(), 0.001)

func distance(clip: String, fallback: float) -> float:
	var data: Dictionary = clips.get(clip, {})
	if not data.has("distance"):
		return fallback
	return float(data.distance) * scale

func cycles(clip: String) -> float:
	return float(clips.get(clip, {}).get("cycles", 1))

func speed(clip: String, fallback: float) -> float:
	var data: Dictionary = clips.get(clip, {})
	if not data.has("distance"):
		return fallback
	return distance(clip, fallback) / maxf(0.05, float(data.seconds))

func _band(clip: String, reverse: bool) -> Vector4:
	var data: Dictionary = clips.get(clip, {})
	# Old source actors (editor fallbacks) retain their alternating beat.
	# Measured fin, shell and wing motion must never invent heel strikes.
	if data.is_empty(): return Vector4(0.0, 0.4, 0.5, 0.4)
	if not data.has("distance"): return Vector4.ZERO
	var left: Array = data.left
	var right: Array = data.right
	if reverse:
		return Vector4(fposmod(-left[0] - left[1], 1.0), left[1], fposmod(-right[0] - right[1], 1.0), right[1])
	return Vector4(left[0], left[1], right[0], right[1])

func register(branch: String, walk: String, run: String, rev_walk: bool, rev_run: bool) -> void:
	var base := _band(walk, rev_walk)
	var end := _band(run, rev_run)
	# Interpolate across the wrap (0.98 -> 0.02), never through mid-flight.
	end.x = base.x + wrapf(end.x - base.x, -0.5, 0.5)
	end.z = base.z + wrapf(end.z - base.z, -0.5, 0.5)
	bands[branch] = [base, end]

func blend(branch: String, weight: float) -> void:
	if not bands.has(branch):
		has_pads = false
		return
	var band: Array = bands[branch]
	active_band = (band[0] as Vector4).lerp(band[1], weight)
	has_pads = active_band.y > 0.0

func support(phase: float, left: bool) -> float:
	if not has_pads: return 0.0
	var span := active_band.y if left else active_band.w
	var elapsed := fposmod(phase - (active_band.x if left else active_band.z) + 0.035, 1.0)
	return smoothstep(0.0, 0.06, elapsed) * (1.0 - smoothstep(span, span + 0.065, elapsed))

func reset_contacts() -> void:
	_last_left = -1.0
	_last_right = -1.0

func emit_crossings(actor: Node, before: float, after: float) -> int:
	if not has_pads or after <= before: return 0
	# The strike phase slides slightly as the walk weight fades. If it
	# catches up with an already sounded toe, it is still the same step.
	var count := 0
	if after - _last_left > 0.35 and floori(after - active_band.x) > floori(before - active_band.x):
		_last_left = after
		actor.emit_signal("locomotion_step", &"left")
		count += 1
	if after - _last_right > 0.35 and floori(after - active_band.z) > floori(before - active_band.z):
		_last_right = after
		actor.emit_signal("locomotion_step", &"right")
		count += 1
	return count

## Backward blends invert only the clip that lacks its own rearward take.
func branch(gait: String, actions: Dictionary, directions: Dictionary) -> Dictionary:
	var walk := str(actions.get("walk", actions.idle))
	var run := str(actions.get("run", walk))
	var backward := false
	if gait == "locomotion_back":
		walk = str(actions.get("walk_back", walk))
		run = str(actions.get("run_back", walk)) if bool(directions.get("run_back", false)) else walk
		backward = not bool(directions.get("walk_back", false))
	elif gait in ["locomotion_left", "locomotion_right"]:
		var key := "strafe_left" if gait == "locomotion_left" else "strafe_right"
		walk = str(actions.get(key, actions.get("strafe", walk)))
		run = walk
	var reverse_run := gait == "locomotion_back" and run == walk and backward
	register(gait, walk, run, backward, reverse_run)
	return {"walk":walk, "run":run, "backward":backward, "reverse":reverse_run}
