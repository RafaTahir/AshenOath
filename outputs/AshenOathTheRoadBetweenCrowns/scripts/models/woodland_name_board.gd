extends RefCounted

const STATION := "root_testimony"
const RECORD := "evidence:woodland_name_board"
const LABELS := {STATION: "The name-board in the roots"}

static func condition(state) -> String:
	if state == null: return "bound"
	if state.get_flag("root_testimony_recovered", false) == true: return "fragments"
	if state.get_flag("root_testimony_protected", false) == true: return "whole"
	if state.get_flag("root_testimony_damaged", false) == true: return "broken"
	return "bound"

static func prompt(form: String) -> String:
	match form:
		"fragments": return "Inspect the recovered pieces of the name-board"
		"whole": return "Inspect the name-board in its dry cloth"
		"broken": return "Gather the pieces of the broken name-board"
	return "Lift the name-board out of the roots"

static func waiting_work() -> Dictionary:
	return {"id": STATION, "title": "The pieces of the name-board", "action": "Gather the broken pieces from the disturbed roots in the Deep Wood.",
		"destination_zone": "deep_wood", "target_ids": [STATION], "target_labels": LABELS}

static func reading(state) -> Dictionary:
	var form := condition(state)
	if form not in ["whole", "fragments"]: return {}
	var whole := form == "whole"
	var title := "The whole name-board" if whole else "The surviving pieces of the name-board"
	var words := "Kael lifted the board free of the roots and wrapped it in dry cloth. Its rows were still whole." if whole else "Kael gathered the broken pieces out of the roots. Several names were still legible. The break took part of the inscription."
	return {"id": RECORD, "detail_id": RECORD, "title": title, "kind": "observed", "kind_label": "Observed in the wood",
		"source": "The oak board Kael handled", "place": "Deep Wood", "place_label": "Recorded in", "zone": "deep_wood",
		"text_label": "What survived", "recorded_text": words, "body": words, "blocks": [], "known_relevance": [], "links": []}
