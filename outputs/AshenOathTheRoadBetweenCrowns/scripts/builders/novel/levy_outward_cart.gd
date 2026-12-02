extends Node3D

## The four sacks belong to the sector. Counting and listing leave them in the
## inspection yard; the same nodes move to the outward cart for the handoff.
const Joinery = preload("res://scripts/prop_craft_geometry.gd")
const CART_NAME := "LevyOutwardBarleyCart"
const INSPECTION_NAME := "LevyConfiscatedSeedBarley"
const CART_SCALE := 1.45
# The approved cart has a 1.35 m normalized height. At this road scale the top
# of its plank bed (0.83 m on the source mesh) is 0.62 m above the wheel track.
const DECK := 0.62
const WOOD := Color("#70533c")
const CLOTH := Color("#aa906c")
const CORD := Color("#685544")
var sacks: Array[Node3D] = []
var loaded := false

static func project(layer: Node) -> void:
	var root: Node3D = layer.game.zone_root
	var cargo = root.get_node_or_null(CART_NAME)
	if cargo == null: cargo = root.get_node_or_null(INSPECTION_NAME)
	var turn: Dictionary = layer.turns.get("levy_inventory", {})
	var step := int(turn.get("index", -1))
	var delivered: bool = layer.game.story_state.get_flag("novel_done_levy_inventory", false) == true
	# Keep delivered cargo through a Continue here, until Kael reaches Vargan.
	if step < 0 and (not delivered or layer.game.quests.is_objective_done("main_blood_under_stone", "reach_castle")):
		if cargo != null:
			root.remove_child(cargo)
			cargo.queue_free()
		return
	var inspecting := step == 0 or step == 1
	if cargo != null:
		if inspecting and cargo.name == INSPECTION_NAME: return
		if not inspecting and cargo.name == CART_NAME:
			if cargo.loaded != delivered: cargo.arrange(delivered)
			return
	var anchor: Variant = _station_position(layer, 0 if inspecting else 2, step)
	if not anchor is Vector3: return
	if cargo == null:
		cargo = new()
		cargo.name = INSPECTION_NAME
		root.add_child(cargo)
		cargo._make_sacks()
	if inspecting:
		cargo.inspect_at(anchor)
		return
	cargo.name = CART_NAME
	# In a connected sector use the actual Marsh gate. The fallback is its
	# authored position in BanditRoadSection._build_routes.
	var gate := root.find_child("gate_marsh_crossing", true, false) as Node3D
	var road := root.to_local(gate.global_position) if gate != null else Vector3(-7, 0, 16.5)
	cargo.park(layer.game, anchor, road)
	if delivered: cargo.arrange(true)

static func _station_position(layer: Node, site: int, current_step: int) -> Variant:
	var station: Node3D = layer.stations.get("novel_levy_inventory_%d" % site)
	if is_instance_valid(station):
		if site == current_step and not station.visible: return null
		return layer.game.zone_root.to_local(station.global_position)
	if site == current_step: return null
	# Continue at the ledger or after delivery has no retired Use area. Read
	# the original coordinates without rebuilding that interaction or its flags.
	for scene: Dictionary in layer._book(3):
		if scene.id == "levy_inventory":
			var beat: Dictionary = scene.beats[site]
			return layer.game.river_safe_position(Vector3(beat.at[0], 0, beat.at[1]), 0.8)
	return null

func inspect_at(point: Vector3) -> void:
	# A restored earlier state may reuse a live sector. Retire its cart fittings
	# and keep the four grain meshes when returning them to the inspection yard.
	if name == CART_NAME:
		for child in get_children():
			if child not in sacks:
				remove_child(child)
				child.queue_free()
	name = INSPECTION_NAME
	position = point
	rotation = Vector3.ZERO
	loaded = false
	for index in sacks.size():
		var row := 0.0 if index < 2 else 1.0
		var side := -1.0 if index % 2 == 0 else 1.0
		sacks[index].position = Vector3(side * 0.36 + 0.14 * row, 0.0, (row - 0.5) * 0.66)
		sacks[index].rotation.y = side * (0.18 - 0.07 * row)

