extends RefCounted

const Routes = preload("res://scripts/story_route_catalog.gd")

static func read(quests, state) -> Dictionary:
	const QUEST := "saga_roa_q05"
	if quests == null or state == null: return {}
	var plan := str(state.get_flag(QUEST + "_outcome", ""))
	var terms := ""
	match plan:
		"shared_rota": terms = "Nera’s rota divides repairs into short, voluntary shifts."
		"open_keeper": terms = "The keeper keeps the repair records open for anyone to read."
		_: return {}
	if not quests.is_objective_done(QUEST, "make_handover"): return {}
	var id := "evidence:road_first_repair"
	var words := "1 broken plank"
	var visit := "The first traveler walked past the old command table without signing. Rook entered the repair in the ledger at the supply tray."
	return {"id": id, "detail_id": id, "title": "Rook’s first repair entry",
		"kind": "document", "kind_label": "Maintenance record", "source": "The road repair ledger",
		"zone": "bandit_road", "place": Routes.zone_name("bandit_road"), "place_label": "Recorded at",
		"text_label": "First entry", "recorded_text": words, "body": words + "\n\n" + visit + "\n\n" + terms,
		"blocks": [{"kind": "observation", "title": "The handover", "body": visit},
			{"kind": "account", "title": "Who keeps the road", "body": terms}], "known_relevance": [], "links": []}
