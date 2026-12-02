extends RefCounted

const FIELD_REMEDIES := ["redroot_potion", "bitterleaf_tonic"]

static func supports(item_id: Variant) -> bool:
	return item_id is String and item_id in FIELD_REMEDIES

static func needed_at_plant(inventory, ingredient_id: String) -> int:
	if inventory == null or not supports(inventory.field_recipe_id):
		return 0
	var recipe: Dictionary = inventory.recipe_status(inventory.field_recipe_id)
	return int(recipe.missing.get(ingredient_id, 0))

static func describe(inventory, crafting, item_id: String = "") -> Dictionary:
	if inventory == null or crafting == null or crafting.inventory != inventory:
		return {}
	if item_id.is_empty():
		item_id = inventory.field_recipe_id
	if not supports(item_id):
		return {}
	var status: Dictionary = inventory.recipe_status(item_id)
	if not bool(status.get("has_recipe", false)):
		return {}
	var quote: Dictionary = crafting.quote(item_id)
	var names := {}
	var ingredient_doses: Array[int] = []
	for cost: Dictionary in quote.get("costs", []):
		names[cost.id] = cost.name
		if int(cost.required) > 0:
			ingredient_doses.append(_whole_doses(int(cost.owned), int(cost.required)))
	var required_items: Dictionary = status.get("required_items", {})
	for id: String in required_items:
		if int(required_items[id]) > 0:
			ingredient_doses.append(_whole_doses(inventory.owned_count(id), int(required_items[id])))
	var missing: Dictionary = status.get("missing", {}).duplicate()
	var shortages: Array[Dictionary] = []
	var list: Array[String] = []
	for id: String in missing:
		var name: String = str(names.get(id, inventory.get_item_name(id).replace("_", " ").capitalize()))
		var quantity := int(missing[id])
		shortages.append({"id": id, "name": name, "quantity": quantity})
		list.append("%d %s" % [quantity, name.to_lower()])
	var ready := bool(quote.get("ok", false))
	var craftable_doses := int(ingredient_doses.min()) if ready and not ingredient_doses.is_empty() else 0
	var reason := str(quote.get("reason", ""))
	var summary := reason
	if ready:
		summary = "Enough for 1 dose." if craftable_doses == 1 else "Enough for %d doses." % craftable_doses
	elif not list.is_empty():
		summary = "For one dose, gather %s." % " and ".join(list)
	return {
		"item_id": item_id,
		"name": inventory.get_item_name(item_id),
		"pinned": inventory.field_recipe_id == item_id,
		"carried": inventory.owned_count(item_id),
		"output_quantity": int(quote.get("output_quantity", 1)),
		"ready": ready,
		"craftable_doses": craftable_doses,
		"missing": missing,
		"shortages": shortages,
		"summary": summary,
		"reason": reason
	}

static func _whole_doses(owned: int, required: int) -> int:
	@warning_ignore("integer_division")
	return maxi(owned, 0) / required
