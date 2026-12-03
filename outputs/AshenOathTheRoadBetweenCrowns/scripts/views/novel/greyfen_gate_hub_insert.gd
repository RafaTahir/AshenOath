extends RefCounted

const Cart = preload("res://scripts/builders/novel/greyfen_gate_cart.gd")
const Departure = preload("res://scripts/views/novel/siv_leads_the_way.gd")
const Pails = preload("res://scripts/builders/novel/siv_after_the_cart.gd")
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
	var shots := []
	if is_instance_valid(cart.carter) and cart.carter.is_visible_in_tree():
		var return_to_driver := CarterCut.new()
		return_to_driver.cart = cart
		shots.append({"site_arrangement":return_to_driver, "subject":"node:CarterAtTheShafts",
			"include_player":false, "framing":"reaction", "distance":1.94,
			"axis":cart.global_basis*Vector3(.72,0,.88), "seconds":2.1,
			"caption":"The carter watches the pin hold."})
	var pair := cart.get_node_or_null(Pails.PLACE) as Pails
	if not still and pair != null and is_instance_valid(pair.carrier):
		# Use the original paired shot whenever the real Rook is within it.
		var nearby := is_instance_valid(pair.carry) and not pair.carry.suspended and pair.carry.actor.global_position.distance_to(pair.carrier.global_position)<3.25
		if nearby:
			var other := TheOtherPail.new()
			other.pair = pair
			shots.append(other.shot())
		elif Departure.fitted(pair.carrier):
			var alone := SivAhead.new()
			alone.carrier = pair.carrier
			shots.append(alone.shot())
	elif still and Departure.fitted(pair.carrier if pair != null else null):
		var closing: Dictionary = shots.back() if not shots.is_empty() else {}
		if not closing.is_empty(): closing.caption = "The carter watches the pin hold. Up the lane, Siv is already waiting with one pail."
	return shots

func dress(stage: Node3D) -> void:
	var aim := Marker3D.new()
	aim.name = "WheelUnderLoad"
	stage.add_child(aim)
	aim.global_position = target
	if still:
		if is_instance_valid(cart.carter) and cart.carter.is_visible_in_tree():
			CarterCut.mark(stage, cart)
		return
	var pair := cart.get_node_or_null(Pails.PLACE) as Pails
	if pair != null: Departure.prepare(stage.get_parent(),pair.carrier)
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

class TheOtherPail extends RefCounted:
	var pair: Pails
	func shot() -> Dictionary:
		var actor := pair.carry.actor
		var facing: Vector3=pair.carry.driver.get_visible_forward().slide(Vector3.UP).normalized()
		var line := (pair.carrier.global_position-actor.global_position).slide(Vector3.UP)
		var axis := line.cross(Vector3.UP).normalized()
		if axis.dot(facing)<0.: axis=-axis
		axis=(axis+facing*.48).normalized()
		var moving := Departure.fitted(pair.carrier)
		return {"site_arrangement":self,"subject":"node:OnePailEach","framing":"reaction","include_player":false,
			"axis":axis,"elevation_degrees":2.5,"target_height":0.,"distance":maxf(2.18,line.length()*.85+1.32),
			"seconds":3.65 if moving else 2.8,
			"caption":"“You can carry a pail.” Rook’s smile thins as he takes the weight. Siv walks on. “Bring it.”" if moving else "“You can carry a pail.” Rook’s smile thins as he takes the weight."}

	func dress(stage: Node3D) -> void:
		if not is_instance_valid(pair) or not is_instance_valid(pair.carrier): return
		Departure.depart(stage,.64)
		var mark := Marker3D.new()
		mark.name="OnePailEach"
		stage.add_child(mark)
		mark.global_position=pair.carrier.global_position+Vector3.UP
		if is_instance_valid(pair.carry) and not pair.carry.suspended:
			pair.carry.elapsed=0.
			mark.global_position=pair.carry.actor.global_position.lerp(pair.carrier.global_position,.40)+Vector3.UP

class SivAhead extends RefCounted:
	var carrier: Node3D
	func shot() -> Dictionary:
		return {"site_arrangement":self,"subject":"node:SivThroughTheLane","framing":"reaction",
			"axis":carrier.global_basis*Vector3(.85,0,-.52),"distance":2.30,"target_height":0.,
			"elevation_degrees":3.,"include_player":false,"seconds":2.80,
			"caption":"Siv takes her pail up the lane without turning round."}
	func dress(stage: Node3D) -> void:
		if not is_instance_valid(carrier): return
		var mark := Marker3D.new()
		mark.name = "SivThroughTheLane"
		stage.add_child(mark)
		mark.global_position = carrier.to_global(Vector3(.04,.85,.20))
		Departure.depart(stage,.17)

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
