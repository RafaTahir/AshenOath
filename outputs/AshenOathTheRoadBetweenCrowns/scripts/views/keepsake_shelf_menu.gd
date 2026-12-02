extends RefCounted

const Shelf = preload("res://scripts/models/keepsake_shelf.gd")

var _station: WeakRef
var _slot := -1
var _snapshot: Dictionary = {}
var _shown_gift := ""
var _offered: Array[String] = []
var _generation := 0
var _view := -1
var _waiting_gift := ""
var _ticket := -1

func open(service, area: Node3D) -> void:
	_clear_wait(service)
	_station = weakref(area)
	if area == service.keepsake_shelf:
		_overview(service)
	else:
		var slot := int(area.get_meta("slot", -1))
		if not Shelf.position_name(slot).is_empty(): _detail(service, slot)

func _row(service, key: String, label: String) -> Dictionary:
	_offered.append(key)
	return {"type":"everyday_action", "operation":"keepsake", "shelf_owner":service.get_instance_id(),
		"shelf_generation":_generation, "shelf_choice":key, "choice_id":"shelf:" + key,
		"label":label, "record_in_history":false}

func _begin_page() -> void:
	_generation += 1
	_offered.clear()

func _show(service, words: String, rows: Array) -> void:
	service.host.get_tree().paused = true
	service.host.audio.set_game_paused(true)
	service.host.hud.show_dialogue({"name":"Greyfen’s keepsake shelf",
		"pages":[{"speaker":"Greyfen’s keepsake shelf", "speaker_id":"narrator", "text":words, "record_in_history":false}],
		"actions":rows})
	_view = service.host.hud._dialogue_view_generation

func _overview(service, receipt: String = "") -> void:
	_begin_page()
	_slot = -1
	var placed := Shelf.placements(service.host.story_state)
	var earned := Shelf.earned_gifts(service.content, service.host.story_state)
	var rows: Array = []
	for slot: int in Shelf.ORDER:
		var gift := Shelf.visible_gift(placed, earned, slot)
		var label := str(earned[gift].title) if not gift.is_empty() else "Empty"
		rows.append(_row(service, "slot:" + str(slot), Shelf.position_name(slot) + " · " + label))
	rows.append(_row(service, "leave", "Step away"))
	var words := "Greyfen’s keepsake shelf. Choose a space, facing the shelf from the village path."
	_show(service, receipt + "\n\n" + words if not receipt.is_empty() else words, rows)

func _detail(service, slot: int, notice: String = "") -> void:
	_begin_page()
	_slot = slot
	_snapshot = Shelf.placements(service.host.story_state).duplicate()
	var earned := Shelf.earned_gifts(service.content, service.host.story_state)
	var current := Shelf.visible_gift(_snapshot, earned, slot)
	_shown_gift = current
	var words := Shelf.position_name(slot) + " is empty."
	if not current.is_empty():
		words = "%s holds %s. If you replace or remove it, you still keep it." % [Shelf.position_name(slot), earned[current].title]
	elif earned.is_empty():
		words += " You haven’t received a gift for the shelf yet."
	var rows: Array = [_row(service, "overview", "Back to the shelf")]
	for id: String in earned:
		if id == current: continue
		var source_slot := Shelf.displayed_slot(_snapshot, id)
		var title := str(earned[id].title)
		var verb := "Replace with " if not current.is_empty() else ("Move " if source_slot >= 0 else "Place ")
		var label := verb + title
		if source_slot >= 0: label += " · from " + Shelf.position_name(source_slot).to_lower()
		rows.append(_row(service, "gift:" + id, label))
	if not current.is_empty(): rows.append(_row(service, "clear", "Take " + str(earned[current].title) + " off the shelf"))
	_show(service, notice + "\n\n" + words if not notice.is_empty() else words, rows)

func choose(service, action: Dictionary) -> void:
	var hud = service.host.hud
	var key := str(action.get("shelf_choice", ""))
	if action.get("shelf_owner") != service.get_instance_id() or action.get("shelf_generation") != _generation or key not in _offered: return
	if hud.dialogue_layer.visible or not service.host.get_tree().paused or hud._dialogue_view_generation != _view + 1: return
	_view = -1
	if not _at_shelf(service) or key == "leave":
		_clear_wait(service)
		service.host._resume_game()
	elif key == "overview":
		_clear_wait(service)
		_overview(service)
	elif key.begins_with("slot:"):
		_detail(service, key.trim_prefix("slot:").to_int())
	elif key == "retry":
		_change(service, _waiting_gift)
	else:
		_change(service, "" if key == "clear" else key.trim_prefix("gift:"))

func _at_shelf(service) -> bool:
	var host = service.host
	var area = _station.get_ref() if _station != null else null
	return is_instance_valid(area) and is_instance_valid(host.zone_root) and host.zone_root.is_ancestor_of(area) \
		and is_instance_valid(host.player) and not host.player.health_component.dead and not host.zone_transition_pending \
		and not host.zone_load_request_pending and not host._journey_load_pending() and area.global_position.distance_to(host.player.global_position) <= 2.8

func _change(service, gift: String) -> void:
	var placed := Shelf.placements(service.host.story_state)
	var earned := Shelf.earned_gifts(service.content, service.host.story_state)
	var current := Shelf.visible_gift(placed, earned, _slot)
	if placed != _snapshot or current != _shown_gift or (not gift.is_empty() and not earned.has(gift)):
		_clear_wait(service)
		_detail(service, _slot, "The shelf has changed. Choose again.")
		return
	if gift == current:
		_clear_wait(service)
		_overview(service)
		return
	var where := Shelf.position_name(_slot).to_lower()
	var receipt := ""
	if gift.is_empty():
		receipt = "%s is off the shelf and still yours. The %s space is empty." % [earned[current].title, where]
	else:
		var title := str(earned[gift].title)
		var source_slot := Shelf.displayed_slot(placed, gift)
		receipt = "%s now sits in the %s space." % [title, where]
		if source_slot >= 0: receipt += " The %s space is empty." % Shelf.position_name(source_slot).to_lower()
		if not current.is_empty(): receipt += " You still keep %s." % earned[current].title
		_waiting_gift = gift
		_ticket = _generation
		if not service.ensure_assets({"operation":"keepsake", "shelf_wait":_ticket, "shelf_owner":service.get_instance_id()}): return
	_clear_wait(service)
	service.host.story_state.set_flag("everyday_display", Shelf.rearranged(placed, _slot, gift))
	service.presentation.refresh_keepsakes()
	service.persist()
	_overview(service, receipt)

func loading_page(service, reason: String = "") -> void:
	_begin_page()
	var rows: Array = [_row(service, "overview", "Back to the shelf"), _row(service, "retry", "Check again" if reason.is_empty() else "Retry")]
	_show(service, "Preparing the keepsake for display." if reason.is_empty() else reason, rows)

func owns_loading_page(service, action: Dictionary) -> bool:
	var hud = service.host.hud
	return not _waiting_gift.is_empty() and action.get("shelf_owner") == service.get_instance_id() and action.get("shelf_wait") == _ticket \
		and hud.active_menu == "" and hud.dialogue_layer.is_visible_in_tree() and hud._dialogue_view_generation == _view

func assets_ready(service, action: Dictionary) -> void:
	if not owns_loading_page(service, action): return
	if _at_shelf(service):
		_change(service, _waiting_gift)
	else:
		_clear_wait(service)
		service.host._resume_game()

func _clear_wait(service) -> void:
	if service.pending_assets.get("operation") == "keepsake": service.pending_assets.clear()
	_waiting_gift = ""
	_ticket = -1
