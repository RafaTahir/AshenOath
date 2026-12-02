extends RefCounted

const SEAT_DISTANCE := 0.65
const SEAT_HINT := "Come close to the clear seat before sitting down."

static func kitchen(inventory: Node, area: Node3D, meals: Array) -> Dictionary:
	var rows: Array[String] = []
	var actions: Array = []
	for item: String in meals:
		var quote := recipe(inventory, item)
		var title: String = inventory.get_item_name(item)
		rows.append(title + " · " + str(quote.ingredients))
		actions.append({"type":"everyday_action", "operation":"cook", "item":item, "station":area.get_instance_id(),
			"choice_id":"cook_" + item, "label":"Prepare " + title, "available":quote.ok, "unavailable_reason":quote.reason})
	actions.append({"type":"close", "label":"Leave the kitchen"})
	return {"words":"\n".join(rows), "actions":actions}

static func recipe(inventory: Node, item: String) -> Dictionary:
	var status: Dictionary = inventory.recipe_status(item, true)
	if not status.has_recipe:
		return {"ok":false, "ingredients":"No recipe available.", "reason":"No kitchen recipe is available for this meal."}
	var lines: Array[String] = []
	var missing: Array[String] = []
	var foods: Dictionary = inventory.item_defs.get(item, {}).get("recipe_items", {})
	for id: String in foods:
		var title: String = inventory.get_item_name(id)
		var count: int = inventory.owned_count(id)
		if id == "fresh_fish":
			title = "fresh fish (river dace or copper perch)"
			count = inventory.fresh_fish_count()
		_ingredient(lines, missing, title, count, int(foods[id]))
	for id: String in status.required:
		_ingredient(lines, missing, id.replace("_", " "), int(inventory.ingredients.get(id, 0)), int(status.required[id]))
	var reason := str(status.reason)
	if not missing.is_empty():
		reason = "You still need " + " and ".join(missing) + "."
	return {"ok":bool(status.craftable), "ingredients":", ".join(lines), "reason":reason}

static func _ingredient(lines: Array[String], missing: Array[String], title: String, have: int, need: int) -> void:
	lines.append("%d %s (have %d)" % [need, title, have])
	if have < need: missing.append("%d %s" % [need - have, title])

static func add_meals(host: Node, area: Node3D, actions: Array, meals: Array) -> String:
	var packed := false
	for item: String in meals:
		if host.inventory.owned_count(item) <= 0: continue
		packed = true
		var quote := recovery(host, area, item)
		var name: String = host.inventory.get_item_name(item)
		actions.insert(actions.size() - 1, {"type":"everyday_action", "operation":"eat", "item":item, "station":area.get_instance_id(),
			"choice_id":"eat_" + item, "label":"Sit and eat " + name + " · " + str(quote.amounts),
			"available":quote.ok, "unavailable_reason":quote.reason})
	if not packed: return "There are no prepared meals in your pack."
	return SEAT_HINT if _away_from_seat(host, area) else "Meal choices show what you can recover now."

static func _away_from_seat(host: Node, area: Node3D) -> bool:
	return host.player.global_position.distance_to(area.global_position) > SEAT_DISTANCE

static func recovery(host: Node, area: Node3D, item: String) -> Dictionary:
	var effect: Dictionary = host.inventory.item_defs.get(item, {}).get("effect", {})
	var health: Node = host.player.health_component
	var energy: Node = host.player.stamina_component
	var hp := clampf(float(effect.get("heal", 0)), 0.0, maxf(0.0, health.max_health - health.health))
	var stamina := clampf(float(effect.get("stamina", 0)), 0.0, maxf(0.0, energy.max_stamina - energy.stamina))
	var reason := ""
	if not host.inventory.can_consume(item):
		reason = "There is no " + str(host.inventory.get_item_name(item)).to_lower() + " left in your pack."
	elif hp <= 0.0 and stamina <= 0.0:
		reason = "This meal would restore nothing right now. It stays packed."
	elif _away_from_seat(host, area):
		reason = SEAT_HINT
	return {"ok":reason.is_empty(), "reason":reason, "health":hp, "stamina":stamina,
		"amounts":"%s health, %s stamina" % [_amount(hp), _amount(stamina)]}

static func _amount(value: float) -> String:
	if value > 0.0 and value < 0.1: return "under 0.1"
	return str(int(value)) if value == floorf(value) else String.num(value, 1)

static func eat(host: Node, area: Node3D, item: String) -> Dictionary:
	var quote := recovery(host, area, item)
	if not quote.ok: return {"ok":false, "message":quote.reason}
	# Inventory observers see the completed recovery at the same save boundary.
	host.inventory.items[item] = host.inventory.owned_count(item) - 1
	host.player.health_component.heal(quote.health)
	host.player.stamina_component.restore(quote.stamina)
	host.inventory.changed.emit()
	return {"ok":true, "message":"The meal restored %s." % str(quote.amounts)}
