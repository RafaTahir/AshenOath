extends RefCounted

const Visit = preload("res://scripts/models/novel_visit_history.gd")
const History = preload("res://scripts/dialogue_history.gd")

# Do not parse every regional memory to install the opening care scene.
# One shared Script per requested performance, with no actor or zone retained.
static var _recollections: Dictionary = {}
static func recollection(path: String) -> Script:
	if not _recollections.has(path):
		_recollections[path] = load(path)
	return _recollections[path]

const PALM_EXAMINATION_ACTION := "mira_examine_palm"
const PIN_DEMONSTRATION_ACTION := "tor_show_bent_pin"
const BERAS_GAME_ACTION := "revisit_beras_winning_move"
const MUDDY_BOOT_ACTION := "look_at_kaels_muddy_boot"
const PELLS_CUP_ACTION := "remember_pells_half_cup"
const SHRINE_PATIENT_ACTION := "remember_anwens_first_patient"
const VALE_CUFF_ACTION := "look_at_vales_cuff"
# Routing keys belong to the page data. Matching a page should not have to
# construct or compile every actor's performance in order to read its tag.
const YARD_BUCKLE_TOPIC := "nera_yard_buckle"
const NESSA_CUP_TOPIC := "nessas_cold_cup"
const ROOK_WOODS_TAG := &"rook_looks_to_wychwood"
const ROOK_LEDGER_TOPIC := "rook_brams_ledger"
const ANWEN_REPORT_TAG := &"anwen_hears_the_report"
const ANWEN_FREIGHT_TAG := &"anwens_freight_bill"
const ELNA_EYELINE_SCENE := "widow_elna"
const NERA_RECOGNITION_TAG := &"nera_recognition"
const SENN_ACCOUNT_TAG := &"senn_at_the_bowl"
const SENN_WATCH_TAG := &"senn_at_the_west_post"
const EDRIC_ADMISSION_TAG := &"edrics_answer"
const HALVERN_YARD_TAG := &"halvern_in_the_yard"
const MERROW_WARRANT_TAG := &"merrow_at_the_warrant"
const HART_ROAD_TAG := &"hart_on_the_road"
const TOR_WIRE_LESSON_TAG := &"tor_wire_lesson"

## A station can describe something, quote somebody off screen, or address
## Kael directly. Only the actor the interaction actually reached can perform.
static func build(scene: Dictionary, index: int, beat: Dictionary, interaction_id: String) -> Dictionary:
	var name := str(beat.get("speaker", "")).strip_edges()
	var words := str(beat.get("line", "")).strip_edges()
	var kind := str(beat.get("line_kind", "narration" if name.is_empty() else "speech"))
	var heading := str(scene.title)
	var page := {"speaker":heading, "speaker_id":"", "text":words, "read_only":true}
	if words.is_empty() or kind == "instruction":
		page.text = beat.get("prompt", "") if words.is_empty() else words
		page["record_in_history"] = false
		return page
	page["text_id"] = Visit.source(scene, index, "line")
	page["novel_line_kind"] = kind
	if kind == "thought":
		page.speaker = "Kael’s recollection"
	elif kind == "speech" and not name.is_empty():
		page.speaker = name
		if name.to_lower() == "kael":
			page.speaker_id = "player"
		elif beat.get("actor", "") == interaction_id and not interaction_id.is_empty():
			page.speaker_id = interaction_id
	# A quoted line is identified by its author, never by another nearby
	# character. Preserve the single visible paragraph and its reply controls.
	var voices: Array = beat.get("quote_speakers", [])
	if not voices.is_empty():
		page["quote_speakers"] = voices
		page["quote_kind"] = beat.get("quote_kind", "speech")
		page["novel_line_kind"] = "thought" if kind == "thought" else "narration"
		if voices.any(func(voice: Variant) -> bool: return voice != name):
			if kind != "thought": page.speaker = heading
		var parts := _quoted_parts(words, voices.size())
		if voices.size() == 1 and voices[0] == name and page.quote_kind == "speech" and not parts.is_empty():
			page["spoken_excerpt"] = str(parts[1]).substr(1, str(parts[1]).length() - 2)
		else:
			page.speaker_id = ""
	page.read_only = str(page.speaker_id).is_empty()
	return page

## Record only the text on the actual rendered page. If a translation uses
## unfamiliar punctuation, keep the whole observation under its neutral byline.
static func record(history: History, page: Dictionary, displayed: String) -> void:
	var kind := str(page.novel_line_kind)
	var speaker := "Narration" if kind == "narration" else str(page.speaker)
	var source_id := str(page.text_id)
	var voices: Array = page.get("quote_speakers", [])
	if voices.is_empty():
		history.record(speaker, displayed, kind, source_id)
		return
	var parts := _quoted_parts(displayed, voices.size())
	if parts.is_empty():
		history.record(speaker, displayed, kind, source_id)
		return
	for index in parts.size():
		var segment := str(parts[index]).strip_edges()
		if segment.is_empty(): continue
		var quoted := index % 2 == 1
		var byline := str(voices[index >> 1]) if quoted else speaker
		var segment_kind := str(page.quote_kind) if quoted else kind
		history.record(byline, segment, segment_kind, source_id.replace(":line:", ":line.%d:" % index))

static func _quoted_parts(words: String, count: int) -> PackedStringArray:
	for marks: Array in [["“","”"], ["«","»"], ["„","“"], ["「","」"], ['"','"']]:
		var parts := PackedStringArray()
		var at := 0
		for i in count:
			var start := words.find(str(marks[0]), at)
			var end := words.find(str(marks[1]), start + 1) if start >= 0 else -1
			if end <= start + 1: break
			parts.append(words.substr(at, start - at))
			parts.append(words.substr(start, end - start + 1))
			at = end + 1
		if parts.size() == count * 2 and words.find(str(marks[0]), at) < 0:
			parts.append(words.substr(at))
			return parts
	return PackedStringArray()
