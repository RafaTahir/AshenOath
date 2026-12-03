extends RefCounted

const QUEST := "main_road_of_crows"
const ZONE := "greyfen"
const MARKS := "greyfen_detail:forge_marks"

static func returned_pin(state) -> bool:
	return state != null and state.get_flag("novel_edition", 0) == 1 and state.get_flag("novel_done_gate_hub", false) == true

static func journal_entry(state, quests) -> Dictionary:
	if state == null or state.get_flag("novel_edition", 0) != 1: return {}
	var done := returned_pin(state)
	var step := int(state.get_flag("novel_step_gate_hub", 0))
	if not done and step not in [1, 2]: return {}
	var available: bool = quests != null and quests.is_active(QUEST)
	var target := ""
	var action := ""
	var note := ""
	var status := "completed" if done else ("underway" if available else "recorded")
	if done:
		note = "The wheel took the weight. Tor kept the bent pin as a pattern. Look on his tool rack in Greyfen, or ask him to show you the crack again."
		target = MARKS
		action = "Look at the pattern by Tor’s tool rack"
	elif step == 1:
		note = "Kael unloaded the cabbage basket and freed the rim from the rut."
		if available:
			target = "novel_gate_hub_1"
			action = "Push the loose pin home at the cart wheel"
	else:
		note = "The wheel took the weight and the carter rolled it forward."
		if available:
			target = "blacksmith_tor"
			action = "Return the spare pin to Tor"
	var targets: Array[String] = []
	var labels := {}
	if not target.is_empty():
		targets.append(target)
		labels[target] = action
	return {"id":"work:greyfen_gate_hub", "title":"The cracked hub", "status":status, "zone":ZONE,
		"destination_zone":ZONE, "target_ids":targets, "target_labels":labels, "route_hint":note,
		"action":action, "body":note if action.is_empty() else note + "\n\n" + action + "."}
