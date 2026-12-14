extends RefCounted
## Optional device-local timings. No player identity, save data or network events.
## Wall time in each preparation state is distinct from the committed wait.
var enabled := preload("res://scripts/performance_comparison_options.gd")._requested_parameter("road_times",false)
var last: Array[Dictionary] = []
var leg: Dictionary = {}
var phase := ""
var since := 0
var entered := 0
var handoff := 0
var _ids: Array[String] = []

func select(host: Node, target: String, now: int) -> void:
	if not enabled or handoff > 0: return
	if target.is_empty():
		reset()
		return
	if leg.get("to","") == target and leg.get("from","") == host.current_zone_id: return
	reset()
	leg = {"from":host.current_zone_id,"to":target,"phases_ms":{},"cache":"cold"}
	if host.runtime_packs != null:
		_ids = host.runtime_packs.required_zone_packs(target,host._zone_encounter_packs(target))
		if host.runtime_packs.zone_packs_ready(target,host._zone_encounter_packs(target)): leg.cache = "mounted"
	step("queue",now)

func step(next: String, now: int) -> void:
	if leg.is_empty() or phase == next: return
	if phase != "" and phase != "ready":
		leg.phases_ms[phase] = float(leg.phases_ms.get(phase,0)) + maxf(0.0,(now-since)/1000.0)
	phase = next
	since = now

func observe(roads: Node, host: Node, target: String, now: int) -> void:
	if not enabled or handoff > 0: return
	select(host,target,now)
	if leg.is_empty(): return
	if not roads._road_travel.is_empty() and entered == 0: entered = now
	if roads._valid_cached_destination(target):
		leg.cache = "resident"
		step("ready",now)
		return
	if roads.preparing_zone_id()==target:
		step(roads._neighbor_state,now)
		return
	if host.runtime_packs != null:
		for id in _ids:
			if host.runtime_packs.is_ready(id): continue
			var state: String = host.runtime_packs.get_state(id)
			step("mount" if state in ["cached","verifying","verified","mounting"] else "transfer",now)
			return
	step("resources",now)

func commit(host: Node, target: String) -> void:
	if not enabled: return
	var now := Time.get_ticks_usec()
	select(host,target,now)
	if leg.is_empty(): return
	if entered == 0: entered = now
	handoff = now
	step("handoff",now)

func finish(host: Node, zone: String) -> void:
	if enabled and handoff > 0 and zone == leg.get("to",""):
		var now := Time.get_ticks_usec()
		step("ready",now)
		leg["wait_ms"] = (now-entered)/1000.0
		leg["handoff_ms"] = (now-handoff)/1000.0
		var slow := "ready"
		var peak := 0.0
		for label: String in leg.phases_ms:
			if leg.phases_ms[label] > peak:
				slow = label
				peak = leg.phases_ms[label]
		last.append(leg.duplicate(true))
		if last.size() > 16: last.pop_front()
		print("ROAD_TIMING ",JSON.stringify(leg))
		host.hud.toast("Road · %s · wait %.0f ms · longest %s %.0f ms" % [leg.cache,leg.wait_ms,slow,peak])
	reset()

func reset() -> void:
	leg = {}
	phase = ""
	entered = 0
	handoff = 0
	_ids = []

static func cooldown(seconds: float, frame_ms: float, waiting: bool) -> float:
	# Respond to our own overrun. A stable 30 Hz device should not incur a
	# six-frame sleep after every 0.5 ms slice. Always yield after a hitch.
	if frame_ms > 70.0: return 0.035 if waiting else 0.065
	return clampf((seconds-0.0015)*(1.0 if waiting else 3.0),0.0,0.06)
