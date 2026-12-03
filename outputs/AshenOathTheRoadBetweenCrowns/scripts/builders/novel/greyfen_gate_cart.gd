extends Node3D

const Joinery = preload("res://scripts/prop_craft_geometry.gd")
const CART := "GreyfenGateHandcart"
const CARTER := "res://assets/narrative_props/greyfen/gate_carter.tscn"
const BASKET := "novel_gate_hub_0"
const REPAIR := "novel_gate_hub_1"
const YARD := Vector3(-7.9, 0.0, 6.6)
const HUB := Vector3(0.53, 0.242, 0)
const RADIUS := 0.22
const LIFT := 0.060
const TRAVEL := 0.18
const TIMBER := Color("#6b5037")
const PALE := Color("#967557")
const IRON := Color("#524c43")

enum Place { NONE, YARD, BASKET, REPAIR, MENDED }
var place := Place.NONE
var carriage: Node3D
var wheel: Node3D
var rim: Node3D
var pin: Node3D
var chock: Node3D
var pin_seat: Marker3D
var carter: MeshInstance3D
var _viewer_settings: Node
var _working := false
var _still := false
var _shot := 0

## The first village scenery barrow and the chapter cart are one sector node.
## Late village dressing therefore cannot put another copy at the yard.
static func ensure(zone_root: Node3D):
	var existing := zone_root.get_node_or_null(CART)
	if existing != null: return existing
	var cart := new()
	cart.name = CART
	zone_root.add_child(cart)
	cart._build()
	cart._locate(Place.YARD, YARD)
	return cart

static func repaired(state: Node) -> bool:
	if state.get_flag("novel_done_gate_hub", false) == true: return true
	var step: Variant = state.get_flag("novel_step_gate_hub", 0)
	return (step is int or step is float) and step >= 2

static func project(layer: Node) -> void:
	if layer.zone != "greyfen": return
	var zone_root: Node3D = layer.game.zone_root
	var turn: Dictionary = layer.turns.get("gate_hub", {})
	var fixed := repaired(layer.game.story_state)
	if turn.is_empty() and not fixed:
		var previous = zone_root.get_node_or_null(CART)
		if previous != null:
			previous.show_carter(false)
			preload("res://scripts/builders/novel/siv_after_the_cart.gd").project(previous,layer.game,false)
			previous._locate(Place.YARD, YARD)
		return
	var scene: Dictionary = turn.get("scene", {})
	if scene.is_empty():
		for entry: Dictionary in layer._book(1):
			if entry.id == "gate_hub":
				scene = entry
				break
	if scene.is_empty(): return
	var at: Array = scene.beats[0].at
	var lane := Vector3(at[0], 0, at[1])
	var area := layer.stations.get(BASKET) as Node3D
	if is_instance_valid(area): lane = zone_root.to_local(area.global_position)
	var cart = ensure(zone_root)
	var layout := Place.MENDED if fixed else (Place.BASKET if int(turn.index) == 0 else Place.REPAIR)
	cart._locate(layout, lane - Vector3(0, 0, 0.70))
	cart.show_carter(not turn.is_empty() and not layer.game.story_state.get_flag("novel_done_gate_hub",false), layer.game.input_router.settings_manager)
	preload("res://scripts/builders/novel/siv_after_the_cart.gd").project(cart,layer.game,layout==Place.MENDED and not turn.is_empty() and int(turn.index)==2)

func show_carter(wanted: bool, viewer_settings: Node = null) -> void:
	if carter == null and wanted:
		if not ResourceLoader.exists(CARTER, "PackedScene"): return
		var packed := load(CARTER) as PackedScene
		if packed == null: return
		carter = packed.instantiate() as MeshInstance3D
		add_child(carter)
		carter.visibility_changed.connect(_watch_the_hub)
	if viewer_settings != null and viewer_settings != _viewer_settings:
		if is_instance_valid(_viewer_settings) and _viewer_settings.changed.is_connected(_watch_the_hub):
			_viewer_settings.changed.disconnect(_watch_the_hub)
		_viewer_settings = viewer_settings
		_viewer_settings.changed.connect(_watch_the_hub)
	if carter != null:
		carter.visible = wanted
		if wanted: _load_handles(carriage.position.y, carriage.position.x)
		_watch_the_hub()

