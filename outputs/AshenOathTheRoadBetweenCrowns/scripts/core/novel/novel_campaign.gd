extends RefCounted

## Edition 1 extends the expanded quest graph. Only a new journey opts in.
## These IDs are needed before regional text mounts, including in save summaries.
const REQUIRED := {
	"main_bell_beneath_greyfen":{"two_doors":"Lay out the two travelers’ burial doors at the cemetery."},
	"main_teeth_in_rain":{"willow_frame":"Follow the smaller tracks to the willow bank."},
	"main_names_they_burned":{"tally_house":"Compare the sanctuary receipt and ask about the second hand."},
	"main_ash_at_the_mill":{"tor_wrist":"Help make the south gallery safe."},
	"main_empty_tables":{"rook_schedule":"Work a serving turn and hear from the crew."},
	"main_soldier_without_banner":{"levy_inventory":"Inventory the seized goods and return the seed barley."},
	"main_blood_under_stone":{"culvert":"Bring the relief convoy in from the marsh road.","seals":"Establish the dates and custody of the orders."},
	"main_last_witness":{"felt_under_iron":"Bring the old command to the gate and preserve the hearing’s limits."},
	"main_house_many_names":{"dry_floor":"Make room for the first arrivals and put the records under cover.","omitted_return":"Meet at the writing board after the work is done."},
	"main_what_we_promise":{"alarm_test":"Try the refuge alarm from both sides of the house."}
}

const SEPARATE_ROUTES := ["gate_hub", "old_gate_memory"]
const LAST_OPEN_VISIT := "novel_last_open_visit"

static func saved_edition(payload: Dictionary) -> bool:
	return payload.get("story_state",{}).get("flags",{}).get("novel_edition",0) == 1

static func extend(defs: Dictionary, cut: int = 0) -> void:
	preload("res://scripts/core/novel/garden_petition.gd").project(defs)
	if defs.has("main_road_of_crows"):
		for objective: Dictionary in defs.main_road_of_crows.objectives:
			if objective.id == "vargan_wire": objective.text = "Examine the two loops of wire at the broken cart."
	if cut == preload("res://scripts/campaign_revision.gd").CUT:
		const DIRECTIONS := {
			"speak_anwen":"Find Anwen beside the shrine bench. Ask who was on the cart.",
			"evidence_ready":"Take Greyfen’s north road. Inspect the broken cart in Wychwood and follow the drag marks.",
			"reach_mill":"Follow the cart ruts to the mill. Look for the workers in the smoke below the south yard.",
			"test_arrangements":"Try the warning bell. Earlier meal and record handovers can stand.",
			"final_choice":"At the Hart, choose a covenant and carry out its terms."
		}
		for chapter: String in ["main_road_of_crows", "main_ash_at_the_mill", "main_what_we_promise", "main_hart_remembers"]:
			for objective: Dictionary in defs.get(chapter, {}).get("objectives", []):
				if DIRECTIONS.has(objective.id): objective.text = DIRECTIONS[objective.id]
	for quest: String in REQUIRED:
		if not defs.has(quest): continue
		for scene: String in REQUIRED[quest]:
			var action := {"id":"novel_"+scene, "text":REQUIRED[quest][scene], "kind":"activity"}
			var objectives: Array = defs[quest].objectives
			# Keep the work beside its cause. The last undercroft beat needs the hearing first.
			const BEFORE := {
				"two_doors":"open_chapel", "tally_house":"names_choice", "tor_wrist":"mill_choice",
				"rook_schedule":"settle_tables", "levy_inventory":"senn_choice", "culvert":"reach_castle",
				"seals":"ledger_choice", "dry_floor":"settle_records", "alarm_test":"test_arrangements"
			}
			var at := -1
			if cut == preload("res://scripts/campaign_revision.gd").CUT and BEFORE.has(scene):
				at = objectives.find_custom(func(row: Dictionary) -> bool: return row.id == BEFORE[scene])
			if at < 0: objectives.append(action)
			else: objectives.insert(at, action)

static func owning_quest(id: String) -> String:
	for quest: String in REQUIRED:
		if REQUIRED[quest].has(id): return quest
	return ""

## Commit only the next performed action. A replayed UI callback cannot publish it twice.
static func record_step(state: Node, quests: Node, scene: Dictionary, beat: Dictionary, option: Dictionary, index: int) -> bool:
	var id := str(scene.id)
	if index < 0 or index >= scene.beats.size() or index != int(state.get_flag("novel_step_"+id,0)): return false
	var quest := owning_quest(id)
	if not quest.is_empty() and not quests.is_active(quest): return false
	state.begin_change()
	if beat.has("actor"): state.set_flag("novel_heard_"+str(beat.actor)+"_"+id,true)
	state.set_flag("novel_step_"+id,index+1)
	if quest.is_empty() and id not in SEPARATE_ROUTES and index + 1 < scene.beats.size():
		state.set_flag(LAST_OPEN_VISIT, "visit:" + id)
	for outcome: Dictionary in [beat,option]:
		for key: String in outcome.get("set",{}): state.set_flag(key,outcome.set[key])
		if outcome.has("evidence"):
			var item: Dictionary = outcome.evidence
			state.record_evidence("novel:"+str(item.id),{"zone":beat.zone,"title":item.title,"text":item.text,"kind":item.get("kind","observed"),"source_visit":id})
	if index+1 == scene.beats.size():
		state.set_flag("novel_done_"+id,true)
		preload("res://scripts/models/novel_visit_pin.gd").release(state, "visit:" + id)
		finish_scene(quests,id)
		if id == "alarm_test" and preload("res://scripts/campaign_revision.gd").current_cut(state):
			if state.get_flag("novel_alarm_heard", false) and state.get_flag("community_aftermath:main_empty_tables", false) and state.get_flag("community_aftermath:main_house_many_names", false):
				quests.complete_objective(quest, "test_arrangements")
		if id == "old_gate_memory": quests.complete_objective("main_hart_remembers","hear_testimony")
	state.end_change()
	return true

static func finish_scene(quests: Node, id: String) -> void:
	var quest := owning_quest(id)
	if not quest.is_empty() and quests.is_active(quest):
		quests.complete_objective(quest,"novel_"+id)

## The reader is optional in the journal. Close the previous startup gate
## without recording a single card, choice, or piece of evidence as witnessed.
static func enter_play(state: Node) -> void:
	if state.get_flag("novel_edition", 0) != 1 or state.get_flag("novel_prologue_closed", false): return
	state.set_flag("novel_prologue_closed", true)
	if state.get_flag("novel_prologue_presentation", "") == "":
		state.set_flag("novel_prologue_presentation", "skipped")

static func begin_journey(quests: Node, state: Node, revision: int) -> void:
	var literary := revision == preload("res://scripts/campaign_revision.gd").EXPANDED
	var cut := preload("res://scripts/campaign_revision.gd").CUT if literary else 0
	quests.configure_campaign_revision(revision,literary,cut)
	state.set_flag("campaign_revision",revision)
	if literary:
		state.set_flag("novel_edition",1)
		state.set_flag("campaign_cut",cut)
		enter_play(state)
