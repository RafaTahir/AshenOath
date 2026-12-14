extends RefCounted
## Food and work surfaces belong to CommunityWork. Its normal refresh publishes
## the same physical arrangement on first arrival and after a saved return.
const Rules = preload("res://scripts/community_campaign.gd")
const Held = preload("res://scripts/held_prop_geometry.gd")
const Craft = preload("res://scripts/prop_craft_geometry.gd")
const SERVED := "community_aftermath:main_empty_tables"
const TOP := 0.84
const CLAY := Color("#886c54")
const CLOTH := Color("#b7ae91")
const TWINE := Color("#776240")
const WICKER := Color("#967650")
const POT := Color("#585951")
const PAPER := Color("#c4b18b")
static var _round_mesh: SphereMesh
static var _ring_mesh: TorusMesh

static func project(work: Node3D, state: Variant) -> void:
	_prepare_kitchen(work, state)
	var choice: String = str(state.get_flag("community_distribution", ""))
	if choice not in ["central", "households"]: return
	var table := work.get_node_or_null(NodePath("Arrangement_" + choice)) as Node3D
	if table == null or not table.visible: return
	var setting := table.get_node_or_null("MealSetting") as Node3D
	if setting == null:
		setting = _group(table, "MealSetting", Vector3.UP * TOP)
		if choice == "central":
			_bowl(setting, "ServingBowl", Vector3(-0.27, 0, 0.09))
			var spare := _bowl(setting, "NextBowl", Vector3(-0.52, 0, -0.13))
			spare.scale = Vector3.ONE * 0.81
			_ration_book(setting)
		else:
			_linen(setting, "WrappingCloth", Vector3(-0.29, 0.013, 0.05), Vector3(2.35, 1.8, 0.55))
			_basket(setting)
		if preload("res://scripts/campaign_revision.gd").current_cut(state):
			match state.get_flag("mill_operation", ""):
				"closed":
					var reserve := _parcel(setting, "OpenedReserve", Vector3(0.10, 0, -0.24), -0.16)
					reserve.scale = Vector3(1.15, 0.65, 1.05)
				"supervised":
					_bowl(setting, "BatchMeasure", Vector3(0.08, 0, -0.24)).scale = Vector3.ONE * 0.65
				"restitution":
					for i in range(2):
						var share := _parcel(setting, "ReservedShare%d" % i, Vector3(-0.06 + i*0.26, 0, -0.27), 0.18)
						share.scale = Vector3.ONE * 0.60
	var food := setting.get_node_or_null("FirstServing") as Node3D
	var served: bool = Rules._true(state, SERVED)
	if served and food == null:
		food = _group(setting, "FirstServing", Vector3.ZERO)
		if choice == "central":
			# The surface sits inside the real vessel, a finger below its lip.
			_oval(food, "FilledBowl", Vector3(-0.27, 0.083, 0.09), Vector3(0.261, 0.012, 0.261), Color(0.45, 0.34, 0.17))
			var bread := _group(food, "Bread", Vector3(-0.08, 0, -0.11))
			bread.rotation.y = -0.32
			_oval(bread, "Loaf", Vector3.UP * 0.013, Vector3(0.20, 0.025, 0.32), Color("#a97441"))
			_mesh(bread, "ScoredCrust", Held.bread_scores(), Vector3.UP * 0.013, Color("#694225"))
		else:
			_parcel(food, "PackedShare", Vector3(-0.29, 0.028, 0.05), -0.23)
			var loaded := _parcel(food, "BasketShare", Vector3(0.33, 0.085, -0.028), 0.26)
			loaded.scale = Vector3(0.90, 1.0, 0.80)
	if food != null: food.visible = served

static func served_subject(zone_root: Node3D, state: Variant) -> Node3D:
	return _served_detail(zone_root, state, "FirstServing/FilledBowl", "FirstServing/PackedShare/FoldedShare")

