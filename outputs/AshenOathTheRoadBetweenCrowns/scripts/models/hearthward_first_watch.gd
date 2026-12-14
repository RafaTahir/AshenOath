extends RefCounted

const Revision = preload("res://scripts/campaign_revision.gd")
const Endings = preload("res://scripts/ending_catalog.gd")
const QUEST := "main_what_we_promise"
const ZONE := "hearthward"
const BOARD := "community:board"
const WATCH := "community:aftermath:main_what_we_promise"
const DUTIES := {
	"anwen": "dawn care round", "mira": "evening care round",
	"nera": "morning crossing round", "nessa": "kitchen count",
	"vale": "check a public copy", "merrow": "weekly comparison and public handover"
}
const REHEARSALS := {
	"promise_meal": ["Practice the meal handover", "The meal handover is practiced.", "The meal handover place"],
	"promise_alarm": ["Test the warning bell", "The warning bell reached the sleeping places.", "The shelter warning bell"],
	"promise_records": ["Compare and hand over the public copies", "The public copies were compared.", "The record handover place"]
}

static func _marked(state: Variant, key: String) -> bool:
	var value: Variant = state.get_flag(key, false)
	return value is bool and value

static func posted(state: Variant) -> bool:
	return Revision.from_state(state) == Revision.EXPANDED and _marked(state, "community_rota_posted")

static func kept(state: Variant) -> bool:
	return Revision.from_state(state) == Revision.EXPANDED and _marked(state, "community_aftermath:" + QUEST)

static func can_keep(state: Variant, quests: Variant) -> bool:
	return Revision.from_state(state) == Revision.EXPANDED and not kept(state) and quests != null and quests.is_active(QUEST) and quests.get_active_objective_id(QUEST) == "carry_promise"

static func can_revisit(state: Variant) -> bool:
	return kept(state) and not (state.get_flag("final_covenant", "") == "open_road" and _marked(state, "open_road_relocation_started") and not _marked(state, "final_choice_completed"))

static func duties(state: Variant) -> Dictionary:
	if Revision.current_cut(state) and state.get_flag("senn_fate", "") == "testimony":
		var shifts := DUTIES.duplicate()
		shifts["senn"] = "one turn at the refuge door"
		return shifts
	return DUTIES

static func answer(state: Variant, id: String) -> String:
	if id == "senn" and duties(state).has(id):
		var service: Variant = state.get_flag("senn_watch_shift", null)
		if service is bool: return "offered" if service else "not_offered"
		return "unanswered"
	if Revision.from_state(state) != Revision.EXPANDED or not DUTIES.has(id): return "unanswered"
	var answers: Variant = state.get_flag(Endings.CONSENT_FLAG, {})
	var value: Variant = answers.get(id) if answers is Dictionary else null
	if not value is bool: return "unanswered"
	return "offered" if value else "not_offered"

## A negative answer and a withdrawal both leave the same current value. A
## separate, deduplicated withdrawal receipt proves an earlier release only.
static func rota_notes(state: Variant) -> String:
	if Revision.from_state(state) != Revision.EXPANDED: return ""
	var shifts := duties(state)
	var offers := PackedStringArray()
	var concluded := kept(state) and answer(state, "senn") == "offered"
	var vacancies := PackedStringArray()
	var withdrawals := PackedStringArray()
	var history: Variant = state.get("decisions")
	if history is Array:
		for receipt: Variant in history:
			if not receipt is Dictionary: continue
			var key := str(receipt.get("id", ""))
			if not key.begins_with("community:withdraw:"): continue
			var id := key.trim_prefix("community:withdraw:")
			if shifts.has(id) and not withdrawals.has(id.capitalize()):
				withdrawals.append(id.capitalize())
	for id: String in shifts:
		if id == "senn" and concluded: continue
		match answer(state, id):
			"offered": offers.append(id.capitalize() + " · " + str(shifts[id]))
			"not_offered": vacancies.append(id.capitalize())
	var paragraphs := PackedStringArray()
	if not offers.is_empty(): paragraphs.append("Current offers\n" + "\n".join(offers))
	if not vacancies.is_empty(): paragraphs.append("Answered without a current undertaking\n" + ", ".join(vacancies))
	if concluded: paragraphs.append("Senn offered the door for the first watch only. That watch has ended.")
	if offers.is_empty() and vacancies.is_empty() and not concluded: paragraphs.append("The rota has no current personal answers recorded.")
	elif offers.size() + vacancies.size() + int(concluded) < shifts.size(): paragraphs.append("The other places have no recorded answer.")
	if not withdrawals.is_empty(): paragraphs.append("Previously released a shift\n" + ", ".join(withdrawals))
	return "\n\n".join(paragraphs)