func _watch_the_hub(_changed: Variant = null) -> void:
	if not is_instance_valid(carter): return
	var attention := carter.get_node_or_null("Attention") as AnimationPlayer
	if attention == null: return
	var reduced := is_instance_valid(_viewer_settings) and bool(_viewer_settings.settings.get("reduced_motion", false))
	if not carter.is_visible_in_tree() or reduced:
		attention.stop()
		carter.set_blend_shape_value(4,.73 if reduced else .06)
	elif not attention.is_playing():
		attention.play(&"WatchTheHub")

func _load_handles(lift: float, roll: float) -> void:
	if carter == null or not carter.visible: return
	var high := clampf(lift/LIFT,0.0,1.0)
	var forward := clampf(roll/TRAVEL,0.0,1.0)
	# Complete two-handed grips were fitted at each corner of this motion.
	# Blend the loads about his planted feet as the shafts rise and advance.
	carter.set_blend_shape_value(0,clampf(-lift/.028,0.0,1.0))
	carter.set_blend_shape_value(1,high*(1.0-forward))
	carter.set_blend_shape_value(2,forward*(1.0-high))
	carter.set_blend_shape_value(3,high*forward)

func _locate(layout: Place, at: Vector3) -> void:
	preload("res://scripts/builders/novel/greyfen_gate_siv.gd").project(self, layout == Place.BASKET, layout == Place.REPAIR)
	if place == layout and position.is_equal_approx(at): return
	place = layout
	position = at
	rotation.y = deg_to_rad(-22.0) if place == Place.YARD else 0.0
	_working = false
	_shot = 0
	chock.visible = place in [Place.REPAIR, Place.MENDED]
	match place:
		Place.BASKET: _pose(0.0, -0.028, 0.0)
		Place.REPAIR: _pose(0.0, LIFT, 0.0)
		Place.MENDED: _pose(1.0, 0.0, TRAVEL)
		_: _pose(1.0, 0.0, 0.0)

static func begin(layer: Node, area: Node3D):
	if not is_instance_valid(area) or area.get("interaction_id") != REPAIR or not layer.work_is_current(area): return null
	var cart = layer.game.zone_root.get_node_or_null(CART)
	if cart == null or cart.place != Place.REPAIR or not cart.is_visible_in_tree(): return null
	var settings = layer.game.input_router.settings_manager
	cart._still = settings != null and bool(settings.settings.get("reduced_motion", false))
	cart._working = true
	cart.advance(0.0)
	return cart

func advance(fraction: float) -> void:
	if not _working or _still: return
	# The rim pulls into line before the linchpin goes down through the axle.
	var seated := smoothstep(0.10, 0.91, clampf(fraction, 0.0, 1.0))
	_pose(seated, LIFT, 0.0)

func cancel_work() -> void:
	if not _working: return
	_working = false
	if place == Place.REPAIR: _pose(0.0, LIFT, 0.0)

func start_weight(owner_id: int) -> void:
	if place != Place.MENDED: return
	_shot = owner_id
	show_weight(owner_id, 0.0)

func show_weight(owner_id: int, progress: float) -> void:
	if _shot != owner_id or place != Place.MENDED: return
	var roll := smoothstep(0.08, 0.90, progress)
	var load := smoothstep(0.50, 0.81, progress)
	_pose(1.0, LIFT * (1.0 - load), TRAVEL * roll)

func finish_weight(owner_id: int) -> void:
	if _shot != owner_id: return
	_shot = 0
	if place == Place.MENDED: _pose(1.0, 0.0, TRAVEL)

func _pose(seated: float, lift: float, roll: float) -> void:
	carriage.position = Vector3(roll, lift, 0)
	_load_handles(lift,roll)
	wheel.rotation.x = deg_to_rad(6.0) * (1.0 - smoothstep(0.0, 0.62, seated))
	wheel.position.z = (1.0 - seated) * 0.025
	rim.rotation.z = -roll / RADIUS
	var travel := smoothstep(0.38, 1.0, seated)
	pin.position = Vector3(0, 0.072 * (1.0 - travel), 0)
	pin.rotation.z = -0.095 * (1.0 - travel)