static func arrangement_subject(zone_root: Node3D, state: Variant) -> Node3D:
	return _served_detail(zone_root, state, "RationBook/OpenLeaves", "CarryingBasket/BasketBody")

static func _served_detail(zone_root: Node3D, state: Variant, common: String, households: String) -> Node3D:
	if not is_instance_valid(zone_root) or state == null or not Rules._true(state, SERVED): return null
	var choice := str(state.get_flag("community_distribution", ""))
	if choice not in ["central", "households"]: return null
	var base := "CommunityWork/Arrangement_" + choice + "/MealSetting/"
	var serving := zone_root.get_node_or_null(NodePath(base + "FirstServing")) as Node3D
	if serving == null or not serving.is_inside_tree() or not serving.is_visible_in_tree(): return null
	var subject := zone_root.get_node_or_null(NodePath(base + (common if choice == "central" else households))) as MeshInstance3D
	if subject == null or subject.mesh == null or not subject.is_inside_tree() or not subject.is_visible_in_tree(): return null
	return subject

static func _prepare_kitchen(work: Node3D, state: Variant) -> void:
	var trestle := work.get_node_or_null("kitchen_trestle") as Node3D
	var screen := work.get_node_or_null("kitchen_screen/WorkingPart") as Node3D
	var places := work.get_node_or_null("kitchen_places") as Node3D
	if trestle == null or screen == null or places == null: return
	var braced: bool = Rules._true(state, "community_work:kitchen_trestle")
	var pot := trestle.get_node_or_null("KitchenPot") as Node3D
	if braced and pot == null:
		pot = _group(trestle, "KitchenPot", Vector3(0.12, TOP, 0))
		var vessel := _mesh(pot, "Pot", Held.vessel(0.20, 0.16, 0.20, 0.012), Vector3.UP * 0.10, POT, "iron")
		for side: float in [-1.0, 1.0]:
			var handle := _ring(vessel, "HandleLeft" if side < 0 else "HandleRight", Vector3(side * 0.19, 0.038, 0), Vector3(0.48, 0.88, 0.38), POT, "iron")
			handle.rotation.z = PI * 0.5
	if pot != null: pot.visible = braced
	var secured: bool = Rules._true(state, "community_work:kitchen_screen")
	var ties := screen.get_node_or_null("ScreenTies") as Node3D
	if secured and ties == null:
		ties = _group(screen, "ScreenTies", Vector3.ZERO)
		for side: float in [-1.0, 1.0]:
			_ring(ties, "LeftTie" if side < 0 else "RightTie", Vector3(side * 0.75, 0.43, 0), Vector3(0.47, 0.85, 0.47), TWINE)
	if ties != null: ties.visible = secured
	var laid: bool = Rules._true(state, "community_work:kitchen_places")
	var dishes := places.get_node_or_null("MealPlaces") as Node3D
	if dishes == null:
		dishes = _group(places, "MealPlaces", Vector3.UP * TOP)
		for index in 3: _bowl(dishes, "Bowl%d" % (index + 1), Vector3.ZERO)
	for index in dishes.get_child_count():
		var bowl := dishes.get_child(index) as Node3D
		bowl.position = Vector3((index - 1) * 0.43, 0, 0.05 if index == 1 else -0.015) if laid else Vector3(-0.40, index * 0.030, -0.06)

	preload("res://scripts/builders/lantern_chipped_bowl.gd").project(places, laid)

static func _bowl(parent: Node3D, id: String, at: Vector3) -> Node3D:
	var bowl := _group(parent, id, at)
	_mesh(bowl, "Earthenware", Held.vessel(0.147, 0.091, 0.102, 0.009), Vector3.UP * 0.051, CLAY)
	return bowl

