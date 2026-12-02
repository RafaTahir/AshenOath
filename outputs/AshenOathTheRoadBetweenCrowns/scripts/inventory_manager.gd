extends Node

const Ammo = preload("res://scripts/models/ammo_loadout_model.gd")
const FieldRecipeNote = preload("res://scripts/models/field_recipe_note.gd")
var _ammo_state: Dictionary = {}

signal changed
signal message(text: String)
signal oil_time_changed

var item_defs = {}
const STARTING_ITEMS = {
	"travel_bread": 2,
	"redroot_potion": 3,
	"bitterleaf_tonic": 1,
	"ash_bomb": 1,
	"moon_oil": 0,
	"rot_oil": 0,
	"iron_trap": 0,
	"standard_arrow": 24,
	"bodkin_arrow": 0,
	"ashfire_arrow": 0
}
const STARTING_INGREDIENTS = {
	"redroot": 2,
	"bitterleaf": 2,
	"mooncap": 1,
	"ash_salt": 2,
	"sparkstone": 1,
	"grave_moss": 1,
	"scrap_iron": 1
}
const STARTING_COIN := 15
var items: Dictionary = STARTING_ITEMS.duplicate(true)
var ingredients: Dictionary = STARTING_INGREDIENTS.duplicate(true)
var active_oil = ""
var oil_remaining_seconds := 0.0
var progression: Node
const OIL_STATE_VERSION := 1
const BASE_OIL_DURATION_SECONDS := 300.0
var coin = STARTING_COIN
const ITEM_TYPE_ORDER := ["ammo", "potion", "food", "bomb", "oil", "trap"]
const DEFAULT_QUICK_SLOTS := {"use_potion": "redroot_potion", "throw_bomb": "ash_bomb"}
const QUICK_SLOT_TYPES := {"use_potion": ["potion"], "throw_bomb": ["bomb", "trap", "distraction"]}
const KIT_CATEGORIES := ["equipment", "supplies", "ingredients"]
var quick_slots: Dictionary = DEFAULT_QUICK_SLOTS.duplicate()
var sort_mode := "type"
var kit_category := "supplies"
var field_recipe_id := ""
var weapon_upgrades: Array[String] = []
var reward_deliveries: Dictionary = {}
const MAX_BLADE_UPGRADE_BONUS := 3.0

func load_items(path: String) -> void:
	var parsed = _read_json(path)
	if typeof(parsed) == TYPE_DICTIONARY:
		item_defs = parsed
		for id: String in preload("res://scripts/saga_catalog.gd").REWARDS:
			var reward: Dictionary = preload("res://scripts/saga_catalog.gd").REWARDS[id]
			item_defs[id] = {"name":reward.name, "description":reward.description, "type":"keepsake", "effect":reward.effects}

func add_item(id: String, amount: int = 1) -> void:
	if get_item_type(id) == "ammo":
		add_ammo(id, amount)
		return
	items[id] = maxi(int(items.get(id, 0)) + amount, 0)
	changed.emit()

func add_ingredients(new_items: Dictionary) -> void:
	for id in new_items.keys():
		ingredients[id] = int(ingredients.get(id, 0)) + int(new_items[id])
	changed.emit()

func add_reward(reward: Dictionary) -> void:
	coin += int(reward.get("coin", 0))
	var reward_items: Dictionary = reward.get("items", {})
	for id in reward_items.keys():
		add_item(id, int(reward_items[id]))
	changed.emit()

func can_craft(id: String) -> bool:
	return bool(recipe_status(id).get("craftable", false))

func can_consume(id: String) -> bool:
	return item_defs.has(id) and get_item_type(id) != "keepsake" and int(items.get(id, 0)) > 0

func deliver_once(claim_id: String, reward: Dictionary) -> Dictionary:
	# A claimed delivery retains overflow, so collecting later cannot repeat XP
	# or the portion already received. These records belong to ordinary saves.
	if not reward_deliveries.has(claim_id):
		reward_deliveries[claim_id] = {"items": reward.get("items", {}).duplicate(true), "ingredients": reward.get("ingredients", {}).duplicate(true)}
	var delivery: Dictionary = reward_deliveries[claim_id]
	for id: String in delivery.get("items", {}).keys():
		var remaining := int(delivery.items[id])
		var count := remaining
		if get_item_type(id) == "ammo":
			count = mini(count, maxi(0, get_ammo_cap(id) - get_ammo_count(id)))
		items[id] = int(items.get(id, 0)) + count
		delivery.items[id] = remaining - count
	for id: String in delivery.get("ingredients", {}):
		ingredients[id] = int(ingredients.get(id, 0)) + int(delivery.ingredients[id])
		delivery.ingredients[id] = 0
	changed.emit()
	return delivery.duplicate(true)

