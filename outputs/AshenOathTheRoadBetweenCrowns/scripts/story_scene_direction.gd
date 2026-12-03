extends RefCounted

const HeadControls = preload("res://scripts/story_head_modifier.gd")
static var _personal: Dictionary = {}
static var _personal_loaded := false

## Bind authored performance to the exact runtime speaker and subtitle. A text
## edit must never reuse another line's gesture or emotional direction.
static func authored(source_id: String, speaker: String, text: String) -> Dictionary:
	if not _personal_loaded:
		_personal_loaded = true
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/cast_personal_performances.json"))
		if parsed is Dictionary: _personal = parsed.get("sources", {})
	var entry: Dictionary = _personal.get(source_id, {})
	if str(entry.get("speaker_id", "")) != speaker or str(entry.get("text_sha256", "")) != text.sha256_text():
		return {}
	return checked_performance(entry.get("performance", {}))

static func checked_performance(raw: Variant) -> Dictionary:
	if not raw is Dictionary: return {}
	var result: Dictionary = raw.duplicate(true)
	for key: String in ["emotion", "listener_emotion"]:
		if result.has(key):
			var expression := HeadControls.normalize_expression(str(result[key]))
			if expression not in HeadControls.EXPRESSIONS: return {}
			result[key] = expression
	for key: String in ["gesture", "listener_gesture"]:
		if str(result.get(key, "")) != "" and not HeadControls.GESTURE_SECONDS.has(str(result[key])): return {}
	for key: String in ["body_gesture", "body_listener_gesture"]:
		if result.has(key) and str(result[key]) not in ["drink", "settle_ledger"]: return {}
	if result.has("attention"):
		var attention: Variant = result.attention
		if not attention is Dictionary or str(attention.get("mode", "")) not in ["actor", "neutral", "point"]: return {}
		var seconds := float(attention.get("seconds", 1.0))
		if not is_finite(seconds) or seconds <= 0.0 or seconds > 2.0: return {}
		if str(attention.mode) == "point":
			if attention.has("offset"):
				var offset: Variant = attention.offset
				if not offset is Array or offset.size() != 3: return {}
				for value: Variant in offset:
					if not (value is float or value is int) or not is_finite(float(value)) or absf(float(value)) > 20.0: return {}
			elif str(attention.get("anchor", "")) not in ["doorway", "mooring_stone"]: return {}
	if result.has("reaction_delay"):
		var delay := float(result.reaction_delay)
		if not is_finite(delay) or delay < 0.0 or delay > 1.0: return {}
	return result

static func for_world(scene_id: String, index: int, turn: Array) -> Dictionary:
	if turn.size() < 3: return {}
	var specific := authored("world_scene:%s:turn:%d" % [scene_id, index], str(turn[0]), str(turn[2]))
	if not specific.is_empty(): return specific
	return {"gesture":"explain", "listener_gesture":"acknowledge"}

## Performance direction only: no changes to dialogue meaning or decisions.
static func opening_arrival() -> Array[Dictionary]:
	return [
		{"actor":"sister_anwen", "speaker":"Anwen", "seconds":14.0, "activity":"care", "text":"Easy. You're over the bridge. Nessa has soup on. Kael, when you've caught your breath, come here. Bram's cart never came back from the north road. Sella and her boy were with him."},
		{"actor":"blacksmith_tor", "speaker":"Tor", "seconds":11.0, "activity":"forge", "text":"Hold that axle. There. Ugly repair, sound wheel. Don't tell Nessa I said ugly; she'll give it a name and start feeding it."},
		{"actor":"saga_maren", "speaker":"Nera", "seconds":12.0, "activity":"check_rope", "text":"Heavy sacks over this wheel. One at a time. ... Kael? I remember you. Not now. Help Anwen find her missing people. This load is my business."},
	]

const SCENES := {
	"sister_anwen":{"emotion":"concerned", "listener":"guarded", "gesture":"remember"},
	"edric_campaign":{"emotion":"stern", "listener":"guarded", "gesture":"explain"},
	"halvern":{"emotion":"grieving", "listener":"concerned", "gesture":"remember"},
	"captain_senn":{"emotion":"guarded", "listener":"stern", "gesture":"remember"},
	"white_hart":{"emotion":"resolute", "listener":"grieving", "gesture":"acknowledge"},
	"report_decision":{"emotion":"grieving", "listener":"concerned", "gesture":"remember"},
	"rook":{"emotion":"wry", "listener":"warmth", "gesture":"explain"},
	"blacksmith_tor":{"emotion":"neutral", "listener":"concerned", "gesture":"explain"},
	"mira":{"emotion":"warmth", "listener":"concerned", "gesture":"offer"},
	"widow_elna":{"emotion":"grief", "listener":"concerned", "gesture":"remember"},
	"farmer_toma":{"emotion":"concern", "listener":"concerned", "gesture":"explain"},
	"vargan_steward":{"emotion":"guarded", "listener":"neutral", "gesture":"explain"},
	"vargan_record_keeper":{"emotion":"neutral", "listener":"concerned", "gesture":"remember"},
}

