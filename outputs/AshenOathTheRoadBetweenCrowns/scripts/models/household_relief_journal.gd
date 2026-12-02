extends RefCounted

const Relief = preload("res://scripts/models/greyfen_relief.gd")
const DELIVERY := "evidence:greyfen_doorstep_shares"
const GUARDS := "evidence:senn_road_stand_down"
const LABELS := {"relief_house_west": "The western doorstep", "relief_house_east": "The eastern doorstep", "greyfen_relief_board": "The kitchen ledger"}

static func current(state) -> Dictionary:
	if state == null: return {}
	var shares := Relief.describe(state)
	if int(shares.carried) == 0 and not shares.report_pending: return {}
	var targets: Array = ["greyfen_relief_board"] if shares.report_pending else shares.target_ids
	return {"id": "household_round", "title": "The empty kitchen baskets" if shares.report_pending else shares.title,
		"body": "Both households have their shares. You can bring the empty baskets back to the kitchen ledger." if shares.report_pending else shares.next_action,
		"destination_zone": "greyfen", "target_ids": targets, "target_labels": LABELS}

static func carried_goods(state) -> String:
	if state == null: return ""
	var goods := PackedStringArray()
	if state.get_flag("cart_sack_carried", false) == true and state.get_flag("cart_helped", false) != true:
		goods.append("Rook’s flour for the common kitchen")
	var shares := Relief.describe(state)
	match int(shares.carried):
		2: goods.append("two household shares for the west and east doors")
		1: goods.append("one household share for the east door by the forge" if shares.west_delivered else "one household share for the west door by the well")
	if shares.report_pending:
		goods.append("two empty baskets for the common kitchen")
	return " · ".join(goods)

static func records(state) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if state == null: return result
	var shares := Relief.describe(state)
	var guards: bool = state.get_flag("senn_guards_stood_down", false) == true
	var basis := str(state.get_flag("senn_stand_down_basis", "")) if guards else ""
	if int(shares.delivered) > 0:
		var rows := PackedStringArray()
		if shares.west_delivered: rows.append("Western doorstep — one share delivered.")
		if shares.east_delivered: rows.append("Eastern doorstep — one share delivered.")
		var words := "\n".join(rows)
		var note := {"id": DELIVERY, "detail_id": DELIVERY, "title": "Greyfen’s doorstep deliveries",
			"kind": "observed", "kind_label": "Delivery record", "source": "Kael’s household round",
			"zone": "greyfen", "place": "Greyfen", "place_label": "Delivered in",
			"text_label": "Household shares", "recorded_text": words, "body": words,
			"blocks": [], "known_relevance": [], "links": []}
		if shares.completed and state.get_flag("relief_kitchen_reported", false) == true:
			var returned := "Kael brought both empty baskets back to the common kitchen."
			note.blocks.append({"kind": "observation", "title": "At the ledger", "body": returned})
			note.body += "\n\n" + returned
		if basis == "deliveries": note.related_receipt = GUARDS
		result.append(note)
	if guards:
		var reason := ""
		match basis:
			"deliveries": reason = "Kael told the soldiers how the two households in Greyfen received their shares."
			"muster": reason = "Kael showed the soldiers the deserters’ muster roll."
		var words := "The checkpoint was open. Kael could reach Senn’s command table."
		if not reason.is_empty(): words = reason + "\n\n" + words
		var note := {"id": GUARDS, "detail_id": GUARDS, "title": "The road to Senn’s table", "kind": "observed",
			"kind_label": "Witnessed at the checkpoint", "source": "Kael at the soldiers’ marker",
			"zone": "bandit_road", "place": "Bandit Road", "place_label": "Recorded at",
			"text_label": "At the roadside", "recorded_text": words, "body": words,
			"blocks": [], "known_relevance": [], "links": []}
		if basis == "deliveries": note.related_receipt = DELIVERY
		result.append(note)
	return result
