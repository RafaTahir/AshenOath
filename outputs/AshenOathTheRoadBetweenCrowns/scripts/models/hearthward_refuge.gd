extends RefCounted

const Revision = preload("res://scripts/campaign_revision.gd")
const QUEST := "main_house_many_names"
const ZONE := "hearthward"
const BOARD := "community:board"
const WELCOME := "community:aftermath:main_house_many_names"
const TASKS := {
	"refuge_bunks": ["the sleeping platforms", "The bunks are braced above the damp floor."],
	"refuge_shelves": ["the dry record shelf", "The record shelves have a dry lining."],
	"refuge_places": ["the open sleeping place", "A sleeping place is ready for someone who gives no name."]
}
const ARRANGEMENTS := {
	"distributed": "Public copies go on several shelves. Private testimony stays with its owners or their chosen custodians.",
	"protected": "Visitors can read the public summary. Willing custodians keep the full account."
}

static func welcomed(state) -> bool:
	return Revision.from_state(state) == Revision.EXPANDED and state.get_flag("community_aftermath:" + QUEST, false) == true

static func is_welcome(action: Dictionary) -> bool:
	return action.get("operation") == "aftermath" and action.get("quest") == QUEST

static func can_revisit(state) -> bool:
	return welcomed(state) and not (state.get_flag("final_covenant", "") == "open_road" and state.get_flag("open_road_relocation_started", false) == true and state.get_flag("final_choice_completed", false) != true)

static func journal_entry(state, quests) -> Dictionary:
	var objective := str(quests.get_active_objective_id(QUEST)) if quests != null and quests.is_active(QUEST) else ""
	return describe(state, objective)

static func describe(state, objective: String) -> Dictionary:
	if Revision.from_state(state) != Revision.EXPANDED: return {}
	var notes := PackedStringArray()
	var targets: Array[String] = []
	var labels := {BOARD: "The refuge worktable", WELCOME: "The welcome place"}
	var unmade: Array[String] = []
	for id: String in TASKS:
		var target := "community:work:" + id
		labels[target] = str(TASKS[id][0]).capitalize()
		if state.get_flag("community_work:" + id, false) == true:
			notes.append(TASKS[id][1])
		else:
			unmade.append(target)
	var custody := str(state.get_flag("community_records", ""))
	if ARRANGEMENTS.has(custody): notes.append(ARRANGEMENTS[custody])
	var done := welcomed(state)
	var ready: bool = state.get_flag("community_refuge_ready", false) == true
	if not done and not ready and notes.is_empty() and objective not in ["prepare_refuge", "settle_records"]: return {}
	var action := ""
	if done:
		notes.append("Kael offered shelter to the first arrivals at Hearthward.")
		if can_revisit(state):
			targets.append(WELCOME)
			action = "Revisit the welcome place in Hearthward"
	elif objective == "prepare_refuge" and not unmade.is_empty():
		targets = unmade
		var outstanding := PackedStringArray()
		for target in unmade:
			outstanding.append(TASKS[target.get_slice(":", 2)][0])
		notes.append("Still to prepare — " + ", ".join(outstanding) + ".")
		action = "Prepare " + str(TASKS[unmade[0].get_slice(":", 2)][0]) if unmade.size() == 1 else "Finish preparing the shelter at Hearthward"
	elif objective in ["prepare_refuge", "settle_records"]:
		if objective == "settle_records" and ready and ARRANGEMENTS.has(custody):
			targets.append(WELCOME)
			action = "Welcome the first arrivals at the refuge"
		else:
			targets.append(BOARD)
			action = "Return to the refuge table"
	var note := " ".join(notes)
	if note.is_empty(): note = "The refuge needs beds, a dry record shelf and a place open to anyone."
	return {"id":"work:hearthward_welcome", "title":"The first welcome at Hearthward", "action":action,
		"body":note if action.is_empty() else note + "\n\n" + action + ".", "route_hint":note,
		"status":"completed" if done else "underway", "target_ids":targets, "target_labels":labels, "destination_zone":ZONE, "zone":ZONE}