static func _ration_book(parent: Node3D) -> void:
	var book := _group(parent, "RationBook", Vector3(0.31, 0.014, 0.015))
	book.rotation.y = -0.14
	_mesh(book, "Binding", Craft.box(Vector3(0.44, 0.025, 0.31)), Vector3.ZERO, Color("#624c3d"))
	var pages := _mesh(book, "OpenLeaves", Craft.box(Vector3(0.418, 0.018, 0.29)), Vector3.UP * 0.019, PAPER)
	_mesh(pages, "Gutter", Craft.box(Vector3(0.005, 0.002, 0.278)), Vector3.UP * 0.010, Color("#97896e"))
	# Short ruled columns leave the pages free of names or signatures.
	for index in 3:
		_mesh(pages, "Rule%d" % index, Craft.box(Vector3(0.143, 0.0015, 0.0025)), Vector3(-0.103, 0.010, -0.065 + 0.055 * index), Color("#958b75"))

static func _basket(parent: Node3D) -> void:
	var carrier := _group(parent, "CarryingBasket", Vector3(0.33, 0, -0.028))
	var body := _mesh(carrier, "BasketBody", Held.vessel(0.201, 0.146, 0.156, 0.011), Vector3.UP * 0.078, WICKER)
	body.scale = Vector3(1.23, 1.0, 0.89)
	for index in 3:
		var radius := 1.0 + index * 0.13
		_ring(carrier, "WickerBand%d" % index, Vector3.UP * (0.03 + index * 0.057), Vector3(1.40 * radius, 0.62, 1.02 * radius), WICKER.lightened(0.10))
	for side: float in [-1.0, 1.0]:
		var handle := _ring(carrier, "LeftGrip" if side < 0 else "RightGrip", Vector3(side * 0.236, 0.14, 0), Vector3(0.42, 0.74, 0.63), WICKER.darkened(0.10))
		handle.rotation.z = PI * 0.5

static func _parcel(parent: Node3D, id: String, at: Vector3, turn: float) -> Node3D:
	var parcel := _group(parent, id, at)
	parcel.rotation.y = turn
	_oval(parcel, "FoldedShare", Vector3.UP * 0.065, Vector3(0.345, 0.135, 0.245), CLOTH)
	var flap := _linen(parcel, "Overlap", Vector3(-0.015, 0.120, 0), Vector3(1.22, 0.72, 0.46))
	flap.rotation.z = -0.13
	var tie := _ring(parcel, "Binding", Vector3(0.012, 0.070, 0), Vector3(0.56, 0.84, 0.885), TWINE)
	tie.rotation.z = PI * 0.5
	return parcel

static func _linen(parent: Node3D, id: String, at: Vector3, stretch: Vector3) -> MeshInstance3D:
	var cloth := _mesh(parent, id, Held.cloth(), at, CLOTH, "cloth")
	cloth.rotation.x = -PI * 0.5
	cloth.scale = stretch
	return cloth

static func _oval(parent: Node3D, id: String, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	if _round_mesh == null:
		_round_mesh = SphereMesh.new()
		_round_mesh.radius = 0.5
		_round_mesh.height = 1
		_round_mesh.radial_segments = 16
		_round_mesh.rings = 6
	var part := _mesh(parent, id, _round_mesh, at, color, "cloth")
	part.scale = size
	return part

static func _ring(parent: Node3D, id: String, at: Vector3, stretch: Vector3, color: Color, finish: String = "cloth") -> MeshInstance3D:
	if _ring_mesh == null:
		_ring_mesh = TorusMesh.new()
		_ring_mesh.inner_radius = 0.134
		_ring_mesh.outer_radius = 0.146
		_ring_mesh.rings = 16
		_ring_mesh.ring_segments = 5
	var ring := _mesh(parent, id, _ring_mesh, at, color, finish)
	ring.scale = stretch
	return ring

static func _group(parent: Node3D, id: String, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = id
	node.position = at
	parent.add_child(node)
	return node

static func _mesh(parent: Node3D, id: String, shape: Mesh, at: Vector3, color: Color, finish: String = "timber") -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = id
	part.mesh = shape
	part.material_override = Craft.material(color, finish)
	part.position = at
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part
