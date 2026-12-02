extends RefCounted

const CAPACITY := 400
const PAGE_SIZE := 8
const TITLE_LIMIT := 100
const TEXT_LIMIT := 12000
var entries: Array[Dictionary] = []

func record(speaker: String, text: String, kind: String = "speech", source_id: String = "") -> void:
	text = text.strip_edges()
	if text.is_empty():
		return
	if not entries.is_empty():
		var previous: Dictionary = entries.back()
		if previous.get("speaker", "") == speaker and previous.get("text", "") == text:
			var previous_kind: String = str(previous.get("kind", "speech"))
			var prior_source := str(previous.get("source_id", ""))
			if previous_kind == kind and prior_source == source_id.left(200): return
			# A different visit can contain the very same literal question or
			# spoken line. Preserve its identity without changing ordinary logs.
			var visit_row := source_id.begins_with("visit:") or prior_source.begins_with("visit:")
			visit_row = visit_row or (kind == "choice" and source_id.begins_with("novel:")) or (previous_kind == "choice" and prior_source.begins_with("novel:"))
			if not visit_row and previous_kind != "scene" and kind != "scene": return
	entries.append({"speaker": speaker.left(TITLE_LIMIT), "text": text.left(TEXT_LIMIT), "kind": kind, "source_id": source_id.left(200)})
	while entries.size() > CAPACITY:
		entries.pop_front()

## Compact HUD pages can reflow while someone is reading. Grow the one
## receipt only as its text is presented, even across a change of layout.
func record_visible_outcome(title: String, words: String, source_id: String) -> void:
	var text := words.strip_edges().left(TEXT_LIMIT)
	if text.is_empty(): return
	for index in range(entries.size() - 1, -1, -1):
		var row := entries[index]
		if row.kind != "outcome" or row.source_id != source_id: continue
		var previous := str(row.text)
		if text == previous or previous.begins_with(text + " "): return
		if text.begins_with(previous + " "):
			row.text = text
			return
		break
	record(title, text, "outcome", source_id)

func save_state() -> Array:
	return entries.duplicate(true)

func load_state(raw: Variant) -> void:
	entries.clear()
	if typeof(raw) != TYPE_ARRAY:
		return
	for value in raw.slice(maxi(0, raw.size() - CAPACITY)):
		if typeof(value) == TYPE_DICTIONARY and typeof(value.get("text")) == TYPE_STRING:
			record(str(value.get("speaker", "")), str(value.text), str(value.get("kind", "speech")), str(value.get("source_id", "")))

func text() -> String:
	return _text_between(entries, 0, entries.size())

func world_conversation(scene_id: String) -> String:
	if scene_id.is_empty(): return ""
	var first := "world:" + scene_id + ":turn:"
	var joined := "world:" + scene_id + ":joined:turn:"
	var lines := PackedStringArray()
	var seen: Dictionary = {}
	for entry: Dictionary in entries:
		var source := str(entry.get("source_id", ""))
		if not source.begins_with(first) and not source.begins_with(joined): continue
		var line := _entry_text(str(entry.speaker), str(entry.text), "")
		if seen.get(source, "") == line: continue
		seen[source] = line
		lines.append(line)
	return "\n\n".join(lines)

func page_from_latest(offset: int, choices_only: bool = false) -> Dictionary:
	var rows: Array[Dictionary] = entries
	if choices_only:
		rows = []
		for entry: Dictionary in entries:
			if entry.get("kind", "speech") == "choice":
				rows.append(entry)
	var total := rows.size()
	var oldest := maxi(0, ceili(float(total) / PAGE_SIZE) - 1)
	var page := clampi(offset, 0, oldest)
	var end := total - page * PAGE_SIZE
	var start := maxi(0, end - PAGE_SIZE)
	return {"offset": page, "first": start + 1 if total > 0 else 0, "last": end, "total": total,
		"earlier": start > 0, "newer": end < total, "text": "Your recorded choices will appear here." if choices_only and total == 0 else _text_between(rows, start, end)}

func _text_between(rows: Array[Dictionary], start: int, end: int) -> String:
	var result := PackedStringArray()
	for index in range(start, end):
		var entry := rows[index]
		var label := str({"scene":"Scene", "outcome":"Outcome"}.get(entry.get("kind", "speech"), ""))
		result.append(_entry_text(str(entry.get("speaker", "The road")), str(entry.get("text", "")), label))
	return "\n\n".join(result) if not result.is_empty() else "Conversations, choices you make, and captions from scenes you watch will appear here."

static func latest_saved_scene(raw: Variant) -> String:
	if not raw is Array: return ""
	var start := maxi(0, raw.size() - CAPACITY)
	for index in range(raw.size() - 1, start - 1, -1):
		var entry: Variant = raw[index]
		if not entry is Dictionary or not entry.get("kind") is String or entry.kind != "scene": continue
		if not entry.get("speaker") is String or not entry.get("text") is String: continue
		var title := str(entry.speaker).strip_edges().left(TITLE_LIMIT)
		var words := str(entry.text).strip_edges().left(TEXT_LIMIT)
		if not title.is_empty() and not words.is_empty():
			return _entry_text(title, words, "Last scene")
	return ""

static func _entry_text(title: String, words: String, label: String) -> String:
	return (label + " · " if not label.is_empty() else "") + title + "\n" + words
