extends RefCounted

const Recognition = preload("res://scripts/views/novel/nera_recognizes_kael.gd")
const Hemp = preload("res://scripts/views/neras_spare_line.gd")
const TOPIC := "neras_spare_line"
const LABEL := "Where did you get that rope?"
const LINES := [
	"Kael: What did you give for that line?",
	"Nera: A new coat.",
	"Kael: Who takes a coat in payment?",
	"Nera: Nobody. I had the money put by for one. Each time I put a needle through this sleeve, I remember where it went.",
]

static func can_ask(activities: Node, id: String) -> bool:
	if id not in ["saga_maren", "saga_nera"] or not activities.host.quests.is_objective_done("side_escort_03", "hear_lift_plan"): return false
	return Hemp.marker(Recognition.resident(activities, id)) != null

static func bind_page(activities: Node, id: String, pages: Array, index: int, show_sleeve := false) -> void:
	if index >= pages.size() or not activities.CastProfile.same_person(str(pages[index].get("speaker_id", "")), "nera"): return
	var nera := Recognition.resident(activities, id)
	if nera == null or Hemp.marker(nera) == null: return
	for page: Dictionary in pages:
		if activities.CastProfile.same_person(str(page.get("speaker_id", "")), "nera"):
			page["speaker_actor_id"] = nera.get_instance_id()
	var host: Node = activities.host
	pages[index]["nera_lift_line"] = weakref(host.coordinator if host is ZoneConstructionApi else host)
	if show_sleeve: pages[index]["nera_mended_sleeve"] = true
