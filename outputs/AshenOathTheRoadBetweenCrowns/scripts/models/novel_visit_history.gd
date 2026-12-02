extends RefCounted

## The ordinary history row already saves its speaker, displayed text and
## source ID. Keep the visit title in that ID for speech-only visits, which
## may outlive their sector pack. The last field can contain punctuation.
static func source(scene: Dictionary, beat: int, part: String) -> String:
	var prefix := "visit:%s:%d:%s:" % [scene.id, beat, part]
	return prefix + str(scene.title).strip_edges().left(mini(100, maxi(0, 200 - prefix.length())))

static func index_number(value: String) -> bool:
	return value.is_valid_int() and value.to_int() >= 0 and str(value.to_int()) == value

static func describe(row: Dictionary) -> Dictionary:
	if not row.get("text") is String or str(row.text).strip_edges().is_empty(): return {}
	var source_id := str(row.get("source_id", ""))
	var parts := source_id.split(":", true, 4)
	if parts.size() < 4 or not parts[1].is_valid_identifier() or not index_number(parts[2]): return {}
	var kind := str(row.get("kind", ""))
	var speaker := str(row.get("speaker", "")).strip_edges()
	var title := ""
	var byline := ""
	var repeat_key := ""
	var is_caption := false
	match parts[0]:
		"scene":
			if kind != "scene" or parts.size() != 5 or parts[3] not in ["before", "after", "inspect"] or not index_number(parts[4]): return {}
			title = speaker if not speaker.is_empty() else "Untitled scene"
			is_caption = true
			if parts[3] == "inspect": repeat_key = source_id
		"visit":
			if parts.size() != 5 or speaker.is_empty(): return {}
			var line := parts[3] == "line" or (parts[3].begins_with("line.") and index_number(parts[3].trim_prefix("line.")))
			if line and kind in ["speech", "narration", "thought", "writing"]:
				byline = "" if kind == "narration" else speaker
			elif parts[3] == "reply" and kind == "question" and speaker == "Kael":
				byline = "Kael chose"
			elif parts[3] == "result" and kind == "outcome" and speaker == parts[4]:
				byline = "Afterward"
			else:
				return {}
			title = parts[4].strip_edges()
			repeat_key = source_id
		"novel":
			# Existing commitment receipts have this exact option key and
			# speaker prefix. Unidentified older speech cannot be reassigned.
			if kind != "choice" or parts.size() != 4 or not speaker.begins_with("Kael · "): return {}
			var option_key := parts[3]
			if option_key.length() != 16 or option_key != option_key.to_lower() or not option_key.is_valid_hex_number(false): return {}
			title = speaker.trim_prefix("Kael · ").strip_edges()
			byline = "Kael chose"
			repeat_key = source_id
		_:
			return {}
	if title.is_empty(): return {}
	return {"key":"novel:" + parts[1] + ":" + title, "entry":"visit:" + parts[1], "title":title,
		"section":"Part %d" % (parts[2].to_int() + 1), "byline":byline, "repeat_key":repeat_key, "caption":is_caption}
