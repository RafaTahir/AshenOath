extends SceneTree

const QuestManager = preload("res://scripts/quest_manager.gd")
const Revision = preload("res://scripts/campaign_revision.gd")
const ROAD := "main_road_of_crows"
const CART_CLUES := ["drag_marks", "oren", "vargan_wire", "sella", "bram"]

var failures := 0

func _initialize() -> void:
	var quests = QuestManager.new()
	root.add_child(quests)
	quests.load_quests("res://data/quests.json")
	check(quests.start_quest("main_road_of_crows"), "Road of Crows did not start")
	check(quests.get_active_objective_id("main_road_of_crows") == "speak_anwen", "Opening objective does not lead to Anwen")
	check(quests.complete_objective("main_road_of_crows", "speak_anwen"), "Anwen objective did not complete")
	check("(0/3)" in quests.get_tracker_text(), "Road evidence tracker lacks a zero-state count")
	for clue in ["drag_marks", "bram", "vargan_wire"]:
		check(quests.complete_evidence("main_road_of_crows", clue), "%s did not register" % clue)
	check(quests.is_objective_done("main_road_of_crows", "evidence_ready"), "Three out-of-order clues did not unlock the fight")
	check(quests.get_active_objective_id("main_road_of_crows") == "fight_ghoulkin", "Tracker does not advance to recovering the belongings from the encounter")
	check(not quests.complete_objective("main_road_of_crows", "drag_marks"), "Repeated clue incorrectly progressed")
	check(quests.complete_objective("main_road_of_crows", "fight_ghoulkin"), "Pack victory did not progress")
	check(quests.get_active_objective_id("main_road_of_crows") == "return_village", "Victory does not lead back to the evidence report")
	check(quests.complete_choice("main_road_of_crows", "return_village"), "Explicit report choice did not complete Road of Crows")
	check(quests.is_completed("main_road_of_crows"), "Road of Crows did not complete")
	check(quests.is_active("main_bell_beneath_greyfen"), "Cemetery handoff did not start")
	check("cemetery gate" in quests.get_tracker_text().to_lower(), "Cemetery handoff is unclear")
	quests.complete_objective("main_bell_beneath_greyfen", "meet_anwen_gate")
	check("(0/2)" in quests.get_tracker_text(), "Grave evidence tracker lacks a zero-state count")
	quests.complete_evidence("main_bell_beneath_greyfen", "grave_soldier")
	quests.complete_evidence("main_bell_beneath_greyfen", "grave_harl")
	check(quests.is_objective_done("main_bell_beneath_greyfen", "grave_truth"), "Two out-of-order graves did not progress")
	var contract = JSON.parse_string(FileAccess.get_file_as_string("res://first_hour_flow_contract.json"))
	check(typeof(contract) == TYPE_DICTIONARY and contract.route.size() == 10, "First-hour flow contract is incomplete")
	_verify_cart_combinations(Revision.LEGACY, false)
	_verify_cart_combinations(Revision.EXPANDED, false)
	_verify_cart_combinations(Revision.EXPANDED, true)
	print("GAMEPLAY-001 VERIFIER: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(0 if failures == 0 else 1)

func _verify_cart_combinations(revision: int, novel: bool) -> void:
	var quests := QuestManager.new()
	quests.load_quests("res://data/quests.json")
	check(quests.configure_campaign_revision(revision, novel), "Could not select campaign revision")
	quests.start_quest(ROAD)
	quests.complete_objective(ROAD, "speak_anwen")
	var opening := quests.save_state()
	var combinations := 0
	for first in range(CART_CLUES.size()):
		for second in range(first + 1, CART_CLUES.size()):
			for third in range(second + 1, CART_CLUES.size()):
				quests.load_state(opening)
				_verify_cart_path(quests, [CART_CLUES[first], CART_CLUES[second], CART_CLUES[third]])
				combinations += 1
	check(combinations == 10, "Missing three-clue combination")
	quests.free()

func _verify_cart_path(quests: QuestManager, path: Array[String]) -> void:
	var label := "%s edition %d/%s" % [str(path), quests.campaign_revision, quests.novel_edition]
	var collected: Array[String] = []
	for id: String in path:
		collected.append(id)
		check(quests.complete_evidence(ROAD, id), "%s: record %s" % [label, id])
		check(not quests.complete_evidence(ROAD, id), "%s: re-reading %s earned credit" % [label, id])
		# Continue reprojects the saved objective bits against the current definitions.
		quests.load_state(JSON.parse_string(JSON.stringify(quests.save_state())))
		for clue: String in CART_CLUES:
			check(quests.is_objective_done(ROAD, clue) == (clue in collected), "%s: Continue misread %s" % [label, clue])
		check(quests.is_objective_done(ROAD, "evidence_ready") == (collected.size() == 3), label + ": incorrect threshold")
	check(quests.get_active_objective_id(ROAD) == "fight_ghoulkin", label + ": clearing objective missing")
	for clue: String in CART_CLUES:
		if clue not in collected:
			check(quests.complete_evidence(ROAD, clue), label + ": optional remaining find blocked")
	check(not quests.is_objective_done(ROAD, "fight_ghoulkin"), label + ": five clues skipped the fight")
	check(not quests.is_objective_done(ROAD, "return_village"), label + ": five clues filed a report")

func check(condition: bool, message: String) -> void:
	if condition:
		return
	failures += 1
	push_error(message)
