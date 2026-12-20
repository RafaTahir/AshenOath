extends "res://scripts/hud/hud_component.gd"
const SeenScenes = preload("res://scripts/models/seen_scene_history.gd")
const FieldPlate = preload("res://scripts/views/creature_field_plate.gd")
var _crow_revisit: Script
var _greyfen_revisit: Script
func set_operation_notice(message: String) -> void:
	inventory_notice_label.text = message
	inventory_notice_label.visible = _inventory_screen != "journal:atlas" or message != ""

func _journal_source_key(source: Variant) -> String:
	if not is_instance_valid(source):
		return "none"
	var id: int = source.get_instance_id()
	if not _journal_source_revisions.has(id):
		_journal_source_revisions[id] = 0
		if source.has_signal("changed"):
			source.connect("changed", _journal_source_changed.bind(id))
	return "%d:%d" % [id, int(_journal_source_revisions[id])]

func _journal_source_changed(id: int) -> void:
	_journal_source_revisions[id] = int(_journal_source_revisions.get(id, 0)) + 1

func _journal_model(key: String, sources: Array, build: Callable) -> Variant:
	for source in sources:
		key += "|" + _journal_source_key(source)
	if not _journal_models.has(key):
		if _journal_models.size() >= 32:
			_journal_models.erase(_journal_models.keys()[0])
		_journal_models[key] = build.callv([])
	var model: Variant = _journal_models[key]
	return model.duplicate(true) if model is Array or model is Dictionary else model

func history_visit_stop(entry_id: String, include_bearing: bool = false) -> Dictionary:
	if not entry_id.begins_with("visit:") or not is_instance_valid(_game_owner): return {}
	var state: Node = _game_owner.story_state
	var quests: Node = _game_owner.quests
	if not is_instance_valid(state) or not is_instance_valid(quests): return {}
	var scene_id := entry_id.trim_prefix("visit:")
	if not scene_id.is_valid_identifier() or int(state.get_flag("novel_step_" + scene_id, 0)) <= 0 or state.get_flag("novel_done_" + scene_id, false): return {}
	var zone := _journal_zone_id()
	var visits: Array = _journal_model("history_visits:" + zone, [state, quests], func() -> Variant:
		return preload("res://scripts/views/novel/novel_scenes.gd").optional_visits(state, quests, zone))
	for visit: Dictionary in visits:
		if visit.id == entry_id:
			return {"title":str(visit.title), "body":_entry_body(visit) if include_bearing else str(visit.body)}
	return {}

func _entry_body(entry: Dictionary) -> String:
	var body := str(entry.get("body", ""))
	if (entry.has("target_id") or entry.has("target_ids")) and is_instance_valid(_game_owner) and _game_owner.quest_hud_coordinator != null:
		var bearing: String = _game_owner.quest_hud_coordinator.bearing_to_journal_entry(_game_owner, entry)
		if not bearing.is_empty(): body += "\n" + bearing
	return body

