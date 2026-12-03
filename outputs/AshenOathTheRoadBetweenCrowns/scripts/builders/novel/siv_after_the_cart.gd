extends Node3D

const Cast = preload("res://scripts/story_cast_profile.gd")
const RookPail = preload("res://scripts/views/novel/rook_water_pail.gd")
const CARRIER := "res://assets/narrative_props/greyfen/siv_through_the_gate.tscn"
const PLACE := ^"SivAndTheSecondPail"
var host: Node
var carrier: Node3D
var carry: RookPail
var next_actor := 0.0

static func project(cart: Node3D, game: Node, needed: bool) -> void:
	var group := cart.get_node_or_null(PLACE)
	if not needed:
		if group!=null: group.retire()
		return
	if group!=null: return
	if not ResourceLoader.exists(CARRIER,"PackedScene"): return
	var scene := new()
	scene.name=PLACE.get_name(0)
	scene.host=game
	scene.carrier=(load(CARRIER) as PackedScene).instantiate() as Node3D
	cart.add_child(scene)
	scene.add_child(scene.carrier)
	# Across the open lane, ahead of Rook's place by the common table.
	scene.carrier.position=Vector3(-3.85,0,-2.30)
	scene.carrier.rotation.y=deg_to_rad(-118.)
	scene._find_rook()

func _process(delta: float) -> void:
	next_actor-=delta
	if next_actor>0.: return
	_find_rook()

func _find_rook() -> void:
	next_actor=.24 if not is_instance_valid(carry) else .12
	var rook := Cast.registered_actor(host.zone_root,"rook")
	if is_instance_valid(carry):
		if rook==carry.actor:
			carry.update_carry()
			return
		carry.pail.hide()
		carry.suspended=true
		carry.queue_free()
		carry=null
	if rook!=null and rook.is_visible_in_tree(): carry=RookPail.fit(host,rook)

func retire() -> void:
	# Remove the public name immediately so a refresh can re-enter this beat.
	if is_instance_valid(carry):
		carry.suspended=true
		carry.pail.hide()
		carry.queue_free()
		carry=null
	get_parent().remove_child(self)
	queue_free()

func _exit_tree() -> void:
	if is_instance_valid(carry):
		carry.suspended=true
		carry.pail.hide()
		carry.queue_free()
