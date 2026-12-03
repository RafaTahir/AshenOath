extends RefCounted

const CrowMoment = preload("res://scripts/models/painted_crow_moment.gd")
const History = preload("res://scripts/dialogue_history.gd")
const Visit = preload("res://scripts/models/novel_visit_history.gd")

const COAT_SCENE_ID := "opening_care_coat"
const COAT_TITLE := "The coat on Anwen’s bench"
const COAT_CATALOG_PREFIX := "interaction_scenes.opening_care_coat."
const SourceCatalog = preload("res://scripts/source_text.gd")
# Authored speech ID suffix, speaker, and the English catalog key used for
# exact identification when an older native speech row had no source ID.
const COAT_LINES := {
	"orens_coat": ["Anwen", "greeting"],
	"red_stitches": ["Narrator", "lines.0.text"],
	"mending_question": ["Kael", "lines.1.text"],
	"oren_mended": ["Anwen", "lines.2.text"],
	"why_coat_remained": ["Anwen", "lines.3.text"],
	"bench_space": ["Narrator", "lines.4.text"]
}

## A reading copy of witnessed passages. Source IDs identify a work across
## interruptions and beats. The saved row order is the order Kael saw it in.
static func collect(rows: Array[Dictionary]) -> Array[Dictionary]:
	var groups := {}
	var legacy_counts := {}
	for index in range(maxi(0, rows.size() - History.CAPACITY), rows.size()):
		var row := rows[index]
		var coat_line := _coat_line_at(rows, index)
		var visit := Visit.describe(row)
		if row.get("kind") != "scene" and not coat_line and visit.is_empty(): continue
		if not row.get("text") is String: continue
		var words := str(row.text).strip_edges()
		if words.is_empty(): continue
		var title := str(row.get("speaker", "")).strip_edges()
		if title.is_empty(): title = "Untitled scene"
		var id := str(row.get("source_id", "")).split(":")
		# Without a recognized ID there is no evidence that even identically
		# titled adjacent captions belong to the same event.
		var key := ""
		var section := ""
		var repeat_key := ""
		var card := false
		var crow := CrowMoment.identity(row)
		if coat_line:
			key = COAT_SCENE_ID
			words = title + "\n" + words
			title = COAT_TITLE
		elif not visit.is_empty():
			key = visit.key
			title = visit.title
			section = visit.section
			repeat_key = visit.repeat_key
			if not str(visit.byline).is_empty(): words = str(visit.byline) + "\n" + words
		elif not crow.is_empty() or (id.size() == 3 and id[0] == "scene" and id[1] == "painted_crow" and _index(id[2])):
			# Each prologue card stores both the memory title and its own heading.
			var divider := title.find(" · ")
			if divider > 0 and divider + 3 < title.length():
				section = title.substr(divider + 3)
				title = title.left(divider)
				key = "memory:painted_crow:" + title
				if not crow.is_empty(): repeat_key = str(row.source_id)
				card = true
		if key.is_empty():
			var fingerprint := JSON.stringify([row.get("source_id", ""), title, words]).sha256_text()
			var occurrence := int(legacy_counts.get(fingerprint, 0))
			legacy_counts[fingerprint] = occurrence + 1
			key = "legacy:%s:%d" % [fingerprint, occurrence]
		if not groups.has(key):
			groups[key] = {"id":key, "title":title, "visit_entry_id":str(visit.get("entry", "")), "passages":[], "sections":{}, "repeats":{}, "card":card, "has_dialogue":false, "last_cinematic_index":-1}
		var group: Dictionary = groups[key]
		group["last_passage_index"] = _passage_index(group, section, words, repeat_key)
		if not crow.is_empty(): group.passages[int(group.last_passage_index)]["crow_moment"] = crow
		if row.get("kind") == "scene":
			group.last_cinematic_index = group.last_passage_index
		elif not visit.is_empty():
			group.has_dialogue = true
		group["last_seen"] = index
	var result: Array[Dictionary] = []
	for group: Dictionary in groups.values():
		var lines := PackedStringArray([str(group.title)])
		var previous := ""
		var next_paragraph := str(group.title).count("\n") + 2
		var last_passage_paragraph := 0
		var last_cinematic_paragraph := 0
		var moments: Array[Dictionary] = []
		for page in group.passages.size():
			var passage: Dictionary = group.passages[page]
			var section := str(passage.section)
			var block := str(passage.words)
			if (bool(group.card) or group.sections.size() > 1) and section != previous:
				block = section + "\n" + block
			if passage.has("crow_moment"): moments.append({"key":passage.crow_moment,"paragraph":next_paragraph})
			if page == int(group.last_passage_index): last_passage_paragraph = next_paragraph
			if page == int(group.last_cinematic_index): last_cinematic_paragraph = next_paragraph
			next_paragraph += block.count("\n") + 2
			lines.append(block)
			previous = section
		result.append({"id":group.id, "title":group.title, "visit_entry_id":group.visit_entry_id, "text":"\n\n".join(lines), "last_seen":group.last_seen,
			"last_passage_paragraph":last_passage_paragraph, "last_cinematic_paragraph":last_cinematic_paragraph,
			"has_visit_dialogue":group.has_dialogue,"crow_moments":moments})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.last_seen) < int(b.last_seen))
	return result