func has_pending_delivery(claim_id: String) -> bool:
	for amount: Variant in reward_deliveries.get(claim_id, {}).get("items", {}).values():
		if int(amount) > 0:
			return true
	return false

func get_ammo_count(id: String) -> int:
	return int(items.get(id, 0)) if get_item_type(id) == "ammo" else 0

func get_ammo_cap(id: String) -> int:
	return int(Ammo.FAMILY_CAPS.get(id, item_defs.get(id, {}).get("cap", 0)))

func add_ammo(id: String, amount: int) -> int:
	if get_item_type(id) != "ammo": return 0
	var model: Ammo = _ammo_model()
	var before: int = model.count(id)
	if amount < 0:
		model.consume(id, mini(-amount, before))
	else:
		model.pickup(id, amount)
	items.merge(model.counts, true)
	_ammo_state = model.save_state()
	changed.emit()
	return model.count(id) - before

func _ammo_model() -> Ammo:
	var model: Ammo = Ammo.new()
	model.load_inventory({"items": items, "ammo_loadout": _ammo_state})
	return model

func oil_application_quote(id: String) -> Dictionary:
	var oil := get_item_type(id) == "oil"
	var duration := get_oil_duration_seconds(id) if oil else 0.0
	var remaining := maxf(oil_remaining_seconds, 0.0) if is_finite(oil_remaining_seconds) and active_oil != "" else 0.0
	var current := str(active_oil) if remaining > 0.0 else ""
	var mode := "coat" if current.is_empty() else ("refresh" if current == id else "replace")
	var full_seconds := maxi(ceili(duration), 0) if is_finite(duration) else 0
	var current_seconds := ceili(remaining)
	# The clock rounds up. A 4:59.8 coating still reads 5:00. Charge a
	# refresh only when the timer the player sees will actually increase.
	var added_seconds := maxi(0, full_seconds - current_seconds) if mode == "refresh" else full_seconds
	var reason := ""
	if not oil or duration <= 0.0 or not is_finite(duration):
		reason = "This coating has no usable duration."
	elif not can_consume(id):
		reason = "No %s left." % get_item_name(id)
	elif mode == "refresh" and added_seconds == 0:
		reason = "%s has %s remaining. Reapplying now would add no time." % [get_item_name(id), _oil_clock(current_seconds)]
	return {"available":reason.is_empty(), "reason":reason, "mode":mode, "current_id":current,
		"duration":duration, "remaining_time":_oil_clock(current_seconds), "full_time":_oil_clock(full_seconds),
		"added_seconds":added_seconds, "added_time":_oil_clock(added_seconds)}

func apply_oil_result(id: String) -> Dictionary:
	var quote := oil_application_quote(id)
	if not quote.available: return {"ok":false, "message":quote.reason, "quantity":0}
	var item_name := get_item_name(id)
	var words := "%s coats the bare blades for %s." % [item_name, quote.full_time]
	match str(quote.mode):
		"refresh": words = "%s refreshed. The timer gains %s and now reads %s." % [item_name, quote.added_time, quote.full_time]
		"replace": words = "%s replaces %s. The new coating lasts %s." % [item_name, get_item_name(quote.current_id), quote.full_time]
	items[id] = int(items[id]) - 1
	active_oil = id
	oil_remaining_seconds = float(quote.duration)
	changed.emit()
	return {"ok":true, "message":words + " One bottle used.", "quantity":1}

func apply_oil(id: String) -> bool:
	var result := apply_oil_result(id)
	if not result.ok: message.emit(result.message)
	return bool(result.ok)

func set_progression(service: Node) -> void:
	progression = service

func get_oil_duration_seconds(id: String) -> float:
	var duration := float(item_defs.get(id, {}).get("duration_seconds", BASE_OIL_DURATION_SECONDS))
	var multiplier := 1.0
	if is_instance_valid(progression):
		multiplier = float(progression.call("entitlement_effect", "saga_oil_duration_multiplier", 1.0))
	return duration * multiplier

func oil_time_text() -> String:
	return _oil_clock(maxi(ceili(oil_remaining_seconds), 0))

static func _oil_clock(seconds: int) -> String:
	return "%d:%02d" % [floori(float(seconds) / 60.0), seconds % 60]

