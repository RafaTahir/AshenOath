extends RefCounted

const OutwardCart = preload("res://scripts/builders/novel/levy_outward_cart.gd")
var cart: OutwardCart
var focus := Vector3.ZERO

static func passage() -> Dictionary:
	return {"shots":[{
		"site_arrangement":new(), "subject":"node:BarleyOnTheOutwardCart",
		"framing":"pair", "include_player":false, "target_height":0.0,
		"seconds":3.9, "opening_fov_offset":2.2,
		"caption":"Four sacks of seed barley, kept for spring planting."
	}]}

func bind_site(game: Node, site: Node3D, shot: Dictionary) -> bool:
	if game.current_zone_id != "bandit_road" or site.get("interaction_id") != "novel_levy_inventory_2": return false
	cart = game.zone_root.get_node_or_null(OutwardCart.CART_NAME) as OutwardCart
	if not is_instance_valid(cart) or not cart.loaded or not cart.is_visible_in_tree() or cart.sacks.size() != 4: return false
	var tail := cart.get_node_or_null("Tailboard") as Marker3D
	var shafts := cart.get_node_or_null("RoadwardShafts") as Marker3D
	if tail == null or shafts == null: return false
	var load_center := Vector3.ZERO
	for sack: Node3D in cart.sacks:
		if not is_instance_valid(sack) or sack.get_parent() != cart: return false
		var grain := sack.get_node_or_null("Grain") as MeshInstance3D
		if grain == null or grain.mesh == null or not grain.is_visible_in_tree(): return false
		load_center += grain.global_position
	load_center /= float(cart.sacks.size())
	var span := (shafts.global_position - tail.global_position).slide(Vector3.UP)
	if span.length_squared() < 0.01: return false
	# Look in from the open side and slightly from the shafts. The near ties
	# clear the side rail and the far sacks remain below the covered cart's roof.
	var broadside := cart.global_basis.z.slide(Vector3.UP).normalized()
	shot.axis = (broadside + span.normalized() * 0.65).normalized()
	shot.distance = maxf(2.10, span.length() * 1.07)
	var deck_and_shafts := tail.global_position.lerp(shafts.global_position, 0.50)
	focus = load_center.lerp(deck_and_shafts, 0.49) + Vector3.UP * 0.13
	return true

func dress(stage: Node3D) -> void:
	var mark := Marker3D.new()
	mark.name = "BarleyOnTheOutwardCart"
	stage.add_child(mark)
	mark.global_position = focus
	cart.tree_exiting.connect(Callable(stage.get_parent(), "skip"), CONNECT_ONE_SHOT | CONNECT_DEFERRED)
