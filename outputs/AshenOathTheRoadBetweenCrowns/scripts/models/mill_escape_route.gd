extends RefCounted

const STATION := "mill_workers"
const ZONE := "old_mill"
const START := Vector3(-4.4, 0, -2.1)
const YARD := Vector3(-1.5, 0, 8.0)
const JOIN := "Walk beside the two workers along the channel to the south yard."
const WAIT := "The workers have stopped in the channel. Walk back to them to continue."

static func underway(state) -> bool:
	return state != null and state.get_flag("mill_escort_started", false) == true and state.get_flag("mill_workers_rescued", false) != true

static func directions(state) -> String:
	var distance_done := float(state.get_flag("mill_escort_progress", 0.0))
	if distance_done >= 0.72:
		return "The workers are near the south end of the channel. Walk the last stretch with them into the yard."
	if distance_done >= 0.28:
		return "The workers are partway along the channel. Rejoin them there and walk beside them into the south yard."
	return JOIN

static func work(state) -> Dictionary:
	return {"id": STATION, "title": "The workers in the mill channel", "action": directions(state),
		"target_ids": [STATION], "destination_zone": ZONE, "target_labels": {STATION: "The two mill workers"}}
