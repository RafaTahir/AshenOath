extends RefCounted

const Watch = preload("res://scripts/models/hearthward_first_watch.gd")
const Text = preload("res://scripts/source_text.gd")
const Meal = preload("res://scripts/models/lantern_first_meal.gd")
const Rules = preload("res://scripts/community_campaign.gd")
const Ending = preload("res://scripts/community_ending.gd")

static func shift_text(game: Node, zone: String, at_bench: bool = false) -> String:
	var schedule := Rules.presence_schedule(zone, game.story_state)
	var current := Rules.presence_shift(float(game.day_night.get_time())) if game.day_night != null else ""
	var shifts := ["evening", "morning"] if current == "evening" else ["morning", "evening"]
	var lines := PackedStringArray()
	for shift: String in shifts:
		var names := PackedStringArray()
		for id: String in schedule.get(shift, []):
			if Rules.actor_available(id, game.story_state, game.quests):
				names.append(Text.localize(str(Rules.data().participant_lines[id].name)))
		var hours := Rules.shift_starts(shift) + "–" + Rules.shift_starts("evening" if shift == "morning" else "morning")
		var heading := "Now · " + shift if shift == current else shift.capitalize()
		lines.append("%s · %s\n%s" % [heading, hours, ", ".join(names)])
	if not at_bench: lines.append("The shelter bench lets you wait for the next shift.")
	return "\n\n".join(lines)

## Only the keeper of an actual, currently closed regional shift gets a
## visiting hour. An absence due to a story choice has no promised return.
static func next_visit_shift(game: Node, target: String) -> Dictionary:
	var zone := str(game.current_zone_id)
	if not Rules.REGIONAL_ACTORS.has(zone) or game.day_night == null: return {}
	if target not in Rules.ACTORS.values(): return {}
	var keeper := preload("res://scripts/story_cast_profile.gd").registered_actor(game.zone_root, target)
	if keeper == null: keeper = game.zone_root.get_node_or_null(NodePath(target)) as Node3D
	if keeper == null or keeper.is_queued_for_deletion() or keeper.is_visible_in_tree(): return {}
	var identity := str(keeper.get_meta("community_actor_id", ""))
	if Rules.ACTORS.get(identity, "") != target or not Rules.actor_available(identity, game.story_state, game.quests): return {}
	var driver := keeper.find_child("CharacterAnimationDriver", true, false)
	if driver != null and driver.get("dead") == true: return {}
	var current := Rules.presence_shift(game.day_night.get_time())
	var next := "evening" if current == "morning" else "morning"
	var shifts := Rules.presence_schedule(zone, game.story_state)
	if identity in shifts.get(current, []) or identity not in shifts.get(next, []): return {}
	var name := Text.localize(str(Rules.data().participant_lines[identity].name))
	return {"name":name, "shift":next, "hours":"%s’s %s shift starts at %s." % [name, next, Rules.shift_starts(next)]}

static func label_pinned_wait(game: Node, actions: Array) -> void:
	var pin := preload("res://scripts/models/novel_visit_pin.gd").current(game.story_state)
	if pin.is_empty(): return
	var visits: Array = load("res://scripts/views/novel/novel_scenes.gd").optional_visits(game.story_state, game.quests, game.current_zone_id)
	for visit: Dictionary in visits:
		if visit.id != pin.id or visit.zone != game.current_zone_id or visit.target_ids.size() != 1: continue
		var shift := next_visit_shift(game, str(visit.target_ids[0]))
		if shift.is_empty(): return
		for action: Dictionary in actions:
			if action.get("operation", "") == shift.shift and action.has("rest_time"):
				action.label = "%s · %s’s shift" % [action.label, shift.name]
				return
		return

static func watch_words(key: String, field: String) -> String:
	return Text.localize(str(Rules.data().get("first_watch_board", {}).get(key, {}).get(field, "")))

static func rota_text(game: Node) -> String:
	var state = game.story_state
	var heading := "posted" if Watch.posted(state) else "draft"
	if (Watch.kept(state) and not Watch.posted(state)) or (str(state.get_flag("final_covenant", "")) != "" and not Rules.consent_available("anwen", state, game.quests)):
		heading = "record"
	var lines := PackedStringArray([watch_words(heading, "title")])
	var duties: Dictionary = Rules.data().first_watch_board.duties
	for id: String in Watch.duties(state):
		var keeper := watch_words("vacant", "label")
		if Watch.answer(state, id) == "offered":
			keeper = Text.localize(str(Rules.data().participant_lines[id].name))
			if id == "senn" and Watch.kept(state):
				keeper += " (first watch ended)"
		lines.append("%s · %s" % [Text.localize(str(duties[id].label)), keeper])
	lines.append("")
	lines.append(watch_words(heading, "description"))
	return "\n".join(lines)

static func rota_terms(state: Variant) -> Array:
	var pages: Array = []
	var book: Dictionary = Rules.data().first_watch_board
	for id: String in Watch.duties(state):
		if Watch.answer(state, id) != "offered" or (id == "senn" and Watch.kept(state)): continue
		var keeper := Text.localize(str(Rules.data().participant_lines[id].name))
		var duty := Text.localize(str(book.duties[id].label))
		var offer := Text.localize(str(Rules.data().consent_offers[id].yes))
		pages.append({"speaker":duty, "speaker_id":"system", "read_only":true, "record_in_history":false,
			"text":"%s\n“%s”" % [keeper, offer]})
	return pages