const TOPICS := {
	"anwen_orens_coat":{"emotion":"grieving", "gesture":"remember"},
	"anwen_basket_handles":{"emotion":"concerned", "gesture":"offer"},
	"mira_medicine_labels":{"emotion":"concerned", "gesture":"remember"},
	"rook_bram_axle":{"emotion":"wry", "gesture":"acknowledge"},
	"rook_repaired_boots":{"emotion":"wry", "gesture":"acknowledge"},
	"rook_carters_sign":{"emotion":"guarded", "gesture":"remember"},
	"elna_harls_boot_laces":{"emotion":"wry", "gesture":"remember"},
	"nessa_oven_sleeve":{"emotion":"wry", "gesture":"offer"},
	"rook_road_questions":{"emotion":"guarded", "gesture":"remember"},
	"tor_grinding_stone":{"emotion":"grieving", "gesture":"remember"},
	"tor_hammer_grip":{"emotion":"wry", "gesture":"explain"},
	"edric_seal_in_hand":{"emotion":"guarded", "gesture":"remember"},
	"senn_reading_refusal":{"emotion":"concerned", "gesture":"remember"},
	"halvern_preserved_words":{"emotion":"grieving", "gesture":"remember"}
}

static func for_regional(speaker_id: String) -> Dictionary:
	if speaker_id == "saga_maren":
		return {"emotion":"guarded", "listener_emotion":"concerned", "gesture":"acknowledge", "listener_gesture":"", "framing":"two_shot", "reaction_delay":0.35}
	var profile := preload("res://scripts/story_cast_profile.gd").presence_profile(speaker_id)
	var activity := str(profile.get("activity", "idle"))
	var emotion := "warmth" if activity in ["bake", "sort_seeds", "tend"] else "concern"
	return {"emotion":emotion, "listener_emotion":"neutral", "gesture":"explain" if activity in ["repair", "check_rope", "read"] else "offer", "listener_gesture":"acknowledge", "framing":"two_shot", "reaction_delay":0.32}

static func for_topic(topic_id: String, variant: String, page: Dictionary, index: int, count: int) -> Dictionary:
	var specific := authored("conversation_topic:%s:line:%d" % [topic_id, index], str(page.get("speaker_id", "")), str(page.get("text", "")))
	if not specific.is_empty(): return specific
	var profile: Dictionary = TOPICS.get(topic_id, {"emotion":"neutral", "gesture":"acknowledge"})
	var emotion := str(profile.emotion)
	if topic_id == "edric_seal_in_hand" and variant in ["exposed", "compelled"]:
		emotion = "stern" if variant == "exposed" else "guarded"
	elif topic_id == "mira_medicine_labels" and variant == "kept":
		emotion = "guarded"
	elif topic_id == "rook_road_questions" and variant == "erased":
		emotion = "grieving"
	var player_speaks := str(page.get("speaker_id", "")) == "player"
	var final_answer := not player_speaks and index == count - 1
	var gesture := str(profile.gesture) if final_answer else ""
	# The opening question establishes both people. The final answer has room
	# for a single reaction; short intervening questions keep their hands still.
	return {
		"emotion":("wry" if topic_id == "tor_hammer_grip" and index == 2 else "concerned") if player_speaks else emotion,
		"listener_emotion":emotion if player_speaks else ("wry" if emotion == "wry" else "concerned"),
		"gesture":gesture,
		"listener_gesture":"acknowledge" if final_answer and emotion == "wry" else "",
		"framing":"two_shot" if index == 0 else ("close" if final_answer and emotion in ["grieving", "guarded"] else "speaker"),
		"reaction_delay":0.38 if final_answer else 0.18
	}

static func for_page(scene_id: String, page: Dictionary, index: int) -> Dictionary:
	var explicit := checked_performance(page.get("performance", {}))
	if not explicit.is_empty(): return explicit
	var profile: Dictionary = SCENES.get(scene_id, {"emotion":"neutral", "listener":"concerned", "gesture":"acknowledge"})
	if scene_id.begins_with("aftermath_"):
		profile = {"emotion":"resolute", "listener":"relieved", "gesture":"acknowledge"}
	elif scene_id.begins_with("opening_care_"):
		profile = {"emotion":"concerned", "listener":"concerned", "gesture":"remember"}
	elif scene_id.begins_with("lr_rook_stool"):
		profile = {"emotion":"wry", "listener":"relieved", "gesture":"acknowledge"}
	elif scene_id.begins_with("lr_tor_hinge"):
		profile = {"emotion":"neutral", "listener":"relieved", "gesture":"explain"}
	elif scene_id.begins_with("lr_anwen_shrine"):
		profile = {"emotion":"concerned", "listener":"guarded", "gesture":"remember"}
	elif scene_id.begins_with("lr_mira_"):
		profile = {"emotion":"concerned", "listener":"concerned", "gesture":"acknowledge"}
	elif scene_id.begins_with("lr_vale_"):
		profile = {"emotion":"guarded", "listener":"concerned", "gesture":"remember"}
	var speaker := str(page.get("speaker_id", ""))
	var words := str(page.get("text", "")).to_lower()
	var admission: bool = speaker == "player" and (words.contains("i left") or words.contains("i abandoned") or words.contains("never went back"))
	return {
		"emotion":"grieving" if admission else str(profile.emotion),
		"listener_emotion":"concerned" if admission else str(profile.listener),
		"gesture":"remember" if admission else (str(profile.gesture) if index == 0 or index % 3 == 1 else ""),
		"framing":"two_shot" if speaker == "narrator" else ("close" if admission or scene_id in ["halvern", "report_decision"] else "speaker"),
		"reaction_delay":0.30 if admission else 0.14,
	}