## A repeated identified line or inspection can reopen its original page.
## Different wording or a different speaker still forms a new observation.
static func _passage_index(group: Dictionary, section: String, words: String, repeat_key: String) -> int:
	var next: int = group.passages.size()
	if not repeat_key.is_empty():
		var captions: Dictionary = group.repeats.get(repeat_key, {})
		if captions.has(words):
			return int(captions[words])
		captions[words] = next
		group.repeats[repeat_key] = captions
	group.passages.append({"section":section, "words":words})
	group.sections[section] = true
	return next

## Limit formatting to the newest caption's source family. Use collect's exact
## grouping (including legacy occurrence IDs) and retain its original row index.
static func latest_cinematic(rows: Array[Dictionary]) -> Dictionary:
	var first := maxi(0, rows.size() - History.CAPACITY)
	var newest := -1
	for index in range(rows.size() - 1, first - 1, -1):
		var row := rows[index]
		if row.get("kind") == "scene" and row.get("text") is String and not str(row.text).strip_edges().is_empty():
			newest = index
			break
	if newest < 0: return {}
	var visit := Visit.describe(rows[newest])
	if not visit.is_empty():
		# Keep surrounding dialogue in this reading copy, even if the last
		# thing Kael did was choose a reply. The shortcut still lands on film.
		var witnessed: Array[Dictionary] = []
		for index in range(first, rows.size()):
			if Visit.describe(rows[index]).get("key", "") == visit.key: witnessed.append(rows[index])
		var reading: Dictionary = collect(witnessed).front()
		reading.last_seen = newest
		reading.last_passage_paragraph = reading.last_cinematic_paragraph
		return reading
	var source := str(rows[newest].get("source_id", ""))
	var parts := source.split(":")
	var family := ""
	if parts.size() >= 3 and parts[0] == "scene" and parts[1].is_valid_identifier():
		family = "scene:" + parts[1] + ":"
	var matching: Array[Dictionary] = []
	for index in range(first, newest + 1):
		var row := rows[index]
		if row.get("kind") != "scene": continue
		var other := str(row.get("source_id", ""))
		if other == source or (not family.is_empty() and other.begins_with(family)):
			matching.append(row)
	var scene: Dictionary = collect(matching).back()
	scene["last_seen"] = newest
	return scene

## The journal can link to a visit whose only remaining row is a caption or
## an old commitment. No title, speaker, or next action comes from quest flags.
static func visit_links(rows: Array[Dictionary]) -> Dictionary:
	var links := {}
	for index in range(maxi(0, rows.size() - History.CAPACITY), rows.size()):
		var visit := Visit.describe(rows[index])
		if not visit.is_empty(): links[visit.entry] = visit.key
	return links

static func has_coat_account(rows: Array[Dictionary]) -> bool:
	for index in rows.size():
		if _coat_line_at(rows, index):
			return true
	return false

static func _coat_line_at(rows: Array[Dictionary], index: int) -> bool:
	var row := rows[index]
	var line := _coat_line(row)
	if line.is_empty(): return false
	if line != "mending_question" or not str(row.get("source_id", "")).is_empty():
		return true
	# Kael's short question can belong to another conversation. Without an
	# authored ID keep it only beside one of its actual recorded neighbors.
	return (index > 0 and _coat_line(rows[index - 1]) == "red_stitches") or (index + 1 < rows.size() and _coat_line(rows[index + 1]) == "oren_mended")

static func _coat_line(row: Dictionary) -> String:
	if row.get("kind") != "speech": return ""
	var speaker := str(row.get("speaker", "")).strip_edges()
	var words := str(row.get("text", "")).strip_edges()
	if speaker.is_empty() or words.is_empty(): return ""
	var source_id := str(row.get("source_id", ""))
	if source_id.begins_with(COAT_SCENE_ID + "."):
		var suffix := source_id.trim_prefix(COAT_SCENE_ID + ".")
		return suffix if COAT_LINES.has(suffix) else ""
	if not source_id.is_empty() and not source_id.begins_with(COAT_CATALOG_PREFIX):
		return ""
	var recorded_speaker := speaker.trim_suffix(" - recorded account")
	for suffix: String in COAT_LINES:
		var part: Array = COAT_LINES[suffix]
		var catalog_id := COAT_CATALOG_PREFIX + str(part[1])
		if source_id == catalog_id:
			return suffix
		if source_id.is_empty() and recorded_speaker == str(part[0]) and words == SourceCatalog.text(catalog_id):
			return suffix
	return ""

static func _index(value: String) -> bool:
	return value.is_valid_int() and value.to_int() >= 0 and str(value.to_int()) == value
