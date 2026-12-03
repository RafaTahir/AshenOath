extends Marker3D
## The working player can put the same travel bag down across consecutive
## actions. A cancelled action or a walk away returns it to his shoulder.

const Pack = preload("res://scripts/views/kael_travel_pack.gd")
const Cart = preload("res://scripts/builders/novel/greyfen_gate_cart.gd")
const NAME := "KaelsTravelPackOnTheGround"

var player: CharacterBody3D
var walkaway := 2.8


static func beside_cart(game: Node):
	var cart := game.zone_root.get_node_or_null(Cart.CART) as Node3D
	if cart == null or not cart.is_visible_in_tree(): return null
	# Clear both the cabbage landing and the loaded wheel. A player can
	# approach from either side of the near rut.
	var side := signf(cart.to_local(game.player.global_position).z)
	if is_zero_approx(side): side = 1.
	var spot := cart.global_transform.orthonormalized()
	spot.origin = cart.to_global(Vector3(.73,0,.65*side))
	spot.basis = spot.basis.rotated(Vector3.UP,.48 if side>0. else 2.64)
	return _place(game,cart,spot,2.8)


static func by_anwen(game: Node, speaker: Node3D) -> void:
	if game.current_zone_id != "greyfen" or speaker.get("interaction_id") != "sister_anwen": return
	if game.quests.is_objective_done("main_road_of_crows","fight_ghoulkin"): return
	var anchor := game.zone_root.find_child("AnwenAnchor",true,false) as Node3D
	if anchor == null or speaker.global_position.distance_to(anchor.global_position)>3.: return
	# Set it beside the step where the cup waits, within reach of the coat
	# bench while Kael listens or brings water across the shrine approach.
	var spot := anchor.global_transform.orthonormalized()
	spot.origin = anchor.to_global(Vector3(-.33,0,1.34))
	spot.basis = spot.basis.rotated(Vector3.UP,-.45)
	_place(game,anchor,spot,3.7)


static func _place(game: Node, site: Node3D, spot: Transform3D, distance: float):
	var current := site.get_node_or_null(NAME)
	if current != null and not current.is_queued_for_deletion(): return current
	if not is_instance_valid(game.player) or game.player.global_position.distance_to(spot.origin)>distance: return null
	var anchor := new()
	anchor.name = NAME
	anchor.player = game.player
	anchor.walkaway = distance
	site.add_child(anchor)
	anchor.global_transform = spot
	if not Pack.set_down(game.player,anchor):
		anchor.release()
		return null
	return anchor


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(player) or not is_visible_in_tree() or not player.is_visible_in_tree():
		release()
	elif player.global_position.distance_squared_to(global_position)>walkaway*walkaway:
		release()


func release() -> void:
	if is_queued_for_deletion(): return
	if is_instance_valid(player): Pack.pick_up(player,self)
	if get_parent()!=null: get_parent().remove_child(self)
	queue_free()
