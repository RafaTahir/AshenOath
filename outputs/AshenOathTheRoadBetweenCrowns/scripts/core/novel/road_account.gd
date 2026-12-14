extends RefCounted

## Stable quest ids identify discoveries. Physical ids identify what Kael examined.
const CART_CLUES := {
	"bram": "corpse",
	"sella": "black_feathers",
	"oren": "oren_token",
	"vargan_wire": "claw_marks",
	"drag_marks": "tracks"
}
const FIRST_READ := {
	"corpse": "Bram’s fingers are still hooked round the cart brake. The debts in his ledger have been crossed through.",
	"black_feathers": "Red thread binds the feathers. A finer grey thread crosses it. Two knots, tied at different times.",
	"oren_token": "A crow in black cart paint. A pinprick of bare brass makes its eye. Four letters have been scratched clean beneath it. AVEL.",
	"claw_marks": "Two turns of blackened wire. Each has a flat face where a tool pressed the metal.",
	"tracks": "Two grooves divide around a stone, then meet again. They pass the spilled food and run on toward the clearing.",
	"post_victory_token": "The broken wrap fits the brass. The two flat turns sit over the thread."
}
const REPORT_DETAILS := {
	"oren": "Leave the little eye bare when you draw it. He went to some trouble to leave it that way.",
	"sella": "Put both knots in the drawing. Someone reading it later ought to be able to see the difference.",
	"bram": "Leave those debts crossed through. Bram had already settled what he meant to settle.",
	"vargan_wire": "Draw those two flat turns just as you found them. Leave room beside them for the smith’s hand.",
	"drag_marks": "Put the stone on the map, where the tracks divide. Someone else may have to follow them."
}

const WITNESS_BEATS := {
	"blacksmith_tor": {
		"line": "Here. Pull the free end while my thumb holds the first turn. Feel the second one bite? I can tell you how it holds. For the buyer you’d have to ask the wire.",
		"result": "Tor tips the wire back into your palm. Two little flats catch the light, just as they did at the cart.",
		"reply": "Ease the tension and take back the wire",
	},
	"sister_anwen": {
		"line": "Leave it a moment. A little black still comes off the hair. He never could keep it off his fingers.",
		"result": "Anwen turns the brush hair end upward and opens her fingers. You take the handle from her.",
	},
}

## Point to a sign the player has not examined. Three signs make an account.
## The marked edge and the axle call remain discoveries, never extra gates.
static func guide(route: Dictionary, state: Node, quests: Node, objective: String, zone: String) -> void:
	if quests == null: return
	if objective == "return_village" and state.get_flag("wychwood_raider_spared", false):
		route.purpose = "You left one of the pack alive. Decide how much of the road’s story to make public."
	if zone != "wychwood": return
	var token: bool = quests.is_objective_done("main_road_of_crows", "oren") or state.get_flag("road_evidence_oren", false)
	var answer := str(state.get_flag("wychwood_road_answer", ""))
	if objective == "evidence_ready":
		const SIGNS := {
			"bram":"Look beside the cart brake for a ledger",
			"sella":"Follow the loose feathers to a knot of thread",
			"oren":"Look for a glint of brass by the axle",
			"vargan_wire":"Look for wire in the splintered board",
			"drag_marks":"Trace the grooves where they split round a stone"
		}
		for id: String in SIGNS:
			if quests.is_objective_done("main_road_of_crows", id) or state.get_flag("road_evidence_" + id, false): continue
			route.next_action = SIGNS[id]
			break
		route.route_hint = "Any three signs will give Anwen an account. The other traces can wait."
		if token and answer.is_empty() and not quests.is_objective_done("main_road_of_crows", "fight_ghoulkin"):
			route.route_hint += " While the road is quiet, listen at the axle ring."
	elif objective == "fight_ghoulkin":
		if state.get_flag("all_road_evidence", false):
			route.next_action = "Approach the clearing along the marked edge"
		if answer == "open_hand" and not state.get_flag("wychwood_raider_truce_broken", false) and not state.get_flag("wychwood_raider_spared", false):
			route.route_hint = "If the Raider waits, sheathe your weapon and offer an empty hand."
		elif token and answer.is_empty():
			route.route_hint = "Listen at the axle ring before fighting breaks out."

static func person_fact(state: Node, person: String, fact: Dictionary) -> String:
	if state != null and state.get_flag("novel_edition", 0) == 1:
		var gate: Dictionary = fact.get("gate", {})
		if person == "anwen" and gate.get("objective", "") == "sella":
			return "A fine grey thread crossed the red cord at the cart. Only Anwen can give her own account of what happened at the shrine."
		if person == "sella" and gate.get("any", []).has({"evidence": "sella"}):
			return "Red thread bound the feathers at the cart. A second knot crossed the first."
	return str(fact.get("body", ""))

## A player can pick up a remaining object after filing a partial report.
## Its physical record is a journal source. The report keeps its original scope.
static func has_field_record(state: Node, objective: String) -> bool:
	if state == null or state.get_flag("novel_edition", 0) != 1 or not CART_CLUES.has(objective):
		return false
	var record: Variant = state.evidence.get(CART_CLUES[objective])
	return record is Dictionary and record.get("zone", "") == "wychwood"

static func field_note(state: Node, id: String, older: String) -> String:
	if state.get_flag("novel_edition", 0) != 1: return older
	return str(FIRST_READ.get(id, older))

## The dialogue manager has already removed pages for every missing clue.
## Pick one of Kael's surviving observations for Anwen to answer.
static func report_detail(pages: Array) -> String:
	for objective: String in REPORT_DETAILS:
		for page: Dictionary in pages:
			if page.get("cart_observation", "") == objective:
				return REPORT_DETAILS[objective]
	return ""

