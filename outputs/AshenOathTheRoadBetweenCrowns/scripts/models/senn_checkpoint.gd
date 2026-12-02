extends RefCounted

const QUEST := "main_soldier_without_banner"
const STEP := "senn_confrontation"
const GUARDS := "senn_guard_stand_down"
const DUEL := "saga_senn_challenge"
const TERMS := "senn_stand_down_terms_heard"
const MUSTER := "deserters_muster"
const DEBT := "side_soldiers_debt"
const DUEL_HINT := "To duel Senn, use the challenge at the command table."

static func pending(state, quests) -> bool:
	return quests != null and quests.is_active(QUEST) and not quests.is_objective_done(QUEST, STEP) \
		and state != null and str(state.get_flag("senn_fate", "")) in ["", "unresolved"] \
		and not bool(state.get_flag("senn_guards_stood_down", false))

static func proof(state, quests) -> String:
	# The clue, its read flag and the recorded objective identify the same roll
	# across save revisions. Being offered the side quest does not record it.
	if state != null and (state.has_evidence(MUSTER) or state.get_flag("deserters_muster_read", false) == true):
		return "muster"
	if quests != null and (quests.evidence_history.get(DEBT + ":find_deserters", false) == true or quests.is_objective_done(DEBT, "find_deserters")):
		return "muster"
	if state != null and state.get_flag("relief_deliveries_completed", false) == true:
		return "deliveries"
	return ""

static func prompt(receipt: String) -> String:
	match receipt:
		"muster": return "Show the muster roll and ask the guards to stand down"
		"deliveries": return "Tell the guards about Greyfen’s deliveries and ask them to stand down"
	return "Ask what would persuade Senn’s guards to stand down"

static func route(state, quests, result: Dictionary) -> Dictionary:
	if quests != null and state != null and not pending(state, quests): return {}
	var receipt := proof(state, quests)
	if receipt != "":
		result.target_ids = [GUARDS]
		result.next_action = prompt(receipt)
		result.route_hint = "Approach the soldiers’ marker on Bandit Road. " + DUEL_HINT
	elif _muster_offered(quests) or (state != null and (state.get_flag(TERMS, false) == true or state.get_flag("relief_shares_carried", false) == true)):
		var lead := _next_lead(state, quests)
		result.next_action = lead.action
		result.target_ids = lead.ids
		result.route_hint = str(lead.hint) + " " + DUEL_HINT
		if lead.greyfen:
			result.destination_zone = "greyfen"
			result.destination_name = "Greyfen"
	else:
		result.next_action = "Ask the guards about a stand-down, or challenge Senn to a duel"
	result.pinpoint = not result.target_ids.is_empty()
	return result

static func terms(state, quests) -> String:
	var lead := _next_lead(state, quests)
	if not lead.greyfen: return str(lead.hint) + " " + DUEL_HINT
	return "The guards will hear how Greyfen fed its households. " + str(lead.hint)

static func _muster_offered(quests) -> bool:
	return quests != null and quests.is_active(DEBT) and not quests.is_objective_done(DEBT, "find_deserters")

static func _next_lead(state, quests) -> Dictionary:
	if _muster_offered(quests):
		return {"action":"Read the soldiers’ muster roll on Bandit Road", "ids":[MUSTER], "greyfen":false,
			"hint":"Your search for the abandoned soldiers leads to the muster roll near the checkpoint. Bring it to the guards."}
	if state != null and state.get_flag("relief_shares_carried", false) == true:
		var shares := preload("res://scripts/models/greyfen_relief.gd").describe(state)
		if not shares.target_ids.is_empty():
			return {"action":shares.next_action, "ids":shares.target_ids, "greyfen":true, "hint":shares.summary}
	if state != null and (state.get_flag("cart_helped", false) == true or not str(state.get_flag("mill_operation", "")).is_empty()):
		return {"action":"Collect the household shares in Greyfen", "ids":["greyfen_relief_board"], "greyfen":true,
			"hint":"At Greyfen’s common kitchen, read the relief ledger to collect the household shares."}
	if state != null and state.get_flag("cart_sack_carried", false) == true:
		return {"action":"Bring Rook’s flour to Greyfen’s common kitchen", "ids":["cart_kitchen_delivery"], "greyfen":true,
			"hint":"Set the flour you carry on the common kitchen table by the well, then read the relief ledger there."}
	return {"action":"Help Rook bring flour to Greyfen’s kitchen", "ids":["greyfen_cart_work"], "greyfen":true,
		"hint":"Help Rook lift the food cart in Greyfen and bring the flour to the kitchen by the well. The relief ledger is there."}
