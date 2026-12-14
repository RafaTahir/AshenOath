extends RefCounted
## Kael's reason for following the next lead. No assumptions about the outcome.
const MOTIVES := {
	"main_road_of_crows": "Three travellers are missing. Their families in Greyfen are still waiting for word.",
	"main_bell_beneath_greyfen": "Someone has disturbed the dead. Anwen needs to know whose graves have been opened.",
	"main_teeth_in_rain": "People still earn their bread in these woods. They need a way home before dark.",
	"main_names_they_burned": "For some families a name in the register is the only proof that anyone went looking.",
	"main_ash_at_the_mill": "Greyfen needs flour. The people working the mill need a way out.",
	"main_soldier_without_banner": "Who gets to cross when a soldier sets the price of a safe road?",
	"main_blood_under_stone": "The order passed through Vargan. Find out whose authority it carried.",
	"main_last_witness": "A written order survives. Who can say what happened when it was obeyed?",
	"main_crowns_without_mercy": "What can Kael swear to in public without speaking for someone else?",
	"main_hart_remembers": "The next oath will bind people who are absent from this glade. Who will answer to them?",
	"main_empty_tables": "A cart can arrive full and leave a family hungry. Follow the food to the table.",
	"main_road_kept_open": "The next load needs a crossing that will still be there when Kael leaves.",
	"main_house_many_names": "A place to sleep must be safe even for someone who cannot give a name.",
	"main_what_we_promise": "Who will keep the first watch, and what happens when that person needs to rest?"
}

static func selected(quests: Node) -> bool:
	return quests != null and quests.tracked_quest_is_manual and not str(quests.get_tracked_quest()).is_empty()

static func category(id: String, step: String) -> String:
	if step.begins_with("greyfen_guide:"): return "Practice"
	if id.begins_with("main_") or step == "legacy_road_report": return "Main"
	if not id.is_empty(): return "Side"
	return ""

static func with_progress(quests: Node, id: String, step: String, action: String) -> String:
	if quests == null or not quests.active.has(id): return action
	for entry: Dictionary in quests.active[id].get("objectives",[]):
		if entry.id != step or str(entry.get("group","")).is_empty() or entry.get("optional",false): continue
		var progress: Dictionary = quests._group_progress(id,str(entry.group))
		return "%s (%d/%d)" % [action,progress.done,progress.required]
	return action