static func revise_page(state: Node, page: Dictionary) -> void:
	if state.get_flag("novel_edition", 0) != 1: return
	var spoken := str(page.get("text", ""))
	var revised := ""
	if page.get("line_id", "") == "wychwood.ring.call" or spoken.begins_with("A fleck of black paint, the colour of Oren"):
		revised = "Black cart paint has dried in the hollow beneath the iron. Kael lifts the ring. It strikes twice, hangs for a breath, then strikes once more."
	elif page.get("scene_id", "") == "report_decision":
		match spoken:
			"Bram was still gripping the cart brake. His ledger's debts were crossed out.":
				page.cart_observation = "bram"
			"Red thread bound the black feathers.":
				page.cart_observation = "sella"
				revised = "The red cord is underneath. See where the grey crosses it?"
			"My knot. I tied that thread for Sella.":
				revised = "The red one was Sella’s. I’d know that knot anywhere."
			"Oren's wooden crow had his name scraped away.":
				page.cart_observation = "oren"
				revised = "Look at the eye. He left a little brass showing through the paint. There’s a name beneath it. Avel."
			"Vargan wire bound a name to the creatures. Someone tried to burn it off.":
				page.cart_observation = "vargan_wire"
				revised = "Run your nail along these two turns. You can feel the flats. Whoever bent this wire used a tool."
			"The drag marks were deliberate. Boots followed the pack's tracks.":
				page.cart_observation = "drag_marks"
				revised = "These two grooves part round a stone and meet again. I marked the place before my boots spoiled it."
	elif page.get("scene_id", "") == "sister_anwen":
		match spoken:
			"That is Oren's carving. Turn it over. The older name is beneath his paint.":
				revised = "Oren’s crow. Turn the brass toward the light and you can see where he worked the letters clean."
			"That burial thread is mine. I thought it would quiet what they were carrying.":
				revised = "I wound the grey thread round the crow." if state.get_flag("novel_anwen_admitted", false) else "The grey strand lies over the red. Keep them together as you found them."
			"Someone bound it again with Vargan wire. I found the binding on the road.":
				revised = "The stock at the warrant tray had the same flat section." if state.has_evidence("novel:archive_wire") else "Two flat turns. I brought the wrapping back just as it lay."
			"Oren painted over a refugee's token. Sella wanted the first name restored.":
				revised = "He left the little eye bare. Keep it that way on your copy."
	if not revised.is_empty():
		page.text = revised
		page.erase("voice_take")
		page["voice"] = ""

static func finish_report(state: Node, content: Dictionary) -> void:
	if content.get("scene_id", "") != "report_decision" or state.get_flag("novel_edition", 0) != 1:
		return
	var pages: Array = content.get("pages", [])
	var reply := report_detail(pages)
	if reply.is_empty(): return
	for page: Dictionary in pages:
		if str(page.get("text", "")).begins_with("Give me what you found, show the village"):
			page.text = reply + " " + str(page.text)
			page.erase("voice_take")
			page["voice"] = ""
			return

static func detail(state: Node, id: String, original: Dictionary) -> Dictionary:
	if state == null or state.get_flag("novel_edition", 0) != 1 or not CART_CLUES.has(id): return original
	var entry := original.duplicate(true)
	var clue: String = CART_CLUES[id]
	entry.cart_clue = clue
	var sections := [{"id": "record", "kind": "observation", "title": "At the cart", "body": FIRST_READ[clue]}]
	match id:
		"vargan_wire":
			entry.title = "Two flat turns"
			entry.source = "Wire at the broken cart"
			if state.has_evidence("novel:two_pass"):
				sections.append({"id": "smith", "kind": "testimony", "title": "At Tor’s anvil", "body": "Tor set his thumb against the first turn and pulled the free end. The second turn kept the first from slipping. He could tell me how it was worked. He could not name its buyer."})
			if state.has_evidence("novel:archive_wire"):
				sections.append({"id": "stock", "kind": "observation", "title": "At the warrant tray", "body": "The coil beside the castle warrants has the same flattened section. Neither piece records when the wire reached Wychwood or who ordered it sent."})
			else:
				sections.append({"id": "limit", "kind": "limit", "title": "An open question", "body": "The metal carries the marks of a tool. I still have no mark that names the buyer."})
		"oren":
			entry.title = "The eye left bare"
			entry.source = "Painted brass at the cart"
			if state.get_flag("novel_oren_found", false):
				sections.append({"id": "willow", "kind": "observation", "title": "Beneath the willow", "body": "The two shoes matched. I lifted Oren from the willow bank."})
			else:
				sections.append({"id": "limit", "kind": "limit", "title": "Where the trace ends", "body": "I know where the crow came to rest. I still have to find the child."})
		"sella":
			entry.title = "One knot over another"
			entry.source = "Threads at the cart"
			if state.get_flag("novel_anwen_admitted", false):
				sections.append({"id": "shrine", "kind": "testimony", "title": "Anwen’s own account", "body": "Anwen told me she wound the grey thread over Sella’s red cord."})
			else:
				sections.append({"id": "limit", "kind": "limit", "title": "Whose hands?", "body": "I can see which thread went on first. I have yet to hear who wound the grey."})
		"bram":
			entry.title = "Bram’s last account"
			entry.source = "Ledger beside the cart brake"
		"drag_marks":
			entry.title = "Where the grooves divide"
			entry.source = "Ground beside the broken cart"
			sections.append({"id": "reading", "kind": "interpretation", "title": "Following the trail", "body": "The food lies where it spilled. Something else drew the carriers on."})
	entry.sections = sections
	return entry
