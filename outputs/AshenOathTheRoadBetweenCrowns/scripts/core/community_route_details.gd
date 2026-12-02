extends RefCounted

const Revision = preload("res://scripts/campaign_revision.gd")
const ROUTE_WORK := {
	"crossing": ["crossing_beam", "crossing_rail", "crossing_load"],
	"ferry": ["ferry_landing", "ferry_rope", "ferry_load"]
}

## Read the recorded choices only. Menu summaries may run before the regional pack mounts.
static func apply_progress(result: Dictionary, quest: String, objective: String, state: Variant) -> void:
	if state == null or quest not in Revision.NEW_CHAPTERS:
		return
	if quest == "main_empty_tables" and objective in ["prepare_kitchen", "settle_tables"]:
		var meal := preload("res://scripts/models/lantern_first_meal.gd").describe(state, objective)
		if not meal.is_empty():
			result.merge({"target_ids": meal.target_ids, "pinpoint": not meal.target_ids.is_empty(),
				"route_hint": meal.route_hint, "next_action": meal.action}, true)
		return
	if quest == "main_what_we_promise" and objective in ["test_arrangements", "choose_responsibilities", "carry_promise"]:
		var watch := preload("res://scripts/models/hearthward_first_watch.gd").describe(state, objective)
		if not watch.is_empty():
			result.merge({"target_ids": watch.target_ids, "pinpoint": not watch.target_ids.is_empty(),
				"next_action": watch.action, "route_hint": watch.route_hint}, true)
		return
	if quest == "main_house_many_names" and objective in ["prepare_refuge", "settle_records"]:
		var refuge := preload("res://scripts/models/hearthward_refuge.gd").describe(state, objective)
		if not refuge.is_empty():
			result.merge({"target_ids": refuge.target_ids, "pinpoint": not refuge.target_ids.is_empty(),
				"route_hint": refuge.route_hint, "next_action": refuge.action}, true)
		return
	if quest == "main_road_kept_open" and objective == "open_route":
		var freight := preload("res://scripts/models/lantern_first_load.gd").describe(state, true)
		if not freight.is_empty():
			result.merge({"target_ids": freight.target_ids, "pinpoint": not freight.target_ids.is_empty(),
				"route_hint": freight.route_hint, "next_action": freight.action}, true)
		return
	var route := str(state.get_flag("community_route", ""))
	var targets: Array[String] = []
	if objective == "secure_route":
		for work_id: String in ROUTE_WORK.get(route, []):
			targets.append("community:work:" + work_id)
	else:
		targets.assign(result.target_ids)
	var remaining: Array[String] = []
	for target: String in targets:
		if target.begins_with("community:work:") and state.get_flag("community_work:" + target.get_slice(":", 2), false) == true:
			continue
		if target.begins_with("community:survey:") and state.get_flag("community_survey:" + target.get_slice(":", 2), false) == true:
			continue
		remaining.append(target)
	match objective:
		"survey_crossing":
			if remaining.size() == 1:
				result.next_action = "Inspect the %s landing" % remaining[0].get_slice(":", 2)
				result.route_hint = "The other bank is already marked. The old service footway runs north of the water."
	result.target_ids = remaining
	result.pinpoint = not remaining.is_empty()

static func departure(state: Variant) -> Dictionary:
	var delivered: bool = state.get_flag("open_road_route_delivered", false) == true
	var result := {
		"id": "open_road_departure", "title": "THE CHOSEN DEPARTURE",
		"action": "Resume the households' move at Hearthward" if delivered else "Resume the households' passage at Lantern Reach",
		"destination_zone": "hearthward" if delivered else "lantern_reach",
		"target_ids": [], "route_hint": "", "pinpoint": false, "guidance_scope": "local",
		"purpose": "Accompany the households who asked to move."
	}
	const ENDING_PATH := "res://scripts/community_ending.gd"
	if not FileAccess.file_exists("res://data/community_campaign.json") or not ResourceLoader.exists(ENDING_PATH):
		return result
	var ending_rules: Variant = load(ENDING_PATH)
	var row: Dictionary = ending_rules.continuation(state) if ending_rules != null else {}
	if row.is_empty():
		return result
	result.action = row.action
	result.destination_zone = row.zone
	result.target_ids = row.get("target_ids", []).duplicate()
	if ending_rules.novel_departure(state):
		result.route_hint = row.get("route_hint", "")
	elif state.get_flag("open_road_load_carried", false) == true and state.get_flag("open_road_route_crossed", false) != true:
		match str(state.get_flag("community_route", "")):
			"crossing":
				result.target_ids = []
				result.route_hint = "Stay close to the households and walk between the bridge railings."
			"ferry":
				result.route_hint = "Bring the households together at the near landing before boarding."
			_:
				result.target_ids = []
	result.pinpoint = not result.target_ids.is_empty()
	return result

## Display the local agreement only after its first meal, delivery or welcome.
static func public_records(zone: String, data: Dictionary, state: Variant) -> Array[Dictionary]:
	var pages: Array[Dictionary] = []
	for quest: String in Revision.NEW_CHAPTERS:
		var chapter: Dictionary = data.get("chapters", {}).get(quest, {})
		if chapter.get("region") != zone or not chapter.has("choice"):
			continue
		if state.get_flag("community_aftermath:" + quest, false) != true:
			continue
		var chosen := str(state.get_flag(str(chapter.choice), ""))
		var arrangement: Dictionary = chapter.get("choices", {}).get(chosen, {})
		if not arrangement.is_empty():
			pages.append({"speaker": str(chapter.title), "speaker_id": "system", "text": str(arrangement.aftermath), "read_only": true})
	return pages
