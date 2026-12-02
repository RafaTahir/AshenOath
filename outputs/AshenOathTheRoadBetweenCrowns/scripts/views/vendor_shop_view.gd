extends "res://scripts/hud/hud_component.gd"
func show_vendor(vendor_id: String, vendor_service: Variant, inventory: Variant, quests: Variant = null, story_state: Variant = null) -> void:
	prepare_gameplay_ui()
	_capture_inventory_state()
	_evidence_position_key = ""
	_inventory_screen = "vendor:" + vendor_id
	_inventory_generation += 1
	_vendor_context = {"id":vendor_id, "service":vendor_service, "inventory":inventory, "quests":quests, "state":story_state}
	_set_ui_pointer("journal")
	inventory_layer.visible = true
	_prepare_inventory_surface(true)
	var vendor: Dictionary = vendor_service.get_vendor(vendor_id)
	var heading: String = "%s\n%s\nCoin: %d\n\n" % [str(vendor.get("name", "Vendor")).to_upper(), str(vendor.get("subtitle", "")), int(inventory.coin)]
	var selection: Dictionary = _preparation_selection.get(_inventory_screen, {})
	var display: Dictionary = vendor_service.presentation(vendor_id, str(selection.get("id", "")), inventory, story_state, quests)
	var selected_id: String = str(display.selected_id)
	_preparation_selection[_inventory_screen] = {"kind": "item", "id": selected_id}
	inventory_text.text = heading + "Supplies and fittings"
	if selected_id != "":
		var quote: Dictionary = display.quote
		var received_id: String = str(quote.get("item_id", selected_id))
		var preparation_progression: Variant = _journal_context.get("progression")
		if is_instance_valid(_game_owner):
			preparation_progression = _game_owner.get("progression") if is_instance_valid(_game_owner) else null
		var detail: Dictionary = PreparationViewModel.item_detail(received_id, inventory, preparation_progression, _preparation_context, story_state, quests)
		detail["actions"] = []
		inventory_text.text = heading + PreparationPanel.item_text(detail) + "\n" + PreparationPanel.purchase_text(quote)
		var buy: Button = _preparation_button(str(display.purchase_label), "action:buy:" + selected_id, _preparation_actions, bool(quote.get("ok", false)))
		buy.pressed.connect(func(id_value: String = selected_id) -> void: vendor_purchase_requested.emit(vendor_id, id_value, 1))
		if bool(display.bundle):
			var amount := int(display.bundle_quantity)
			var bundle_label := "Buy %d · %d coin" % [amount, int(display.bundle_price)]
			var bundle := _preparation_button(bundle_label, "action:buy5:" + selected_id, _preparation_actions)
			bundle.pressed.connect(func(): vendor_purchase_requested.emit(vendor_id, selected_id, amount))
		if vendor_id == "mira_apothecary" and selected_id == received_id and is_instance_valid(_game_owner):
			var directions := preload("res://scripts/models/field_herb_directions.gd")
			if directions.has_new_directions(inventory, story_state, received_id):
				var notes := _preparation_button("Copy Mira’s gathering directions", "action:field_notes:" + selected_id, _preparation_actions)
				notes.pressed.connect(func(): action_selected.emit({"type": "mira_field_directions", "item_id": received_id}))
			var places: String = directions.known_lines(inventory, story_state, _game_owner.removed_interactions, received_id)
			if not places.is_empty():
				inventory_text.text += "\n\nField notes\n" + places
	_add_preparation_heading("SUPPLIES AND SERVICES")
	for entry: Dictionary in display.entries:
		var request_id: String = str(entry.id)
		var title := "%s · %s" % [str(entry.title), str(entry.terms)]
		var entry_button: Button = _preparation_button(title, "item:" + request_id, craft_buttons)
		entry_button.toggle_mode = true
		entry_button.button_pressed = selected_id == request_id
		entry_button.pressed.connect(func(id_value: String = request_id) -> void: _select_preparation_entry("item", id_value))
	var surplus: Array = display.surplus
	if not surplus.is_empty():
		_add_preparation_heading("SELL SURPLUS · ROAD RESERVES RETAINED")
		for offer: Dictionary in surplus:
			var item_id: String = str(offer.item_id)
			var sale_label := "Sell 1 %s\n+%d coin · Keep %d" % [inventory.get_item_name(item_id), int(offer.total_price), int(offer.after)]
			var sale := _preparation_button(sale_label, "action:sell:" + item_id, craft_buttons)
			sale.tooltip_text = str(offer.message)
			sale.pressed.connect(func(id_value: String = item_id) -> void: vendor_sale_requested.emit(vendor_id,id_value,1))
	_add_preparation_close()
	_queue_responsive_layout()
	view.call_deferred("_restore_inventory_state", _inventory_screen, _inventory_generation)