func advance_oil(delta: float) -> void:
	if active_oil.is_empty() or not is_finite(delta) or delta <= 0.0:
		return
	var previous_seconds := ceili(oil_remaining_seconds)
	oil_remaining_seconds = maxf(0.0, oil_remaining_seconds - delta)
	if oil_remaining_seconds <= 0.0:
		var expired_name := get_item_name(active_oil)
		active_oil = ""
		changed.emit()
		message.emit("%s has worn off the blades." % expired_name)
	if ceili(oil_remaining_seconds) != previous_seconds:
		oil_time_changed.emit()

func get_item_type(id: String) -> String:
	return str(item_defs.get(id, {}).get("type", "misc"))

func owned_count(id: String) -> int:
	return int(id in weapon_upgrades) if get_item_type(id) == "blade_upgrade" else int(items.get(id, 0))

func fresh_fish_count() -> int:
	return owned_count("river_dace") + owned_count("copper_perch")

func blade_upgrade_bonus(blade_id: String) -> float:
	var bonus := 0.0
	for id: String in weapon_upgrades:
		var definition: Dictionary = item_defs.get(id, {})
		if str(definition.get("blade_id", "")) == blade_id:
			bonus += maxf(float(definition.get("effect", {}).get("blade_damage_bonus", 0)), 0.0)
	return minf(bonus, MAX_BLADE_UPGRADE_BONUS)

func ordered_item_ids() -> Array[String]:
	var result: Array[String] = []
	for id in item_defs.keys():
		result.append(str(id))
	for id in items:
		if str(id) not in result:
			result.append(str(id))
	result.sort_custom(func(a: String, b: String) -> bool:
		if sort_mode == "type" and get_item_type(a) != get_item_type(b):
			var a_order: int = ITEM_TYPE_ORDER.find(get_item_type(a))
			var b_order: int = ITEM_TYPE_ORDER.find(get_item_type(b))
			a_order = a_order if a_order >= 0 else ITEM_TYPE_ORDER.size()
			b_order = b_order if b_order >= 0 else ITEM_TYPE_ORDER.size()
			if a_order != b_order:
				return a_order < b_order
		var comparison: int = get_item_name(a).naturalnocasecmp_to(get_item_name(b))
		return comparison < 0 if comparison != 0 else a < b
	)
	return result

func ordered_ingredient_ids() -> Array[String]:
	var result: Array[String] = []
	for id in ingredients:
		result.append(str(id))
	result.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	return result

func quick_slot_for_item(id: String) -> String:
	for slot: String in QUICK_SLOT_TYPES:
		if get_item_type(id) in QUICK_SLOT_TYPES[slot]:
			return slot
	return ""

func quick_item(slot: String) -> String:
	return str(quick_slots.get(slot, DEFAULT_QUICK_SLOTS.get(slot, "")))

func set_quick_item(slot: String, id: String) -> bool:
	if not item_defs.has(id) or not QUICK_SLOT_TYPES.has(slot) or quick_slot_for_item(id) != slot:
		return false
	quick_slots[slot] = id
	changed.emit()
	return true

func set_field_recipe(item_id: String) -> bool:
	if item_id == field_recipe_id:
		return false
	if not item_id.is_empty():
		if not FieldRecipeNote.supports(item_id) or not recipe_status(item_id).get("has_recipe", false):
			return false
	field_recipe_id = item_id
	changed.emit()
	return true

func set_kit_preference(key: String, value: String) -> bool:
	if key == "sort" and value in ["name", "type"]:
		sort_mode = value
	elif key == "category" and value in KIT_CATEGORIES:
		kit_category = value
	else:
		return false
	changed.emit()
	return true

