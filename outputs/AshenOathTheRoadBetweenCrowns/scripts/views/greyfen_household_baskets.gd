extends RefCounted

const Work = preload("res://scripts/builders/novel/tabletop.gd")
const Relief = preload("res://scripts/models/greyfen_relief.gd")
const Held = preload("res://scripts/held_prop_geometry.gd")
const Joinery = preload("res://scripts/prop_craft_geometry.gd")
const Director = preload("res://scripts/views/novel/cinematic_direction.gd")

const DISPLAY := "HouseholdRelief"
const PACK_SCALE := 0.67
const DOORS := {"relief_house_west": "West", "relief_house_east": "East"}
const REED := Color("#876944")
const LINEN := Color("#b3a890")
const EARTHENWARE := Color("#796758")
const MEASURE := Color("#c8b58a")
static var _measure_mesh: SphereMesh

## These two Use areas already own safe ground by the doors. A filled portion
## outlives the deactivated Use area; its empty carrier can return to the kitchen.
static func project(zone: Node3D, state: Node, ledger: Node3D) -> void:
	var model := Relief.describe(state)
	if is_instance_valid(ledger): _project_book(ledger, bool(model.completed))
	var display := zone.get_node_or_null(DISPLAY) as Node3D
	var carrying := int(model.carried) > 0
	var reported: bool = model.completed and state.get_flag("relief_kitchen_reported", false) == true
	if not carrying and int(model.delivered) == 0 and not reported:
		if display != null: display.hide()
		return
	if display == null:
		display = Node3D.new()
		display.name = DISPLAY
		zone.add_child(display)
	display.show()
	for id: String in DOORS:
		var side: String = DOORS[id]
		var point := zone.get_node_or_null(NodePath(id)) as Node3D
		if point == null: continue
		var delivered: bool = model.west_delivered if side == "West" else model.east_delivered
		var doorstep := display.get_node_or_null(NodePath(side + "Doorstep")) as Node3D
		if delivered and doorstep == null:
			doorstep = _portion(display, side)
		if doorstep != null:
			doorstep.position = point.position
			doorstep.visible = delivered
		var returned := reported and is_instance_valid(ledger)
		var visible_carrier := (carrying and not delivered) or returned
		var carrier := display.get_node_or_null(NodePath(side + "Carrier")) as Node3D
		if visible_carrier and carrier == null:
			carrier = make_carrier(display, side)
		if carrier == null: continue
		carrier.visible = visible_carrier
		if returned:
			# Three flour sacks already occupy the kitchen tabletop. The front
			# of the open space between its two legs takes the empty baskets.
			# The returned carriers are the same size as the pair off Kael's belt.
			carrier.scale = Vector3.ONE * PACK_SCALE
			var nested := Vector3(0.018, 0.054, -0.012) if side == "East" else Vector3.ZERO
			carrier.position = ledger.position + Vector3(0, 0.012, 0.26) + nested
			carrier.rotation.y = 0.28 if side == "East" else -0.03
		elif visible_carrier:
			# The linen basket marks where a household receives its measure.
			carrier.scale = Vector3.ONE
			carrier.position = point.position + Vector3.UP * 0.012
			carrier.rotation.y = 0.14 if side == "West" else -0.12

static func _project_book(ledger: Node3D, complete: bool) -> void:
	var book := ledger.get_node_or_null("HouseholdLedger") as Node3D
	if book != null:
		book.visible = complete
		return
	if not complete: return
	book = _place(ledger, "HouseholdLedger")
	# The table is 1.50 by 0.78 m, with three flour sacks across the middle.
	# The open front-right corner supports this small double-page book.
	book.position = Vector3(0.60, 0.821, 0.295)
	Work.box(book, Vector3(0, 0.006, 0), Vector3(0.222, 0.012, 0.155), Color("#514134"))
	var leaves := Work.box(book, Vector3(0, 0.018, 0), Vector3(0.214, 0.012, 0.148), Work.PAPER)
	leaves.name = "OpenLeaves"
	var ink := Color("#65594b")
	Work.box(leaves, Vector3(0, 0.0065, 0), Vector3(0.0025, 0.001, 0.142), Work.PAPER.darkened(0.20))
	for side: float in [-1.0, 1.0]:
		for row in 2:
			Work.box(leaves, Vector3(side * 0.052, 0.007, -0.030 + row * 0.031),
				Vector3(0.058 - row * 0.016, 0.001, 0.002), ink)