func _build() -> void:
	carriage = Node3D.new()
	carriage.name = "Carriage"
	add_child(carriage)
	# Keep the village wheelbarrow's one-metre tray, shafts and front wheel.
	_board(carriage, "WheelbarrowTray", Vector3(0, 0.38, 0), Vector3(1.0, 0.24, 0.55), TIMBER)
	for side: float in [-1.0, 1.0]:
		_board(carriage, "Shaft", Vector3(-0.62, 0.42, 0.23 * side), Vector3(0.75, 0.07, 0.07), PALE)
		_board(carriage, "Fork", Vector3(0.335, HUB.y, 0.14 * side), Vector3(0.49, 0.064, 0.054), PALE)
		_board(carriage, "Foot", Vector3(-0.31, 0.16, 0.22 * side), Vector3(0.05, 0.28, 0.05), TIMBER)
	var axle := _cylinder(0.029, 0.45)
	var axle_mesh := _part(carriage, "Axle", axle, HUB, IRON, "metal")
	axle_mesh.rotation.x = PI * 0.5
	wheel = Node3D.new()
	wheel.name = "Wheel"
	carriage.add_child(wheel)
	wheel.position = HUB
	rim = Node3D.new()
	rim.name = "RunningRim"
	wheel.add_child(rim)
	_ring(rim, "WoodenFelloe", 0.191, 0.217, TIMBER, 1.8)
	_ring(rim, "IronTyre", 0.213, RADIUS, IRON, 5.0)
	for spoke in 4:
		var bar := _board(rim, "Spoke", Vector3.ZERO, Vector3(0.39, 0.024, 0.024), PALE)
		bar.rotation.z = spoke * PI / 4.0
	var boss := _part(rim, "SplitHub", _cylinder(0.061, 0.148), Vector3.ZERO, TIMBER)
	boss.rotation.x = PI * 0.5
	_board(rim, "HubSplit", Vector3(0.022, 0.017, 0.0745), Vector3(0.034, 0.004, 0.003), Color("#322a24")).rotation.z = 0.49
	pin_seat = _mark(carriage, "AxleEye", HUB + Vector3(0, 0.015, 0.195))
	pin = Node3D.new()
	pin.name = "Linchpin"
	pin_seat.add_child(pin)
	_part(pin, "Shank", _cylinder(0.009, 0.133), Vector3(0, 0.010, 0), IRON, "metal")
	_board(pin, "WornHead", Vector3(0, 0.081, 0), Vector3(0.044, 0.015, 0.025), Color("#9a8e75"), "metal")
	chock = Node3D.new()
	chock.name = "AxleBlock"
	add_child(chock)
	# A short washer-block supports the near fork while the rim is lifted.
	# Once the cart rolls forward the fork clears it and the tyre meets earth.
	_board(chock, "TimberBlock", Vector3(0.115, 0.147, -0.14), Vector3(0.12, 0.25, 0.067), TIMBER)
	_mark(carriage, "CabbageSeat", Vector3(0, 0.50, 0.015))
	_mark(self, "CabbageLanding", Vector3(-0.14, 0.0, 0.83))

static func _mark(parent: Node3D, title: String, at: Vector3) -> Marker3D:
	var mark := Marker3D.new()
	mark.name = title
	parent.add_child(mark)
	mark.position = at
	return mark

static func _board(parent: Node3D, title: String, at: Vector3, size: Vector3, colour: Color, surface: String = "timber") -> MeshInstance3D:
	return _part(parent, title, Joinery.box(size), at, colour, surface)

static func _part(parent: Node3D, title: String, mesh: Mesh, at: Vector3, colour: Color, surface: String = "timber") -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = title
	piece.mesh = mesh
	piece.material_override = Joinery.material(colour, surface)
	parent.add_child(piece, true)
	piece.position = at
	return piece

static func _cylinder(radius: float, height: float) -> CylinderMesh:
	var rod := CylinderMesh.new()
	rod.top_radius = radius
	rod.bottom_radius = radius
	rod.height = height
	rod.radial_segments = 14
	rod.rings = 0
	return rod

static func _ring(parent: Node3D, title: String, inner: float, outer: float, colour: Color, width: float) -> void:
	var band := TorusMesh.new()
	band.inner_radius = inner
	band.outer_radius = outer
	band.rings = 20
	band.ring_segments = 6
	var piece := _part(parent, title, band, Vector3.ZERO, colour, "metal" if title == "IronTyre" else "timber")
	piece.rotation.x = PI * 0.5
	piece.scale.y = width