func recipe_status(id: String, at_kitchen: bool = false) -> Dictionary:
	var required: Dictionary = item_defs.get(id, {}).get("recipe", {})
	var requested_items: Dictionary = item_defs.get(id, {}).get("recipe_items", {})
	var required_items: Dictionary = {}
	for item: String in requested_items:
		var amount := int(requested_items[item])
		if item == "fresh_fish":
			var common := mini(owned_count("river_dace"), amount)
			if common > 0: required_items["river_dace"] = common
			if common < amount: required_items["copper_perch"] = amount - common
		else: required_items[item] = amount
	var missing: Dictionary = {}
	for item: String in required_items:
		if owned_count(item) < int(required_items[item]): missing[item] = int(required_items[item]) - owned_count(item)
	for ingredient in required.keys():
		var shortage := int(required[ingredient]) - int(ingredients.get(ingredient, 0))
		if shortage > 0:
			missing[ingredient] = shortage
	var has_recipe: bool = item_defs.has(id) and (not required.is_empty() or not requested_items.is_empty())
	var needs_kitchen := get_item_type(id) == "meal" and not at_kitchen
	var cap: int = get_ammo_cap(id) if get_item_type(id) == "ammo" else 0
	var full: bool = cap > 0 and int(items.get(id, 0)) >= cap
	var reason: String = ""
	if not has_recipe:
		reason = "There is no field recipe for this item."
	elif needs_kitchen:
		reason = "Prepare this meal at a safe kitchen."
	elif full:
		reason = "You cannot carry another %s." % get_item_name(id)
	elif not missing.is_empty():
		var names: Array[String] = []
		for ingredient in missing:
			names.append("%d %s" % [int(missing[ingredient]), str(ingredient).replace("_", " ")])
		reason = "You still need %s." % ", ".join(names)
	return {
		"required": required.duplicate(true),
		"required_items":required_items,
		"missing": missing,
		"has_recipe": has_recipe,
		"capacity": cap,
		"reason": reason,
		"craftable": has_recipe and missing.is_empty() and not full and not needs_kitchen
	}

func get_preparation_summary() -> Dictionary:
	var craftable: Array[String] = []
	for id in ordered_item_ids():
		if can_craft(id):
			craftable.append(id)
	return {
		"active_oil": active_oil,
		"oil_remaining_seconds": oil_remaining_seconds,
		"potions": int(items.get("redroot_potion", 0)) + int(items.get("bitterleaf_tonic", 0)),
		"bombs": int(items.get("ash_bomb", 0)),
		"traps": int(items.get("iron_trap", 0)),
		"craftable": craftable
	}

func craft(id: String) -> bool:
	var result: Dictionary = craft_result(id)
	message.emit(str(result.get("message", "")))
	return bool(result.get("ok", false))

func craft_result(id: String, returns: Dictionary = {}, at_kitchen: bool = false) -> Dictionary:
	var status: Dictionary = recipe_status(id, at_kitchen)
	if not bool(status.get("craftable", false)):
		var reason: String = str(status.get("reason", "This item cannot be crafted."))
		return {"ok": false, "operation": "craft", "item_id": id, "quantity": 0, "spent": {}, "remaining": {}, "reason": reason, "message": reason}
	var recipe: Dictionary = status.get("required", {})
	var spent: Dictionary = {}
	var spent_items: Dictionary = status.get("required_items", {})
	for item: String in spent_items: items[item] = owned_count(item) - int(spent_items[item])
	for ingredient in recipe.keys():
		spent[ingredient] = int(recipe[ingredient]) - clampi(int(returns.get(ingredient, 0)), 0, int(recipe[ingredient]))
		ingredients[ingredient] = int(ingredients.get(ingredient, 0)) - int(spent[ingredient])
	add_item(id, 1)
	return {"ok": true, "operation": "craft", "item_id": id, "quantity": 1, "spent": {"ingredients": spent, "items":spent_items}, "remaining": {"items": items.duplicate(true), "ingredients": ingredients.duplicate(true)}, "reason": "", "message": "Prepared %s. You now carry %d." % [get_item_name(id), int(items.get(id, 0))]}

func consume(id: String) -> bool:
	if not can_consume(id):
		message.emit("No %s left." % item_defs.get(id, {}).get("name", id))
		return false
	if get_item_type(id) == "ammo":
		return add_ammo(id, -1) == -1
	items[id] = int(items[id]) - 1
	changed.emit()
	return true

func get_item_name(id: String) -> String:
	return str(item_defs.get(id, {}).get("name", id))

func save_state() -> Dictionary:
	return _ammo_model().write_inventory({
		"items": items.duplicate(true), "ingredients": ingredients.duplicate(true),
		"active_oil": active_oil, "oil_version": OIL_STATE_VERSION, "oil_remaining_seconds": oil_remaining_seconds,
		"coin": coin, "quick_slots": quick_slots.duplicate(), "sort_mode": sort_mode,
		"kit_category": kit_category, "field_recipe_id": field_recipe_id, "weapon_upgrades": weapon_upgrades.duplicate(),
		"reward_deliveries": reward_deliveries.duplicate(true)
	})