## A watch is a limited offer. The ordinary schedule resumes at home.
static func project_routine(state: Variant, identity: String, result: Dictionary, rest: Array) -> void:
	if state == null: return
	var accepted: Variant
	if identity == "senn" and Revision.current_cut(state):
		accepted = answer(state, identity) == "offered" and not kept(state)
	elif DUTIES.has(identity) and state.get_flag("final_covenant", "") == "concord" and _marked(state, "final_choice_completed"):
		accepted = answer(state, identity) == "offered"
	else:
		return
	result.revision = str(result.revision) + ":watch:" + str(accepted)
	if not accepted:
		result.merge({"activity":"rest", "activities":["rest"], "path":[Vector3(rest[0],rest[1],rest[2])],
			"station":{}, "hold_activity":true, "prop":"", "carry_in_transit":false,
			"continuing_obligation_released":true}, true)

static func rehearsal_required(id: String, state: Variant) -> bool:
	if not Revision.current_cut(state): return true
	if id == "promise_alarm": return not _marked(state, "novel_alarm_heard")
	if id == "promise_meal": return not _marked(state, "community_aftermath:main_empty_tables")
	if id == "promise_records": return not _marked(state, "community_aftermath:main_house_many_names")
	return true

static func journal_entry(state: Variant, quests: Variant) -> Dictionary:
	var objective := str(quests.get_active_objective_id(QUEST)) if quests != null and quests.is_active(QUEST) else ""
	return describe(state, objective)

static func describe(state: Variant, objective: String) -> Dictionary:
	if Revision.from_state(state) != Revision.EXPANDED: return {}
	var tried := PackedStringArray()
	var remaining: Array[String] = []
	var pending := PackedStringArray()
	var labels := {BOARD: "The refuge public table", WATCH: "The first-watch place south of the public table"}
	for id: String in REHEARSALS:
		var target := "community:work:" + id
		labels[target] = REHEARSALS[id][2]
		if _marked(state, "community_work:" + id): tried.append(REHEARSALS[id][1])
		elif rehearsal_required(id, state):
			remaining.append(target)
			pending.append(str(REHEARSALS[id][0]))

	var watch_kept := kept(state)
	var rota_posted := posted(state)
	var has_answers := false
	for id: String in duties(state):
		if answer(state, id) != "unanswered":
			has_answers = true
			break
	if not watch_kept and not rota_posted and not has_answers and tried.is_empty() and objective not in ["test_arrangements", "choose_responsibilities", "carry_promise"]:
		return {}
	var targets: Array[String] = []
	var action := ""
	var hint := ""
	var show_rota := has_answers or rota_posted or watch_kept or objective in ["choose_responsibilities", "carry_promise"]
	if watch_kept:
		hint = "Kael kept the first watch at Hearthward."
		if rota_posted: hint += " The rota was posted at the public table."
		if can_revisit(state):
			targets.append(WATCH)
			action = "Revisit the first-watch place"
	elif objective == "carry_promise":
		targets.append(WATCH)
		action = "Keep the first watch south of the public table"
		hint = "The rota is posted. Kael’s first watch is still ahead." if rota_posted else "Kael can take the first watch at the refuge."
	elif objective == "choose_responsibilities":
		targets.append(BOARD)
		action = "Post the rota at the public table"
		hint = "You can ask a keeper in person or leave their place open. Food and shelter stay available either way."
	elif objective == "test_arrangements" and not remaining.is_empty():
		targets = remaining
		action = pending[0] if remaining.size() == 1 else "Finish the practice rounds at Hearthward"
		hint = " ".join(tried) if not tried.is_empty() else "The meal round, warning bell and public copies each have a practice place."
		if Revision.current_cut(state) and remaining.size() == 1:
			hint = "Go to " + str(labels[remaining[0]]).to_lower() + ". Earlier work stands in the public record."
	elif objective == "gather_cast" and has_answers:
		targets.append(BOARD)
		action = "Open the meeting at Hearthward’s public table"
		hint = "The keepers’ recorded answers are available at the table."
	elif rota_posted:
		hint = "The rota was posted at the public table."
	else:
		hint = " ".join(tried)

	var paragraphs := PackedStringArray()
	if not tried.is_empty() and hint != " ".join(tried): paragraphs.append(" ".join(tried))
	if not hint.is_empty(): paragraphs.append(hint)
	if not action.is_empty(): paragraphs.append(action + ".")
	if objective == "test_arrangements" and pending.size() > 1:
		paragraphs.append("Still to do\n" + "\n".join(pending))
	if show_rota: paragraphs.append(rota_notes(state))
	return {"id": "work:hearthward_first_watch", "title": "The first watch at Hearthward",
		"action": action, "route_hint": hint, "body": "\n\n".join(paragraphs), "status": "completed" if watch_kept else "underway",
		"zone": ZONE, "destination_zone": ZONE, "target_ids": targets, "target_labels": labels}