func park(game: Node, tail: Vector3, road: Vector3) -> void:
	var outward := Vector3(road.x - tail.x, 0.0, road.z - tail.z).normalized()
	rotation.y = atan2(outward.z, -outward.x)
	# The shafts point toward Marsh Crossing, leaving the original Use point
	# just behind the tailboard instead of inside the wheels.
	position = tail + outward * 1.27
	var cart: Node3D = game._make_role_visual("cart", "environment", Vector3.ONE * CART_SCALE)
	if cart != null:
		add_child(cart)
	else:
		_make_plain_cart()
	_mark("Tailboard", Vector3(1.07, DECK + 0.12, 0))
	_mark("RoadwardShafts", Vector3(-1.05, DECK - 0.07, 0.22))
	arrange(false)

func _make_sacks() -> void:
	var body := SphereMesh.new()
	body.radius = 0.20
	body.height = 0.40
	body.radial_segments = 12
	body.rings = 6
	var neck := CylinderMesh.new()
	neck.bottom_radius = 0.057
	neck.top_radius = 0.041
	neck.height = 0.065
	neck.radial_segments = 8
	var twine := TorusMesh.new()
	twine.inner_radius = 0.040
	twine.outer_radius = 0.051
	twine.rings = 10
	twine.ring_segments = 4
	for index in 4:
		var sack := Node3D.new()
		sack.name = "SeedBarley%d" % (index + 1)
		add_child(sack)
		var cloth := Joinery.material(CLOTH.lightened(0.035 * index), "cloth")
		var grain := _part(sack, body, Vector3(0, 0.18, 0), cloth)
		grain.name = "Grain"
		grain.scale = Vector3(1.05, 0.90, 0.78)
		_part(sack, neck, Vector3(0, 0.360, 0), cloth)
		_part(sack, twine, Vector3(0, 0.352, 0), Joinery.material(CORD, "cloth"))
		sacks.append(sack)

func arrange(on_cart: bool) -> void:
	loaded = on_cart
	for index in sacks.size():
		var row := 0.0 if index < 2 else 1.0
		var side := -1.0 if index % 2 == 0 else 1.0
		sacks[index].position = Vector3(0.16 + 0.45 * row, DECK, side * 0.162) if loaded else Vector3(1.35 + 0.46 * row, 0.0, side * 0.20)
		sacks[index].rotation.y = side * (0.035 + row * 0.025)

# On the lowest preset the environment role can be omitted. Keep its tail,
# wheel silhouette and loading surface at the same scale using native joinery.
func _make_plain_cart() -> void:
	var timber := Joinery.material(WOOD)
	var boards := Joinery.material(WOOD.lightened(0.17))
	_part(self, Joinery.box(Vector3(1.37, 0.09, 0.75)), Vector3(0.39, DECK - 0.045, 0), boards)
	for side in [-1.0, 1.0]:
		_part(self, Joinery.box(Vector3(1.40, 0.22, 0.045)), Vector3(0.39, DECK + 0.11, 0.39 * side), timber)
		_part(self, Joinery.box(Vector3(1.18, 0.074, 0.070)), Vector3(-0.77, DECK - 0.07, 0.32 * side), timber)
		var wheel := TorusMesh.new()
		wheel.inner_radius = 0.283
		wheel.outer_radius = 0.355
		wheel.rings = 18
		wheel.ring_segments = 6
		var rim := _part(self, wheel, Vector3(0.39, 0.355, 0.45 * side), timber)
		rim.rotation.x = PI * 0.5
		for spoke in 3:
			_part(rim, Joinery.box(Vector3(0.61, 0.04, 0.04)), Vector3.ZERO, boards).rotation.y = spoke * PI / 3.0
	_part(self, Joinery.box(Vector3(0.046, 0.15, 0.78)), Vector3(1.07, DECK + 0.075, 0), timber)

func _mark(id: StringName, point: Vector3) -> void:
	var mark := Marker3D.new()
	mark.name = id
	mark.position = point
	add_child(mark)

func _part(parent: Node3D, mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.position = at
	parent.add_child(part)
	return part