## The regional proximity greeting and face-to-face conversation share a
## speaker, but only the conversation has a separate page for the table.
static func elna_kitchen(state: Variant, fallback: String) -> Dictionary:
	var row: Dictionary = Rules.data().get("participant_lines", {}).get("elna", {})
	if fallback.is_empty() or fallback != str(row.get(Meal.ZONE, "")): return {}
	var kitchen: Dictionary = row.get("kitchen", {})
	if kitchen.is_empty(): return {}
	var arrangement := Meal.arrangement(state)
	var was_served := Meal.served(state)
	var record := ""
	if was_served:
		var table: Dictionary = Rules.data().get("first_meal", {}).get(arrangement, {})
		record = str(table.get("portion", {}).get("text", kitchen.get("served_record", {}).get("text", "")))
	elif not arrangement.is_empty():
		var choice: Dictionary = Rules.chapter(Meal.QUEST).get("serving_board", {}).get(arrangement, {})
		record = str(choice.get("text", ""))
	elif Rules._true(state, "community_work:kitchen_trestle") or Rules._true(state, "community_kitchen_ready"):
		record = str(Rules.data().get("work", {}).get("kitchen_trestle", {}).get("result", ""))
	else:
		return {}
	var greeting: Dictionary = kitchen.get("served" if was_served else "prepared", {})
	if str(greeting.get("text", "")).is_empty(): return {}
	return {"record": record, "greeting": greeting.text, "offer": kitchen.get("visitor", {}) if was_served else {}}

static func elna_visitor_pages(game: Node, zone: String, actor_id: String) -> Array:
	if zone != Meal.ZONE or actor_id != "elna" or not Meal.served(game.story_state): return []
	var visitor: Dictionary = Rules.data().get("participant_lines", {}).get("elna", {}).get("kitchen", {}).get("visitor", {})
	var pages: Array = visitor.get("pages", []).duplicate(true)
	for page: Dictionary in pages: page["read_only"] = true
	return pages

static func participant(game: Node, zone: String, id: String, reply: String) -> Dictionary:
	if id not in Rules.REGIONAL_ACTORS.get(zone,[]) or not Rules.actor_available(id,game.story_state,game.quests): return {}
	var row: Dictionary = Rules.data().get("participant_lines",{}).get(id,{})
	var words := reply if reply != "" else str(row.get(zone,""))
	var pages: Array = [{"speaker":str(row.get("name",id.capitalize())),"speaker_id":str(Rules.ACTORS[id]),"text":words,"performance":{"emotion":"warmth","gesture":"reassure"}}]
	var actions: Array[Dictionary] = []
	var visitor_offer: Dictionary = {}
	if reply.is_empty() and zone == Meal.ZONE and id == "elna":
		var kitchen := elna_kitchen(game.story_state, words)
		if not kitchen.is_empty():
			pages[0].text = kitchen.greeting
			if not str(kitchen.record).is_empty():
				pages.push_front({"speaker":"The landing kitchen", "speaker_id":"", "text":kitchen.record, "read_only":true, "record_in_history":false})
			visitor_offer = kitchen.offer
	if id == "senn" and reply.is_empty() and Watch.kept(game.story_state) and Watch.answer(game.story_state, id) == "offered":
		pages[0].text = "One watch. I gave you my word for one. Whoever takes the door next gets to answer for themselves."
	if Rules.consent_available(id,game.story_state,game.quests):
		var offer: Dictionary = Rules.data().consent_offers[id]
		if Watch.answer(game.story_state, id) == "offered":
			actions.append({"operation":"read_offer", "id":id, "label":watch_words("hear", "label"), "record_in_history":false})
			actions.append({"operation":"ask_withdraw", "id":id, "label":watch_words("withdraw", "label"), "record_in_history":false})
		else:
			pages.append({"speaker":"Kael","speaker_id":"player","text":str(offer.question),"performance":{"gesture":"guarded_listening"}})
			actions.append({"operation":"ask_consent","id":id,"label":"Hear the shift they are offering."})
			actions.append({"operation":"ask_refusal","id":id,"label":"Leave this responsibility open."})
	if Ending.offers_available(id,game.story_state,game.quests):
		var offer: Dictionary=Rules.data().departure_offers[id]
		pages.append({"speaker":"Kael","speaker_id":"player","text":str(offer.question),"performance":{"gesture":"guarded_listening"}})
		if not Ending.chooses_to_stay(id,game.story_state):
			actions.append({"operation":"ask_departure_yes","id":id,"label":"Hear whether they choose to relocate."})
		actions.append({"operation":"ask_departure_no","id":id,"label":"Hear their decision to remain."})
		if game.story_state.get_flag(Ending.DEPARTURE_ANSWERS,{}).get(id)==true: actions.append({"operation":"withdraw_departure","id":id,"label":"Withdraw their recorded departure."})
	if not visitor_offer.is_empty():
		actions.append({"operation":"elna_visitor", "label":visitor_offer.label, "record_in_history":false})
	return {"title":str(row.get("name",id.capitalize())),"pages":pages,"actions":actions}