func load_state(state: Dictionary, allow_legacy_oil := true) -> void:
	state = Ammo.migrate_inventory(state)
	_ammo_state = state.ammo_loadout.duplicate(true)
	# Missing legacy fields use the same defaults as a fresh load, never the
	# inventory belonging to the session that this save is replacing.
	items = STARTING_ITEMS.duplicate(true)
	ingredients = STARTING_INGREDIENTS.duplicate(true)
	var saved_items = state.get("items", {})
	if typeof(saved_items) == TYPE_DICTIONARY:
		for id in saved_items.keys():
			if typeof(id) != TYPE_STRING:
				continue
			var quantity := Ammo.quantity(saved_items[id])
			items[id] = quantity
	var saved_ingredients = state.get("ingredients", {})
	if typeof(saved_ingredients) == TYPE_DICTIONARY:
		for id in saved_ingredients.keys():
			if typeof(id) == TYPE_STRING:
				ingredients[id] = Ammo.quantity(saved_ingredients[id])
	var saved_oil := str(state.get("active_oil", ""))
	active_oil = ""
	oil_remaining_seconds = 0.0
	if get_item_type(saved_oil) == "oil":
		if allow_legacy_oil and not state.has("oil_version") and not state.has("oil_remaining_seconds"):
			# Legacy coatings were not consumable timers. Migrate once, without
			# charging another bottle or inheriting the previous journey's fitting.
			active_oil = saved_oil
			oil_remaining_seconds = get_oil_duration_seconds(saved_oil)
		elif typeof(state.get("oil_version")) in [TYPE_INT, TYPE_FLOAT] and state.get("oil_version") == OIL_STATE_VERSION:
			var remaining: Variant = state.get("oil_remaining_seconds")
			if typeof(remaining) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(remaining)) and float(remaining) > 0.0:
				active_oil = saved_oil
				oil_remaining_seconds = minf(float(remaining), get_oil_duration_seconds(saved_oil))
	coin = Ammo.quantity(state.get("coin", STARTING_COIN))
	quick_slots = DEFAULT_QUICK_SLOTS.duplicate()
	var saved_slots: Variant = state.get("quick_slots", {})
	if saved_slots is Dictionary:
		for slot: String in DEFAULT_QUICK_SLOTS:
			var item_id: String = str(saved_slots.get(slot, ""))
			if item_defs.has(item_id) and quick_slot_for_item(item_id) == slot:
				quick_slots[slot] = item_id
	sort_mode = "name" if str(state.get("sort_mode", "type")) == "name" else "type"
	var saved_recipe: Variant = state.get("field_recipe_id")
	field_recipe_id = saved_recipe if FieldRecipeNote.supports(saved_recipe) else ""
	var saved_category: String = str(state.get("kit_category", "supplies"))
	kit_category = saved_category if saved_category in KIT_CATEGORIES else "supplies"
	weapon_upgrades.clear()
	reward_deliveries.clear()
	var saved_deliveries: Variant = state.get("reward_deliveries", {})
	if saved_deliveries is Dictionary:
		for claim: Variant in saved_deliveries:
			if not claim is String or not claim.begins_with("saga:") or not saved_deliveries[claim] is Dictionary:
				continue
			var delivery := {"items": {}, "ingredients": {}}
			for category: String in delivery:
				var quantities: Variant = saved_deliveries[claim].get(category, {})
				if quantities is Dictionary:
					for id: Variant in quantities:
						if id is String and (item_defs.has(id) if category == "items" else STARTING_INGREDIENTS.has(id)):
							delivery[category][id] = Ammo.quantity(quantities[id])
			reward_deliveries[claim] = delivery
	var saved_upgrades: Variant = state.get("weapon_upgrades", [])
	if saved_upgrades is Array:
		for id: Variant in saved_upgrades:
			if id is String and get_item_type(id) == "blade_upgrade" and id not in weapon_upgrades:
				weapon_upgrades.append(id)
	changed.emit()

func _read_json(path: String):
	if not FileAccess.file_exists(path):
		push_warning("Missing JSON: %s" % path)
		return {}
	var file = FileAccess.open(path, FileAccess.READ)
	var parsed = JSON.parse_string(file.get_as_text())
	return parsed if parsed != null else {}
func reset_starting_loadout() -> void:
	_ammo_state.clear()
	reward_deliveries.clear()
	items = STARTING_ITEMS.duplicate(true)
	ingredients = STARTING_INGREDIENTS.duplicate(true)
	active_oil = ""
	oil_remaining_seconds = 0.0
	coin = STARTING_COIN
	quick_slots = DEFAULT_QUICK_SLOTS.duplicate()
	sort_mode = "type"
	kit_category = "supplies"
	field_recipe_id = ""
	weapon_upgrades.clear()
	changed.emit()
