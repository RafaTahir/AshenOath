extends RefCounted

const Revision = preload("res://scripts/campaign_revision.gd")
const QUEST := "main_road_kept_open"
const ENTRY := "work:lantern_first_load"
const ZONE := "lantern_reach"
const BOARD := "community:board"
const COLLECT := "community:aftermath:main_road_kept_open"
const FERRY := "community:ferry"
const BRIDGE_WEST := "community:first_load_bridge"
const BRIDGE_EAST := "community:first_load_bridge_east"
const DELIVERY := "community:delivery"
const LABELS := {
	BOARD: "The passage record on the west bank", COLLECT: "The load at the west landing",
	FERRY: "The ferry boarding point on the west bank", BRIDGE_WEST: "The west entrance to the repaired bridge",
	BRIDGE_EAST: "The east end of the repaired bridge", DELIVERY: "The unloading place at the east landing"
}

static func route(state) -> String:
	if Revision.from_state(state) != Revision.EXPANDED: return ""
	var value: Variant = state.get_flag("community_route", "")
	return str(value) if value is String and value in ["crossing", "ferry"] else ""

static func _receipt(state, key: String) -> bool:
	if Revision.from_state(state) != Revision.EXPANDED: return false
	var value: Variant = state.get_flag(key, false)
	return value is bool and value

static func ready(state) -> bool:
	return _receipt(state, "community_route_ready")

static func carrying(state) -> bool:
	return _receipt(state, "community_route_load_carried")

static func crossed(state) -> bool:
	return _receipt(state, "community_route_load_crossed")

static func delivered(state) -> bool:
	return _receipt(state, "community_aftermath:" + QUEST)

static func carried_label(state) -> String:
	if not carrying(state) or delivered(state): return ""
	if crossed(state): return "Lantern Reach’s first load, ready to set down at the east landing"
	match route(state):
		"ferry": return "Lantern Reach’s first load for the ferry"
		"crossing": return "Lantern Reach’s first load for the public bridge"
	return "Lantern Reach’s first public load"

static func journal_entry(state, quests) -> Dictionary:
	var open: bool = quests != null and quests.is_active(QUEST) and str(quests.get_active_objective_id(QUEST)) == "open_route"
	return describe(state, open)

## Read only the ordinary public load. Later departures carry their own cargo.
static func describe(state, open: bool) -> Dictionary:
	if Revision.from_state(state) != Revision.EXPANDED: return {}
	var unloading_done := delivered(state)
	var in_hand := carrying(state)
	var crossing_done := crossed(state)
	if not open and not unloading_done and not in_hand and not crossing_done: return {}
	var passage := route(state)
	var departure: bool = state.get_flag("final_covenant", "") == "open_road" and _receipt(state, "open_road_relocation_started") and not _receipt(state, "final_choice_completed")
	var action := ""
	var target := ""
	var words: Array[String] = []
	if crossing_done:
		match passage:
			"crossing": words.append("Kael carried the first public load across the repaired bridge.")
			"ferry": words.append("Kael took the first public load across on the ferry.")
			_: words.append("The first public load crossed to the east bank.")
	elif passage == "crossing":
		words.append("The landing repaired the public bridge." if ready(state) else "The landing chose the public bridge.")
	elif passage == "ferry":
		words.append("The landing rigged the escorted ferry." if ready(state) else "The landing chose the escorted ferry.")

	if unloading_done:
		words.append("The first load was set down at the east landing.")
		if not passage.is_empty() and not departure:
			target = DELIVERY
			action = "Revisit the first load at the east landing"
	else:
		if in_hand:
			words.append("Kael still has the load. It is ready to set down." if crossing_done else "Kael has picked up the first load at the west landing.")
		elif crossing_done:
			words.append("There is no record of the load being set down.")
		if open and not departure:
			if passage.is_empty() or not ready(state):
				target = BOARD
				action = "Read the passage record at the waiting table"
				if words.is_empty(): words.append("This journey has no recorded arrangement for the first load.")
			elif not in_hand:
				target = COLLECT
				action = "Pick up the first public load at the west landing"
			elif crossing_done:
				target = DELIVERY
				action = "Set down the first load at the east landing"
			elif passage == "ferry":
				target = FERRY
				action = "Board the ferry with the load at the west landing"
			elif _receipt(state, "community_first_load_on_bridge"):
				target = BRIDGE_EAST
				action = "Carry the load between the rails to the east bank"
			else:
				target = BRIDGE_WEST
				action = "Carry the load onto the repaired bridge from the west bank"

	var note := " ".join(words)
	var body := note if action.is_empty() else (note + "\n\n" + action + ".").strip_edges()
	var targets: Array[String] = []
	if not target.is_empty(): targets.append(target)
	return {"id": ENTRY, "title": "The first public load at Lantern Reach", "body": body, "route_hint": note,
		"action": action, "status": "completed" if unloading_done else "underway", "target_ids": targets,
		"target_labels": LABELS, "destination_zone": ZONE, "zone": ZONE}

## The ordinary east/west channel has its own service footway north of the water.
## Use its actual bank approaches when the reader is opposite a marked station.
static func footway_approach(target: String, here: Vector3) -> Dictionary:
	if target in [COLLECT, BOARD, BRIDGE_WEST, FERRY] and here.x >= 9.5:
		return {"point": Vector2(9.5, -3.0), "direction": "west"}
	if target == DELIVERY and here.x <= 3.5:
		return {"point": Vector2(3.5, -3.0), "direction": "east"}
	return {}