static func present_doorstep(owner: Node, id: String, first_handoff := false) -> bool:
	if not DOORS.has(id) or not is_instance_valid(owner.host): return false
	var game: Node = owner.host.coordinator if owner.host is ZoneConstructionApi else owner.host
	if not is_instance_valid(game) or str(game.current_zone_id) != "greyfen" or not is_instance_valid(game.zone_root) or game.zone_root.get_node_or_null("StoryActivities") != owner: return false
	var model := Relief.describe(game.story_state)
	var west := id == Relief.WEST
	if not (model.west_delivered if west else model.east_delivered): return false
	if first_handoff and (int(model.carried) != 1 or int(model.delivered) != 1): return false
	var side: String = DOORS[id]
	var display := game.zone_root.get_node_or_null(DISPLAY) as Node3D
	if display == null: return false
	var aim := display.get_node_or_null(NodePath(side + "Doorstep/WeighedShare")) as Node3D
	if aim == null or not aim.is_visible_in_tree() or not is_instance_valid(game.player) or aim.global_position.distance_squared_to(game.player.global_position) > 16.0: return false
	var where := "western" if west else "eastern"
	var caption := "By the well, the western household’s measure sits in its earthenware bowl." if west else "Near Tor’s forge, the eastern household’s measure rests on folded linen in its bowl."
	if first_handoff:
		caption = "The measured share fills the bowl at the %s doorstep. Kael still carries the other share." % where
	var shot := {"subject":"site", "framing":"insert", "target_height":0.0, "distance":0.93,
		"axis":Vector3(0.28 if west else -0.28, 0, 1), "seconds":3.8, "caption":caption}
	return Director.play_landmark_sequence(display, game, "greyfen_household_" + side.to_lower(), 0 if first_handoff else 1, aim, [shot], "A share for the " + where + " household")

static func _portion(parent: Node3D, side: String) -> Node3D:
	var place := _place(parent, side + "Doorstep")
	var cloth := _mesh(place, Held.cloth(), Vector3(-0.042, 0.032, 0.025), LINEN, "cloth")
	cloth.name = "PortionLinen"
	cloth.rotation = Vector3(-PI * 0.5, -0.16, 0)
	cloth.scale = Vector3(2.26, 1.78, 0.75)
	var bowl := _mesh(place, Held.vessel(0.192, 0.102, 0.146, 0.011, 20), Vector3(0.008, 0.102, 0), EARTHENWARE, "stone")
	bowl.name = "ReturnedHouseholdBowl"
	add_measure(place, Vector3(0.008, 0.146, 0.001))
	return place

static func add_measure(parent: Node3D, at: Vector3) -> MeshInstance3D:
	if _measure_mesh == null:
		_measure_mesh = SphereMesh.new()
		_measure_mesh.radius = 0.182
		_measure_mesh.height = 0.096
		_measure_mesh.radial_segments = 18
		_measure_mesh.rings = 6
	var share := _mesh(parent, _measure_mesh, at, MEASURE, "cloth")
	share.name = "WeighedShare"
	share.scale.z = 0.98
	return share

static func make_carrier(parent: Node3D, side: String) -> Node3D:
	var carrier := _place(parent, side + "Carrier")
	var wicker := _mesh(carrier, Held.vessel(0.223, 0.165, 0.154, 0.012, 20), Vector3(0, 0.077, 0), REED, "timber")
	wicker.scale = Vector3(1.24, 1, 0.89)
	for index in 4:
		var radius := lerpf(0.176, 0.224, index / 3.0)
		var rim := _mesh(carrier, _ring(radius, 0.008), Vector3(0, 0.025 + index * 0.043, 0), REED.lightened(0.08), "timber")
		rim.scale = Vector3(1.24, 0.8, 0.89)
	var grip := _ring(0.058, 0.009)
	for x: float in [-0.249, 0.249]:
		var handle := _mesh(carrier, grip, Vector3(x, 0.142, 0), REED.darkened(0.10), "timber")
		handle.rotation.z = PI * 0.5
		handle.scale = Vector3(0.92, 0.8, 1.30)
	var liner := _mesh(carrier, Held.cloth(), Vector3(-0.077, 0.051, 0.01), LINEN, "cloth")
	liner.name = "FoldedLiner"
	liner.rotation = Vector3(-PI * 0.5, -0.19, 0)
	liner.scale = Vector3(1.02, 1.2, 0.8)
	return carrier

static func _ring(radius: float, thickness: float) -> TorusMesh:
	var ring := TorusMesh.new()
	ring.inner_radius = radius - thickness
	ring.outer_radius = radius + thickness
	ring.rings = 20
	ring.ring_segments = 5
	return ring

static func _place(parent: Node3D, id: String) -> Node3D:
	var place := Node3D.new()
	place.name = id
	parent.add_child(place)
	return place

static func _mesh(parent: Node3D, shape: Mesh, at: Vector3, color: Color, finish: String) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = shape
	part.material_override = Joinery.material(color, finish)
	part.position = at
	parent.add_child(part)
	return part
