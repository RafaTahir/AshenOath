extends RefCounted

## Finite direction consumed by the existing routine controller; no quest authority.
static var _data: Dictionary = {}

static func data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/people_place_scenes.json"))
		if parsed is Dictionary:
			_data = parsed
			var everyday: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/everyday_scenes.json"))
			if everyday is Dictionary: _data.get_or_add("scenes", []).append_array(everyday.get("scenes", []))
	return _data

static func eligible(scene: Dictionary, host) -> bool:
	if str(scene.zone) != str(host.current_zone_id):
		return false
	for id: String in scene.get("heard", []):
		if not bool(host.story_state.get_flag("world_scenes_heard", {}).get(id, false)): return false
	for key: String in scene.get("when", {}):
		var wanted: Variant = scene.when[key]
		var actual: Variant = host.story_state.get_flag(key, false if wanted is bool else null)
		if key == "final_covenant":
			actual = preload("res://scripts/ending_catalog.gd").covenant(str(actual))
		if wanted is Array:
			if actual not in wanted: return false
		elif actual != wanted:
			return false
	for key: String in scene.get("unless", []):
		if host.story_state.get_flag(key, null) not in [null, false, ""]:
			return false
	for id: String in scene.get("quests", []):
		if not host.quests.is_completed(id): return false
	if bool(scene.get("gathering", false)) and not preload("res://scripts/greyfen_gathering.gd").active(host):
		return false
	return true

static func has_zone(zone: String) -> bool:
	for scene: Dictionary in data().get("scenes", []):
		if str(scene.zone) == zone: return true
	return false

static func requestable_for(scene: Dictionary, host, actor: Node3D) -> bool:
	if not is_instance_valid(actor) or not bool(scene.get("requested", false)) or not eligible(scene, host): return false
	var actors: Array = scene.get("actors", [])
	if actors.is_empty() or not preload("res://scripts/story_cast_profile.gd").same_person(str(actors[0]), str(actor.get("interaction_id"))): return false
	if bool(host.story_state.get_flag("world_scenes_heard", {}).get(str(scene.get("id", "")), false)): return false
	var required := str(scene.get("requires_bound_prop", ""))
	if not required.is_empty():
		var driver := actor.find_child("CharacterAnimationDriver", true, false)
		if not is_instance_valid(driver) or not driver.has_method("supports_story_prop") or not driver.supports_story_prop(required): return false
	var workstation := str(scene.get("requires_workstation", ""))
	if not workstation.is_empty():
		var driver := actor.find_child("CharacterAnimationDriver", true, false)
		if not is_instance_valid(driver) or not driver.has_method("supports_story_workstation") or not driver.supports_story_workstation(workstation): return false
	return true

static func turns(scene: Dictionary, host) -> Array:
	for variant: Dictionary in scene.get("variants", []):
		if eligible(variant.merged({"zone":scene.zone}), host):
			return variant.turns
	return scene.get("turns", [])

static func dialogue_callbacks(id: String, pages: Array, state, quests) -> Array:
	if state == null: return pages
	var result: Array = pages.duplicate(true)
	if id == "halvern" and bool(state.get_flag("escort_abandonment_acknowledged", false)):
		for page: Dictionary in result:
			if str(page.get("speaker_id", "")) == "player" and str(page.get("text", "")).begins_with("I was ordered to retreat from another road"):
				page["text"] = "Nera has already heard me say it. I left civilians on a different road after promising escort, called it retreat, and never went back. Your refusal does not excuse mine."
	var speaker := ""
	var words := ""
	if id == "notice_board" and not bool(state.get_flag("escort_abandonment_acknowledged", false)):
		speaker = "narrator"
		words = "A fresh delivery note: Nera's relief cart is at the arrivals yard. Tor has left an axle brace; Anwen has the clean linen. Another pair of hands would be welcome."
	if quests != null and quests.is_completed("side_escort_01"):
		match id:
			"blacksmith_tor":
				speaker = "blacksmith_tor"
				if quests.is_completed("side_escort_04"):
					result.append({"speaker":"Kael", "speaker_id":"player", "text":"Nera's crew reached the far shoulder. Your brace held.", "beat":"shared_account"})
				words = "That relief axle is seated. A wheel should turn without someone having to hold their breath. " + ("It held through the crossing, by the account you brought back." if quests.is_completed("side_escort_04") else "Tell Nera to check it again after the crossing.")
			"sister_anwen":
				speaker = "sister_anwen"
				words = "Nera brought the load in with half an axle and all her opinions. Useful woman. You left the linen where I could reach it; thank you."
	var correction := str(state.get_flag("side_escort_05_outcome", ""))
	if correction != "" and quests != null and quests.is_completed("side_escort_05"):
		if id == "vargan_record_keeper":
			speaker = "vargan_record_keeper"
			words = "Your correction is beside its source. Nera's account remains in its agreed custody. I have not put words into the gaps."
		elif correction == "public" and id == "rook":
			speaker = "rook"
			words = "Read your correction. Not going to make a joke about that one. There is still a chair here, if you can bear me being sensible for a moment."
		elif correction == "public" and id == "assembly_choice":
			speaker = "narrator"
			words = "Kael's public correction is available beside his own report. Nera's limited account does not speak for the other survivors and supplies no proof of Vargan's massacre."
	if words != "":
		result.append({"speaker":"A remembered act" if speaker == "narrator" else {"blacksmith_tor":"Tor", "sister_anwen":"Anwen", "rook":"Rook", "vargan_record_keeper":"Vale"}.get(speaker, speaker), "speaker_id":speaker, "text":words, "beat":"remembered_action"})
	return result

static func reflections(state) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if state == null: return result
	var heard: Variant = state.get_flag("world_scenes_heard", {})
	if not heard is Dictionary: return result
	for reflection: Dictionary in data().get("reflections", []):
		if not bool(heard.get(str(reflection.scene), false)): continue
		if reflection.has("flag") and not bool(state.get_flag(str(reflection.flag), false)): continue
		var body := str(reflection.text)
		if str(reflection.id) == "hartlands":
			var covenant := str(state.get_flag("final_covenant", ""))
			if not covenant.is_empty():
				body += " The recorded covenant is " + covenant + "."
		var entry_id := "reflection:" + str(reflection.id)
		var saved: Variant = state.get_flag("everyday_reflection:" + entry_id, "")
		var written := str(saved) if saved is String and saved != "Leave unwritten" else ""
		result.append({"id": entry_id, "scene": str(reflection.scene), "title": str(reflection.title), "observed": body, "written": written,
			"sentences": reflection.get("sentences", []), "body": body if written.is_empty() else body + "\n\nIn my own hand\n" + written})
	return result
