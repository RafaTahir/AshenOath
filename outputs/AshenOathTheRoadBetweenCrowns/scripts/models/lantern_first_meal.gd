extends RefCounted

const Revision = preload("res://scripts/campaign_revision.gd")
const QUEST := "main_empty_tables"
const ZONE := "lantern_reach"
const TABLE := "community:aftermath:main_empty_tables"
const BOARD := "community:board"
const STATIONS := {
	"kitchen_trestle": ["brace the cooking trestle", "The cooking trestle is braced.", "The cooking trestle"],
	"kitchen_screen": ["fasten the windscreen", "The windscreen is fastened.", "The kitchen windscreen"],
	"kitchen_places": ["lay the meal places", "The meal places are laid for everyone, including households that gave no name.", "The meal places"]
}
const ARRANGEMENTS := {
	"central": "The agreed arrangement is a common kitchen with an open ration book.",
	"households": "The agreed arrangement is to send household shares out from the landing each morning."
}

static func supply_note(state: Variant) -> String:
	if not Revision.current_cut(state): return ""
	match state.get_flag("mill_operation", ""):
		"closed": return "The mill wheel is still. This meal comes from the relief reserve."
		"supervised": return "The mill sent this flour through its supervised channel. Keep its tally beside the measure."
		"restitution": return "The first clean flour belongs to the households the mill shorted. Their portions are set aside."
	return ""

static func arrangement(state: Variant) -> String:
	if Revision.from_state(state) != Revision.EXPANDED: return ""
	var choice: Variant = state.get_flag("community_distribution", "")
	return str(choice) if choice is String and ARRANGEMENTS.has(choice) else ""

static func served(state: Variant) -> bool:
	return Revision.from_state(state) == Revision.EXPANDED and _marked(state, "community_aftermath:" + QUEST)

static func _marked(state: Variant, key: String) -> bool:
	var value: Variant = state.get_flag(key, false)
	return value is bool and value

static func journal_entry(state: Variant, quests: Variant) -> Dictionary:
	var objective := ""
	if quests != null and quests.is_active(QUEST):
		objective = str(quests.get_active_objective_id(QUEST))
	return describe(state, objective)

## The route and the journal can be read before the regional story pack mounts.
static func describe(state: Variant, objective: String) -> Dictionary:
	if Revision.from_state(state) != Revision.EXPANDED: return {}
	var done: Array[String] = []
	var remaining: Array[String] = []
	var actions: Array[String] = []
	var labels := {BOARD: "The landing's waiting table", TABLE: "The serving table"}
	for id: String in STATIONS:
		var station := "community:work:" + id
		labels[station] = STATIONS[id][2]
		if _marked(state, "community_work:" + id):
			done.append(STATIONS[id][1])
		else:
			remaining.append(station)
			actions.append(STATIONS[id][0])
	var ready := _marked(state, "community_kitchen_ready")
	var distribution := arrangement(state)
	var meal_served := served(state)
	if objective not in ["prepare_kitchen", "settle_tables"] and done.is_empty() and not ready and distribution.is_empty() and not meal_served:
		return {}

	var note := " ".join(done)
	if done.size() > 0 and done.size() < STATIONS.size():
		note = "%d of %d kitchen jobs finished. %s" % [done.size(), STATIONS.size(), note]
	if ready and done.size() < STATIONS.size():
		note = (note + " The kitchen is ready.").strip_edges()
	var supply := supply_note(state)
	if not supply.is_empty(): note = (supply + " " + note).strip_edges()
	var agreement := str(ARRANGEMENTS.get(distribution, ""))
	if not agreement.is_empty():
		note = (note + " " + agreement).strip_edges()

	var action := ""
	var targets: Array[String] = []
	if meal_served:
		var receipt := "The first meal was served at Lantern Reach."
		if distribution == "central":
			receipt = "Kael served the first bowl beside the open ration book."
		elif distribution == "households":
			receipt = "For the first meal, Kael packed the household shares beside the carrier’s basket."
		note = (note + " " + receipt).strip_edges()
		if not distribution.is_empty():
			targets.append(TABLE)
			action = "Revisit the bowls and the open book" if distribution == "central" else "Revisit the parcels at the carrier’s basket"
	elif objective == "prepare_kitchen":
		targets.assign(remaining)
		if not actions.is_empty():
			var last_action: String = actions.pop_back()
			action = (", ".join(actions) + " or " if not actions.is_empty() else "") + last_action
			action = action.left(1).to_upper() + action.substr(1)
		else:
			action = "Read the work record at the waiting table"
			targets.append(BOARD)
		if note.is_empty(): note = "The kitchen work is on the west landing."
	elif objective == "settle_tables":
		if distribution.is_empty():
			targets.append(BOARD)
			action = "Choose the food arrangement at the waiting table" if str(state.get_flag("community_distribution", "")).is_empty() else "Read the work record at the waiting table"
		elif ready:
			note = (note + " The first meal is still to be served.").strip_edges()
			targets.append(TABLE)
			action = "Serve the first bowl at the common kitchen" if distribution == "central" else "Pack the first shares at the serving table"
		else:
			targets.append(BOARD)
			action = "Read the work record at the waiting table"
			note += " The kitchen has no record of a first service."
	elif not distribution.is_empty():
		note += " The kitchen has no record of a first service."
	var body := note
	if not action.is_empty(): body = (body + "\n\n" + action + ".").strip_edges()
	return {"id": "work:lantern_first_meal", "title": "The first meal at Lantern Reach", "body": body,
		"action": action, "route_hint": note, "status": "completed" if meal_served else "underway",
		"zone": ZONE, "destination_zone": ZONE, "target_ids": targets, "target_labels": labels}