func show_inventory(inventory: Variant, quests: Variant, story_state: Variant = null, progression: Variant = null, requested_section: String = "") -> void:
	prepare_gameplay_ui()
	if is_instance_valid(_game_owner): preload("res://scripts/greyfen_guidance.gd").learn(_game_owner, "journal")
	_capture_inventory_state()
	if requested_section != "":
		_journal_section_id = requested_section
		if requested_section not in ["evidence", _evidence_reference_section]:
			_evidence_reference_section = ""
			_evidence_reference_entry = ""
			_evidence_navigation.clear_returns()
	_inventory_screen = "journal:" + _journal_section_id
	_inventory_generation += 1
	_journal_context = {"inventory":inventory, "quests":quests, "state":story_state, "progression":progression}
	_set_ui_pointer("journal")
	inventory_layer.visible = true
	_show_journal_art(quests, story_state)
	var zone_id: String = _journal_zone_id()
	var sections: Array[Dictionary] = _journal_model("sections:" + zone_id, [quests, story_state], func() -> Variant: return StoryJournalPresenter.sections(quests, story_state, zone_id))
	if progression != null:
		sections.append({"id":"growth", "title":"Growth", "body":_journal_model("growth", [progression], func() -> Variant: return progression.get_summary_text()), "entries":[]})
	sections.append({"id":"quest_record", "title":"Quest Record", "body":_journal_model("quest_record", [quests], func() -> Variant: return str(quests.get_journal_text())), "entries":[]})
	if story_state != null:
		sections.append({"id":"greyfen_guide", "title":"Before the Road", "body":preload("res://scripts/greyfen_guidance.gd").journal(story_state), "entries":[]})
	sections.append({"id":"atlas","title":"Road Atlas","body":"","entries":[]})
	var current_section: Dictionary = {}
	for section: Dictionary in sections:
		if str(section.get("id", "")) == _journal_section_id:
			current_section = section
	if current_section.is_empty() and not sections.is_empty():
		current_section = sections[0]
		_journal_section_id = str(current_section.get("id", "return"))
		_inventory_screen = "journal:" + _journal_section_id
	var preparing: bool = _journal_section_id == "preparation"
	var growing: bool = _journal_section_id == "growth" and progression != null
	var evidence: bool = _journal_section_id == "evidence"
	var reference: Dictionary = {}
	if _evidence_reference_section == _journal_section_id and _evidence_reference_entry != "":
		reference = _journal_entry_from_sections(sections, _evidence_reference_section, _evidence_reference_entry)
		if reference.is_empty():
			_evidence_reference_section = ""
			_evidence_reference_entry = ""
			_evidence_navigation.clear_returns()
	var linked: bool = not reference.is_empty()
	_prepare_inventory_surface(preparing or growing or evidence or linked)
	var section_entries: Array = current_section.get("entries", [])
	if _journal_section_id == "return":
		var recipe_note := preload("res://scripts/models/field_recipe_note.gd").describe(inventory, _preparation_services)
		if not recipe_note.is_empty():
			section_entries = section_entries.duplicate()
			var carried := int(recipe_note.carried)
			var stock := "You carry %d %s." % [carried, "dose" if carried == 1 else "doses"]
			var recipe_body := stock + " " + str(recipe_note.summary)
			if not recipe_note.missing.is_empty() and is_instance_valid(_game_owner):
				var places := preload("res://scripts/models/field_herb_directions.gd").known_lines(inventory, story_state, _game_owner.removed_interactions, recipe_note.item_id, recipe_note.missing)
				if not places.is_empty(): recipe_body += "\n" + places
			section_entries.append({"id": "field_recipe_note", "title": "Pinned recipe · " + str(recipe_note.name),
				"body": recipe_body, "item_id": recipe_note.item_id})
	var reading: String = str(current_section.get("title", "Journal")).to_upper() + "\n\n" + str(current_section.get("body", ""))
	var paragraph_by_entry: Dictionary = {}
	for raw_entry: Variant in section_entries:
		if not raw_entry is Dictionary:
			continue
		var entry: Dictionary = raw_entry
		reading += "\n\n"
		paragraph_by_entry[str(entry.get("id", ""))] = reading.count("\n")
		reading += str(entry.get("title", "")) + "\n" + _entry_body(entry)
	_evidence_position_key = ""
	if linked:
		var heading := str(current_section.get("title", "Journal")).to_upper() + "\n\n" + str(reference.get("title", ""))
		var plate := str(reference.get("field_plate", ""))
		_add_evidence_return_controls()
		if plate.is_empty():
			inventory_text.text = heading + "\n\n" + str(reference.get("body", ""))
		elif plate == "stalker" and FieldPlate.has_foreleg():
			var turn := _preparation_button("Study the raised shoulder","stalker_field_pages",_preparation_actions)
			var notes := str(reference.get("body",""))
			FieldPlate.show_stalker(inventory_text,turn,heading,notes,bool(inventory_text.get_meta("stalker_foreleg_open",false)))
			turn.pressed.connect(FieldPlate.turn_stalker_page.bind(inventory_text,turn,heading,notes))
		else:
			inventory_text.text = heading
			FieldPlate.add_to_record(inventory_text, plate)
			inventory_text.add_text("\n\n" + str(reference.get("body", "")))
		_evidence_position_key = "reference:" + _evidence_reference_section + ":" + _evidence_reference_entry
		for link: Dictionary in reference.get("links", []):
			var source: Button = _preparation_button(str(link.get("label", "Source account")), "reference:" + str(link.get("entry_id", "")), _preparation_actions)
			source.pressed.connect(func(target: Dictionary = link) -> void: _open_evidence_reference(target))
	elif preparing:
		_build_preparation_content(inventory, progression, story_state, quests, reading)
	elif growing:
		_build_growth_content(progression)
	elif _journal_section_id == "atlas":
		inventory_text.hide()
		if is_instance_valid(_world_atlas):
			_journal_column.remove_child(_world_atlas); _world_atlas.queue_free()
		_world_atlas = load("res://scripts/world_atlas.gd").new()
		_world_atlas.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_journal_column.add_child(_world_atlas)
		_journal_column.move_child(_world_atlas,inventory_text.get_index()+1)
		var known: Dictionary = _game_owner.seamless_world.discovered_sectors if is_instance_valid(_game_owner) and _game_owner.seamless_world != null else {}
		var navigation := _navigation_model
		if is_instance_valid(_game_owner) and _game_owner.get("quest_hud_coordinator") != null:
			var areas: Array = _game_owner.interaction_area_cache if _game_owner.zone_root != null else []
			navigation = _game_owner.quest_hud_coordinator.build_navigation_model(_game_owner.player, zone_id, areas)
		var pin := preload("res://scripts/models/novel_visit_pin.gd").current(story_state)
		var visit := _journal_entry_from_sections(sections, "work", str(pin.id)) if not pin.is_empty() else {}
		_world_atlas.configure(zone_id, known, preload("res://scripts/campaign_revision.gd").from_state(story_state), navigation, quests, story_state, visit)
	elif not evidence:
		inventory_text.text = reading
	_add_preparation_heading("JOURNAL")
	if _journal_section_id == "return" and is_instance_valid(_game_owner):
		if _crow_revisit == null:
			_crow_revisit = load("res://scripts/views/novel/painted_crow_revisit.gd")
		if _crow_revisit.available(story_state):
			var crow := _preparation_button("Revisit The Painted Crow", "revisit_painted_crow", craft_buttons)
			crow.tooltip_text = "Follow Sella and Oren from the wagon yard into Wychwood."
			crow.accessibility_description = crow.tooltip_text
			crow.pressed.connect(_crow_revisit.from_journal.bind(_game_owner, crow))
		if _greyfen_revisit == null:
			_greyfen_revisit = load("res://scripts/views/novel/greyfen_people_revisit.gd")
		for id: String in _greyfen_revisit.MOMENTS:
			if not _greyfen_revisit.earned(story_state,id): continue
			var label: String = _greyfen_revisit.MOMENTS[id].button
			var revisit := _preparation_button(label, "revisit_"+id, craft_buttons)
			revisit.accessibility_description = "Watch this moment again from your journey through Greyfen."
			revisit.pressed.connect(_greyfen_revisit.from_journal.bind(_game_owner,revisit,id))
	if _journal_section_id == "return" and not text_history.entries.is_empty():
		var last_scene := SeenScenes.latest_cinematic(text_history.entries)
		if not last_scene.is_empty():
			var direct := _preparation_button("Read last scene · " + str(last_scene.title), "last_scene", craft_buttons)
			direct.pressed.connect(show_text_history.bind("journal:return", str(last_scene.id), true))
		var history_button := _preparation_button("Open Story History", "story_history", craft_buttons)
		history_button.pressed.connect(show_text_history.bind("journal:return"))
	if _journal_section_id == "greyfen_guide" and story_state != null and is_instance_valid(_game_owner):
		var guide_active: Variant = str(story_state.get_flag("greyfen_guide", "")) == "active"
		var guide_button: Variant = _preparation_button("Pause village guidance" if guide_active else "Resume village guidance", "guide_mode", craft_buttons)
		guide_button.pressed.connect(func() -> void: preload("res://scripts/greyfen_guidance.gd").set_mode(_game_owner,"paused" if guide_active else "active"))
	if current_section.has("meter"):
		var honor_meter: Variant = ProgressBar.new()
		honor_meter.min_value = -100
		honor_meter.max_value = 100
		honor_meter.value = int(current_section.meter)
		honor_meter.show_percentage = false
		honor_meter.custom_minimum_size.y = 12
		honor_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
		craft_buttons.add_child(honor_meter)
	var section_parent: Container = craft_buttons
	if evidence or linked:
		var section_grid: GridContainer = GridContainer.new()
		section_grid.columns = 2
		section_grid.add_theme_constant_override("h_separation", 8)
		section_grid.add_theme_constant_override("v_separation", 8)
		section_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		craft_buttons.add_child(section_grid)
		section_parent = section_grid
	for section: Dictionary in sections:
		var section_id: String = str(section.get("id", ""))
		var section_button: Button = _preparation_button(str(section.get("title", "")), "section:" + section_id, section_parent)
		section_button.toggle_mode = true
		section_button.button_pressed = section_id == _journal_section_id
		section_button.pressed.connect(func(id_value: String = section_id) -> void: _open_journal_section(id_value))
	if evidence:
		_build_evidence_content(quests, story_state, zone_id, sections)
	elif not preparing and not linked and not section_entries.is_empty():
		_add_preparation_heading("IN THIS SECTION")
		var visit_links := {}
		var pin := preload("res://scripts/models/novel_visit_pin.gd").current(story_state)
		if section_entries.any(func(row: Variant) -> bool: return row is Dictionary and str(row.get("pinned_visit_id", row.get("id", ""))).begins_with("visit:")):
			visit_links = SeenScenes.visit_links(text_history.entries)
		for raw_entry: Variant in section_entries:
			if not raw_entry is Dictionary:
				continue
			var entry: Dictionary = raw_entry
			var entry_id: String = str(entry.get("id", ""))
			var entry_button: Button = _preparation_button(str(entry.get("title", "Read entry")), "entry:" + entry_id, craft_buttons)
			if entry_id == "field_recipe_note":
				entry_button.tooltip_text = "Open recipe in Preparation"
				entry_button.pressed.connect(view.inventory_panel.open_recipe_detail.bind(str(entry.item_id), "return", "entry:" + entry_id, _journal_context))
				continue
			if _journal_section_id == "creatures":
				entry_button.pressed.connect(func(id_value: String = entry_id) -> void: _open_evidence_reference({"section_id":"creatures", "entry_id":id_value}))
				continue
			entry_button.pressed.connect(func(paragraph: int = int(paragraph_by_entry.get(entry_id, 0))) -> void:
				_set_inventory_pane("reader")
				inventory_text.scroll_to_paragraph(paragraph)
				inventory_text.grab_focus()
			)
			if entry.has("receipt"):
				var receipt := _preparation_button(str(entry.get("receipt_label", "Read the delivery record")), "receipt:" + entry_id, craft_buttons)
				receipt.pressed.connect(_open_evidence_reference.bind({"section_id": "evidence", "entry_id": entry.receipt}))
			var visit_id := str(entry.get("pinned_visit_id", entry_id))
			if visit_id.begins_with("visit:"):
				var selected: bool = pin.get("id", "") == visit_id
				if selected or _journal_section_id in ["work", "return"]:
					var moving := not selected and not pin.is_empty()
					var pin_label := "Unpin visit" if selected else ("Move pin here" if moving else "Pin this visit")
					var pin_button := _preparation_button(pin_label, "pin:" + visit_id, craft_buttons)
					var visit_title := str(entry.title).trim_prefix("Pick up again · ").trim_prefix("Pinned visit · ")
					pin_button.accessibility_name = pin_label + " · " + visit_title
					pin_button.tooltip_text = "Remove this visit’s pin from On Return and the dial." if selected else "Keep this visit in On Return and mark its next reachable stop on the dial."
					if moving: pin_button.tooltip_text = "Move the visit pin from %s to %s." % [pin.title, visit_title]
					pin_button.accessibility_description = pin_button.tooltip_text
					pin_button.pressed.connect(inventory_preference_requested.emit.bind("unpin_visit" if selected else "pin_visit", visit_id))
			if visit_links.has(visit_id):
				var visit_button := _preparation_button("Read this visit", "read:" + entry_id, craft_buttons)
				visit_button.accessibility_name = "Read this visit · " + str(entry.get("title", ""))
				visit_button.pressed.connect(show_text_history.bind("journal:" + _journal_section_id, str(visit_links[visit_id])))
			if entry_id == "work:opening_coat" and SeenScenes.has_coat_account(text_history.entries):
				var account := _preparation_button("Read Anwen’s coat conversation", "read_coat_account", craft_buttons)
				account.pressed.connect(show_text_history.bind("journal:work", SeenScenes.COAT_SCENE_ID))
	_add_preparation_close()
	if _evidence_position_key != "":
		var memory: Dictionary = _evidence_navigation.position(_evidence_position_key)
		if memory.is_empty():
			memory = {"focus":"journal_text" if linked or str(_evidence_navigation.selected_id) != "" else "evidence_filter:" + str(_evidence_navigation.filter_id), "index":0, "scrolls":{"journal_text":0, "journal_actions":0}}
		navigation.screens[_inventory_screen] = memory
	_queue_responsive_layout()
	view.call_deferred("_restore_inventory_state", _inventory_screen, _inventory_generation)

func _journal_zone_id() -> String:
	var zone_id: String = str(_preparation_context.get("zone_id", ""))
	if is_instance_valid(_game_owner):
		zone_id = str(_game_owner.get("current_zone_id"))
	return zone_id

func _journal_entry_from_sections(sections: Array, section_id: String, entry_id: String) -> Dictionary:
	for raw_section: Variant in sections:
		if not raw_section is Dictionary or str(raw_section.get("id", "")) != section_id:
			continue
		for raw_entry: Variant in raw_section.get("entries", []):
			if raw_entry is Dictionary and str(raw_entry.get("id", "")) == entry_id:
				return raw_entry
	return {}

func _show_journal_art(quests: Variant, state: Variant) -> void:
	if journal_art == null:
		return
	var path: Variant = "res://assets_external/ui/greyfen_menu_stylized.png"
	if not ResourceLoader.exists(path):
		journal_art.visible = false
		return
	var image: Variant = load(path) as Texture2D
	if image == null:
		return
	journal_art.texture = image
	journal_art.visible = true
