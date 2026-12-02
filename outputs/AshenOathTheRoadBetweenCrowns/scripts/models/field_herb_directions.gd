extends RefCounted

const Note = preload("res://scripts/models/field_recipe_note.gd")
const PATCHES := {
	"redroot": "In Wychwood, look on the north bank west of the bridge, near the fallen timber.",
	"bitterleaf": "Enter Wychwood from Greyfen. Look along the right side of the path before the root arch."
}
const FLAG := "mira_field_directions:"

static func _ingredients(inventory, item_id: String) -> Array[String]:
	var ingredients: Array[String] = []
	if inventory != null and Note.supports(item_id):
		var recipe: Dictionary = inventory.recipe_status(item_id)
		for id: String in recipe.required:
			if PATCHES.has(id): ingredients.append(id)
	return ingredients

static func has_new_directions(inventory, state, item_id: String) -> bool:
	if state == null: return false
	for id: String in _ingredients(inventory, item_id):
		if state.get_flag(FLAG + id, false) != true: return true
	return false

static func learn_at_counter(game: Node, item_id: String) -> void:
	if not game.game_started or game.current_zone_id != "greyfen" or game.zone_transition_pending or game.zone_load_request_pending or game._journey_load_pending(): return
	if not game.get_tree().paused or game.hud.preparation_screen_key() != "vendor:mira_apothecary": return
	if not has_new_directions(game.inventory, game.story_state, item_id): return
	game.story_state.begin_change()
	for id: String in _ingredients(game.inventory, item_id):
		game.story_state.set_flag(FLAG + id, true)
	game.story_state.end_change()
	game._finish_preparation_operation({"ok": true, "operation": "copy_field_directions",
		"message": "Mira’s Wychwood directions are in your recipe notes."}, "mira_apothecary")

static func known_lines(inventory, state, harvested: Dictionary, item_id: String, needed: Variant = null) -> String:
	var lines := PackedStringArray()
	for id: String in _ingredients(inventory, item_id):
		if needed is Dictionary and not needed.has(id): continue
		var gathered: bool = harvested.get("wychwood:" + id, false) == true
		if not gathered and (state == null or state.get_flag(FLAG + id, false) != true): continue
		var place := str(PATCHES[id])
		if gathered:
			place = "You already gathered the Wychwood patch on this journey."
		lines.append(id.capitalize() + " · " + place)
	return "\n".join(lines)
