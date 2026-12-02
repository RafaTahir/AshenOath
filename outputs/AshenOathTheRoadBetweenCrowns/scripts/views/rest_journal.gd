extends RefCounted

const Scenes = preload("res://scripts/story_world_scenes.gd")

static func open(service: Node, area: Node3D, action: Dictionary) -> void:
	var game: Variant = service.host
	var station := area.get_instance_id()
	var memories := Scenes.reflections(game.story_state)
	var id := str(action.get("reflection", ""))
	var selected: Dictionary = {}
	var rows: Array = []
	for memory: Dictionary in memories:
		if str(memory.id) == id:
			selected = memory
		var title := str(memory.title)
		if not str(memory.written).is_empty():
			title += " · In my own hand"
		rows.append(_action(station, str(memory.id), title))
	if selected.is_empty():
		rows.append(_close())
		var words := "Open a memory to read it or add a sentence of your own."
		if memories.is_empty():
			words = "The page is blank. When you have heard a conversation on the road, you can return to a resting place to write about it."
		_show(game, "A page of your own", words, rows)
		return

	var conversation: String = game.hud.text_history.world_conversation(str(selected.scene))
	if action.get("read_conversation", false) == true and not conversation.is_empty():
		_show(game, str(selected.title), conversation, [_action(station, id, "Back to the memory"), _close()])
		return
	var written := str(selected.written)
	var sentences: Array = selected.sentences
	var draft := str(action.get("draft", ""))
	var receipt := ""
	if str(action.get("operation", "")) == "reflection_choice":
		if str(action.get("previous", "")) != written:
			receipt = "This page has changed. Read the sentence here before editing it."
		elif (sentences.has(draft) or (draft.is_empty() and action.get("erase", false) == true)) and draft != written:
			game.story_state.set_flag("everyday_reflection:" + id, draft)
			written = draft
			service.persist()
			receipt = "Your sentence is on the page." if not draft.is_empty() else "Only the memory remains."
	elif action.has("draft") and (sentences.has(draft) or (draft.is_empty() and not written.is_empty())):
		var confirm := _action(station, id, "Write this sentence" if written.is_empty() else "Replace my sentence")
		confirm.merge({"operation": "reflection_choice", "draft": draft, "previous": written, "erase": draft.is_empty()}, true)
		var preview := "In my own hand\n" + draft
		if not written.is_empty():
			preview = "On the page\n" + written
			if draft.is_empty():
				confirm.label = "Erase my sentence"
			else:
				preview += "\n\nNew sentence\n" + draft
		_show(game, str(selected.title), preview, [confirm, _action(station, id, "Back to the memory"), _close()])
		return

	rows.clear()
	if not conversation.is_empty():
		var read := _action(station, id, "Read the lines I heard")
		read.read_conversation = true
		rows.append(read)
	for sentence: String in sentences:
		if sentence == written: continue
		var edit := _action(station, id, sentence)
		edit.draft = sentence
		rows.append(edit)
	if not written.is_empty():
		var erase := _action(station, id, "Erase my sentence…")
		erase.draft = ""
		rows.append(erase)
	rows.append(_action(station, "", "Back to my memories"))
	rows.append(_close())
	var body := str(selected.observed)
	if not written.is_empty():
		body += "\n\nIn my own hand\n" + written
	if not receipt.is_empty():
		body += "\n\n" + receipt
	_show(game, str(selected.title), body, rows)

static func _action(station: int, id: String, label: String) -> Dictionary:
	return {"type": "everyday_action", "operation": "reflect", "station": station,
		"reflection": id, "label": label, "record_in_history": false}

static func _close() -> Dictionary:
	return {"type": "close", "label": "Close the journal", "record_in_history": false}

static func _show(game: Variant, title: String, words: String, actions: Array) -> void:
	game.get_tree().paused = true
	game.audio.set_game_paused(true)
	game.hud.show_dialogue({"name": title,
		"pages": [{"speaker": title, "speaker_id": "narrator", "text": words, "record_in_history": false}],
		"actions": actions})
