extends RefCounted

## Rest actions carry the target that was displayed while the bench menu was open.
static func project(clock: Node, operation: String, half_hour: float) -> Dictionary:
	var now: float = clock.get_time()
	var today: int = clock.day_count
	var day_minutes: float = clock.FULL_DAY_MINUTES
	var day := today
	var minute := now + half_hour
	if operation == "rest":
		if minute >= day_minutes:
			day += 1
			minute -= day_minutes
	else:
		minute = 420.0 if operation == "morning" else 1080.0
		if minute <= now: day += 1
	return {"day": day, "minutes": minute, "duration": (day - today) * day_minutes + minute - now,
		"revision": clock.rest_clock_revision}

static func label_choices(actions: Array, clock: Node, half_hour: float) -> void:
	for action: Dictionary in actions:
		var operation := str(action.get("operation", ""))
		if operation not in ["rest", "morning", "evening"]: continue
		var target := project(clock, operation, half_hour)
		var minute := floori(float(target.minutes))
		var time_text := "%02d:%02d" % [floori(float(minute) / 60.0), minute % 60]
		action["label"] = "%s · %s%s" % [action.label, time_text, " tomorrow" if int(target.day) > int(clock.day_count) else ""]
		action["rest_time"] = target
