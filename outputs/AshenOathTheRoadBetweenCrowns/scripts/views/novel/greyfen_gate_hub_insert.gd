extends RefCounted

const Cart = preload("res://scripts/builders/novel/greyfen_gate_cart.gd")
var cart: Cart
var target := Vector3.ZERO
var still := false

static func passage(state: Node) -> Dictionary:
	if not Cart.repaired(state): return {}
	return {"shots":[{"site_arrangement":new(), "subject":"node:WheelUnderLoad",
		"framing":"insert", "include_player":false, "target_height":0.0, "elevation_degrees":9.0,
		"distance":1.0, "seconds":3.2, "caption":"The wheel takes the weight."}]}

func bind_site(game: Node, area: Node3D, shot: Dictionary) -> bool:
	if game.current_zone_id != "greyfen" or area.get("interaction_id") != Cart.REPAIR: return false
	cart = game.zone_root.get_node_or_null(Cart.CART) as Cart
	if cart == null or cart.place != Cart.Place.MENDED or not cart.is_visible_in_tree(): return false
	if not is_instance_valid(cart.pin_seat) or not cart.pin_seat.is_visible_in_tree(): return false
	# The pin, lowest spoke and rim stay together as the wheel moves 18 cm.
	target = cart.pin_seat.global_position + cart.global_basis * Vector3(-Cart.TRAVEL * 0.45, -0.015, -0.11)
	shot.axis = cart.global_basis * Vector3(0.24, 0.0, 1.0)
	var settings = game.input_router.settings_manager
	still = settings != null and bool(settings.settings.get("reduced_motion", false))
	return true

func followup_shots() -> Array:
	if not is_instance_valid(cart.carter) or not cart.carter.is_visible_in_tree(): return []
	var return_to_driver := CarterCut.new()
	return_to_driver.cart = cart
	return [{"site_arrangement":return_to_driver, "subject":"node:CarterAtTheShafts",
			"include_player":false, "framing":"reaction", "distance":1.94,
			"axis":cart.global_basis*Vector3(.72,0,.88), "seconds":2.1,
			"caption":"The carter watches the pin hold."}]

func dress(stage: Node3D) -> void:
	var aim := Marker3D.new()
	aim.name = "WheelUnderLoad"
	stage.add_child(aim)
	aim.global_position = target
	if still:
		if is_instance_valid(cart.carter) and cart.carter.is_visible_in_tree():
			CarterCut.mark(stage, cart)
		return
	var work := Settling.new()
	work.cart = cart
	stage.add_child(work)
	cart.start_weight(work.get_instance_id())

class CarterCut extends RefCounted:
	var cart: Cart

	func dress(stage: Node3D) -> void:
		if is_instance_valid(cart): mark(stage,cart)

	static func mark(stage: Node3D, wagon: Cart) -> void:
		var focus := Marker3D.new()
		focus.name = "CarterAtTheShafts"
		stage.add_child(focus)
		# Include the driver's face, his grip and the handle ends.
		focus.global_position = wagon.to_global(Vector3(-.91,.87,.015))

class Settling extends Node:
	var cart: Cart
	var elapsed := 0.0

	func _process(delta: float) -> void:
		if not is_instance_valid(cart): return
		elapsed += delta
		var progress := minf(elapsed / 1.65, 1.0)
		cart.show_weight(get_instance_id(), progress)
		if progress >= 1.0: set_process(false)

	func _exit_tree() -> void:
		if is_instance_valid(cart): cart.finish_weight(get_instance_id())
