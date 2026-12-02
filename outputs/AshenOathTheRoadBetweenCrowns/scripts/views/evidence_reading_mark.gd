extends RefCounted

var _requested_id := ""
var _requested_generation := -1

func add_controls(reader: Node, story: Variant, entries: Array, detail: Dictionary) -> void:
	if story == null or not story.get("evidence_bookmark") is Dictionary:
		return
	if not detail.is_empty():
		var mark: Button = reader._preparation_button("Bookmark this place", "evidence_mark", reader._preparation_actions)
		mark.pressed.connect(_mark_passage.bind(reader, str(detail.id)))
		return
	var id := str(story.evidence_bookmark.get("id", ""))
	if id.is_empty():
		return
	for entry: Dictionary in entries:
		if str(entry.get("id", "")) == id:
			var resume: Button = reader._preparation_button("Resume bookmark\n" + str(entry.title), "evidence_resume", reader.craft_buttons)
			reader.craft_buttons.move_child(resume, 1)
			resume.pressed.connect(_request_resume.bind(reader, id))
			return

func _mark_passage(reader: Node, id: String) -> void:
	if reader._evidence_position_key != "record:" + id or not reader.inventory_text.is_visible_in_tree():
		return
	var story: Variant = reader._journal_context.get("state")
	if story == null:
		return
	var label: RichTextLabel = reader.inventory_text
	var paragraph_count := label.get_paragraph_count()
	if paragraph_count < 1:
		return
	var y := label.get_v_scroll_bar().value
	var paragraph := 0
	while paragraph + 1 < paragraph_count and label.get_paragraph_offset(paragraph + 1) <= y:
		paragraph += 1
	var fraction := clampf((y - label.get_paragraph_offset(paragraph)) / _height(label, paragraph), 0.0, 1.0)
	var paragraphs := label.get_parsed_text().split("\n")
	var anchor := paragraphs[paragraph].md5_text() if paragraph < paragraphs.size() and not paragraphs[paragraph].is_empty() else ""
	story.evidence_bookmark = {"id": id, "paragraph": paragraph, "fraction": fraction, "anchor": anchor}
	reader.view.journal_reader_view.set_operation_notice("Place bookmarked. Your next journey save will keep it.")

func _request_resume(reader: Node, id: String) -> void:
	var story: Variant = reader._journal_context.get("state")
	if story == null or str(story.evidence_bookmark.get("id", "")) != id:
		return
	reader._select_evidence_entry(id)
	if reader._evidence_position_key == "record:" + id:
		_requested_id = id
		_requested_generation = reader._inventory_generation

func restore_requested(reader: Node) -> bool:
	if _requested_id.is_empty():
		return false
	var id := _requested_id
	_requested_id = ""
	if _requested_generation != reader._inventory_generation or reader._evidence_position_key != "record:" + id or not reader.inventory_text.is_visible_in_tree():
		return false
	var story: Variant = reader._journal_context.get("state")
	if story == null or str(story.evidence_bookmark.get("id", "")) != id:
		return false
	var bookmark: Dictionary = story.evidence_bookmark
	var label: RichTextLabel = reader.inventory_text
	if label.get_paragraph_count() < 1:
		return false
	var paragraph := clampi(int(bookmark.paragraph), 0, label.get_paragraph_count() - 1)
	var anchor := str(bookmark.anchor)
	var paragraphs := label.get_parsed_text().split("\n")
	if not anchor.is_empty() and (paragraph >= paragraphs.size() or paragraphs[paragraph].md5_text() != anchor):
		for index in range(mini(paragraphs.size(), label.get_paragraph_count())):
			if paragraphs[index].md5_text() == anchor:
				paragraph = index
				break
	label.grab_focus()
	var bar := label.get_v_scroll_bar()
	bar.value = label.get_paragraph_offset(paragraph) + float(bookmark.fraction) * _height(label, paragraph)
	# The journal's own focus restore can run in the same layout frame.
	reader._capture_inventory_state()
	return true

func _height(label: RichTextLabel, paragraph: int) -> float:
	var bottom := label.get_paragraph_offset(paragraph + 1) if paragraph + 1 < label.get_paragraph_count() else float(label.get_content_height())
	return maxf(1.0, bottom - label.get_paragraph_offset(paragraph))
