extends RefCounted

const ROAD := "main_road_of_crows"

## The opening care is optional. This describes a visit the player actually
## began, alongside whichever objective or village lesson they chose to track.
static func describe(state, quests) -> Dictionary:
	if state == null or quests == null or not _recorded(state, "opening_care_enabled"):
		return {}
	var carrying := carries_cup(state)
	if chapter_closed(state, quests):
		if not carrying:
			return {}
		var direction := "Set the cup you’re carrying back on the linen-covered tray beside the privacy screen at Greyfen’s north shrine."
		return _entry("opening_cup_deliver", "The linen-covered tray", direction, direction, "Return the shrine cup")
	var invited := _recorded(state, "opening_care_introduced")
	var delivered := _recorded(state, "opening_cup_delivered")
	var coat_sheltered := _recorded(state, "opening_coat_sheltered")
	if not invited and not carrying and not delivered and not coat_sheltered:
		return {}
	var account_available: bool = not quests.is_objective_done(ROAD, "speak_anwen") and not quests.is_objective_done(ROAD, "fight_ghoulkin")
	var target_id: String
	var target_label: String
	var next_step: String
	var lines := PackedStringArray()
	if not delivered:
		if carrying:
			target_id = "opening_cup_deliver"
			target_label = "The linen-covered tray"
			next_step = "At Greyfen’s north shrine, set the cup you’re carrying on the linen-covered tray beside the privacy screen."
		else:
			target_id = "opening_cup_pickup"
			target_label = "The low step"
			next_step = "Take the cup from the low step at Greyfen’s north shrine."
			lines.append("It goes on the linen-covered tray beside the privacy screen.")
		if not coat_sheltered:
			lines.append("Oren’s coat is on the bench beside Anwen." if invited else "A small coat lies on the bench beside the screen.")
	elif not coat_sheltered:
		target_id = "opening_coat_shelter"
		target_label = "The coat bench"
		next_step = "Fold %s under the shelf on the bench by Greyfen’s north shrine." % ("Oren’s coat" if invited else "the small coat")
	elif account_available:
		target_id = "sister_anwen"
		target_label = "Anwen"
		next_step = "Speak to Anwen by Greyfen’s north shrine about the missing travelers."
		lines.append("The water is within reach and the coat is under the shelf.")
	else:
		return {}
	lines.insert(0, next_step)
	if account_available and target_id != "sister_anwen":
		lines.append("You can ask Anwen about the missing travelers whenever you’re ready.")
	return _entry(target_id, target_label, next_step, " ".join(lines))

static func _entry(target_id: String, target_label: String, next_step: String, body: String, title: String = "At Anwen’s bench") -> Dictionary:
	return {"id": "opening_care", "title": title, "destination_zone": "greyfen",
		"target_id": target_id, "target_label": target_label, "next_step": next_step, "body": body}

static func chapter_closed(state, quests) -> bool:
	return state == null or quests == null or quests.is_completed(ROAD) or quests.is_active("main_bell_beneath_greyfen") or _recorded(state, "novel_oren_buried") or _recorded(state, "final_choice_completed") or _recorded(state, "opening_cup_returned")

static func carries_cup(state) -> bool:
	return state != null and _recorded(state, "opening_cup_carried") and not _recorded(state, "opening_cup_delivered") and not _recorded(state, "opening_cup_returned")

static func _recorded(state, key: String) -> bool:
	var value: Variant = state.get_flag(key, false)
	return value is bool and value == true
