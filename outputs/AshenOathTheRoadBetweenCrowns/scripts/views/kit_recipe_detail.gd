extends RefCounted

const Note = preload("res://scripts/models/field_recipe_note.gd")
const SCREEN := "recipe_detail"

var origin := ""
var item_id := ""
var _source_key := ""
var _context: Dictionary = {}
var _previous_screen := ""
var _previous_evidence_key := ""
var _on_stock: Callable
var _on_visibility: Callable
var _session := 0
var _refresh_queued := false

func open(panel, item: String, from_screen: String, focus_key: String, context: Dictionary) -> bool:
	var inventory = context.get("inventory")
	if not panel.view.get_tree().paused or not Note.supports(item) or Note.describe(inventory, panel._preparation_services, item).is_empty(): return false
	match from_screen:
		"touch_actions":
			if panel.active_menu != "touch_actions" or not panel.menu_layer.is_visible_in_tree(): return false
			panel._capture_menu_state()
		"return":
			if panel.preparation_screen_key() != "journal:return" or inventory.field_recipe_id != item: return false
			panel._capture_inventory_state()
		_: return false
	if not origin.is_empty(): _discard(panel)
	_session += 1
	origin = from_screen
	item_id = item
	_source_key = focus_key
	_context = context.duplicate()
	_previous_screen = panel._inventory_screen
	_previous_evidence_key = panel._evidence_position_key
	panel.prepare_gameplay_ui()
	panel._screen_generation += 1
	panel.menu_layer.hide()
	panel.active_menu = SCREEN
	panel._set_ui_pointer("journal")
	panel._inventory_screen = "recipe:" + item
	panel._evidence_position_key = ""
	panel._preparation_results.erase(panel._inventory_screen)
	panel._inventory_panes[panel._inventory_screen] = "reader"
	panel.navigation.screens[panel._inventory_screen] = {"focus":"journal_text", "scrolls":{"journal_text":0, "selected_actions":0}}
	panel.inventory_layer.show()
	_on_stock = _stock_changed.bind(weakref(panel))
	_on_visibility = _surface_changed.bind(weakref(panel))
	inventory.changed.connect(_on_stock)
	panel.inventory_layer.visibility_changed.connect(_on_visibility)
	draw(panel, false)
	return true

func receipt_key() -> String:
	return "recipe:%s:%d" % [item_id, _session]

func draw(panel, remember: bool = true) -> void:
	if origin.is_empty() or panel.active_menu != SCREEN or not panel.inventory_layer.is_visible_in_tree(): return
	if remember: panel._capture_inventory_state()
	panel._inventory_generation += 1
	panel._prepare_inventory_surface(true)
	panel._build_preparation_content(_context.inventory, _context.get("progression"), _context.get("state"), _context.get("quests"), "")
	panel._queue_responsive_layout()
	if not remember: panel.inventory_text.grab_focus()
	panel.view.call_deferred("_restore_inventory_state", panel._inventory_screen, panel._inventory_generation)

func back(panel) -> bool:
	if panel.active_menu != SCREEN or origin.is_empty(): return false
	var from_screen := origin
	var selected := item_id
	var key := _source_key
	var context := _context
	_discard(panel)
	panel.inventory_layer.hide()
	if from_screen == "touch_actions":
		panel.view.touch_quick_action_requested.emit("recipe_back:" + selected)
	else:
		panel.active_menu = ""
		var memory: Dictionary = panel.navigation.screens.get("journal:return", {})
		if context.inventory.field_recipe_id == selected:
			memory["focus"] = key
		else:
			memory["focus"] = "section:return" if panel._inventory_panes.get("journal:return") == "entries" else "journal_text"
		panel.navigation.screens["journal:return"] = memory
		panel.show_inventory(context.inventory, context.get("quests"), context.get("state"), context.get("progression"), "return")
	return true

func _stock_changed(panel_ref: WeakRef) -> void:
	var panel = panel_ref.get_ref()
	if panel == null or panel.active_menu != SCREEN or _refresh_queued: return
	# The operation owner rebuilds after craft, use and pin, with its receipt.
	if is_instance_valid(panel._game_owner) and panel._game_owner.preparation_action_in_progress: return
	_refresh_queued = true
	_refresh.call_deferred(panel_ref, _session)

func _refresh(panel_ref: WeakRef, session: int) -> void:
	if session != _session: return
	_refresh_queued = false
	var panel = panel_ref.get_ref()
	if panel != null: draw(panel)

func _surface_changed(panel_ref: WeakRef) -> void:
	var panel = panel_ref.get_ref()
	if panel != null and not panel.inventory_layer.visible: _discard(panel)

func _discard(panel) -> void:
	var inventory = _context.get("inventory")
	if is_instance_valid(inventory) and inventory.changed.is_connected(_on_stock): inventory.changed.disconnect(_on_stock)
	if panel.inventory_layer.visibility_changed.is_connected(_on_visibility): panel.inventory_layer.visibility_changed.disconnect(_on_visibility)
	if panel._inventory_screen == "recipe:" + item_id:
		panel._inventory_screen = _previous_screen
		panel._evidence_position_key = _previous_evidence_key
	_context = {}
	origin = ""
	item_id = ""
	_refresh_queued = false
	_session += 1
