extends RefCounted

const Ammo = preload("res://scripts/models/ammo_loadout_model.gd")
const REPEAT_INTERVAL_MS := 3500

var _last_context: Array = []
var _last_attempt_ms := -REPEAT_INTERVAL_MS

func present(game: Node) -> void:
	var player: CharacterBody3D = game.player
	if not is_instance_valid(player) or game.inventory == null or game.hud == null or player.is_bow_training_active():
		return
	var selected: String = player.get_selected_arrow_id()
	var items: Dictionary = game.inventory.items
	if Ammo.quantity(items.get(selected, 0)) > 0:
		return
	var next: String = Ammo.next_carried_family(selected, items)
	var binding := _cycle_binding(game.input_router) if not next.is_empty() else ""
	var device: String = game.input_router.active_device if game.input_router != null else ""
	var tor_available: bool = next.is_empty() and game.vendor_service != null and game.vendor_service.definitions.has("tor_forge")
	var reserve_available: bool = tor_available and not game.vendor_service.emergency_refill_claimed
	var player_id := player.get_instance_id()
	var context := [player_id, selected, next, binding, device, tor_available, reserve_available]
	var now := Time.get_ticks_msec()
	var repeated := context == _last_context and now - _last_attempt_ms < REPEAT_INTERVAL_MS
	_last_attempt_ms = now
	if repeated:
		return
	_last_context = context
	var reset_on_shot := _on_arrow_released.bind(player_id)
	if not player.arrow_requested.is_connected(reset_on_shot):
		player.arrow_requested.connect(reset_on_shot, CONNECT_ONE_SHOT)

	if not next.is_empty():
		var arrow_name: String = game.inventory.get_item_name(next)
		var message := "Select %s in Preparation → Supplies." % arrow_name
		if not binding.is_empty():
			message = "%s %s to select %s." % ["Tap" if device == "touch" else "Press", binding, arrow_name]
		game.hud.toast(message, 3.5)
		game.hud.show_status_cue("%s empty" % game.inventory.get_item_name(selected), "item")
		return

	var resupply := "Find arrows to refill your quiver."
	if tor_available:
		resupply = "Check the arrow stock at Tor’s forge in Greyfen."
	if reserve_available:
		var quote: Dictionary = game.vendor_service.quote("tor_forge", "__emergency_arrows__", 1, game.inventory)
		if bool(quote.get("ok", false)) and int(quote.get("quantity", 0)) > 0 and int(quote.get("total_price", -1)) == 0:
			resupply = "Tor’s forge in Greyfen offers %d free arrows." % int(quote.quantity)
	game.hud.toast(resupply, 3.5)
	game.hud.show_status_cue("Quiver empty", "hurt")

func _cycle_binding(router: Node) -> String:
	if router == null:
		return ""
	if router.active_device == router.DEVICE_TOUCH:
		return router.action_label("cycle_arrow")
	for event: InputEvent in router.get_action_bindings("cycle_arrow"):
		if router.active_device == router.DEVICE_GAMEPAD and (event is InputEventJoypadButton or event is InputEventJoypadMotion):
			return router.action_label("cycle_arrow")
		if router.active_device == router.DEVICE_KEYBOARD_MOUSE and (event is InputEventKey or event is InputEventMouseButton):
			return router.action_label("cycle_arrow")
	return ""

func _on_arrow_released(_request: Dictionary, player_id: int) -> void:
	if not _last_context.is_empty() and _last_context[0] == player_id:
		_last_context.clear()
