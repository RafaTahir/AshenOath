extends Node3D

const Joinery = preload("res://scripts/prop_craft_geometry.gd")
const Held = preload("res://scripts/held_prop_geometry.gd")
const STATION := "novel_mira_basin_0"
const DISPLAY := "MiraWindowWash"
const HOUSE := "DressedVillageHouse_WestLane"
const SHOP := "mira_apothecary"

var basin: Node3D
var bowl: MeshInstance3D
var _water: Node3D
var _ring: MeshInstance3D
var _pad: Node3D
var _sill: Node3D
var _enabled := false
var _at_window := false
var _fitted := false
var _working := false
var _reduced := false
var _counter_support := Transform3D.IDENTITY
var _window_support := Transform3D.IDENTITY

static func moved(state: Node) -> bool:
	if state.get_flag("novel_done_mira_basin", false) == true: return true
	var step: Variant = state.get_flag("novel_step_mira_basin", 0)
	return (step is int or step is float) and step >= 1

static func project(layer: Node) -> void:
	if layer.zone != "greyfen": return
	var root: Node3D = layer.game.zone_root
	var delivered := moved(layer.game.story_state)
	var turn: Dictionary = layer.turns.get("mira_basin", {})
	var shown: bool = delivered or turn.get("index", -1) == 0
	var view = root.get_node_or_null(DISPLAY)
	if view == null:
		if not shown: return
		view = new()
		view.name = DISPLAY
		root.add_child(view)
	view._set_state(shown, delivered)

static func settled_bowl(game: Node) -> Node3D:
	if game.current_zone_id != "greyfen" or not is_instance_valid(game.zone_root) or not moved(game.story_state): return null
	var view = game.zone_root.get_node_or_null(DISPLAY)
	if view == null or not view._at_window or not view._fitted or not view.is_visible_in_tree(): return null
	return view.bowl if is_instance_valid(view.bowl) and view.bowl.is_visible_in_tree() else null

func _ready() -> void:
	hide()
	_build()
	var root := get_parent()
	# In the fast opening either fitting can arrive after the novel layer.
	# Both owners add their furniture in the same construction call.
	root.child_entered_tree.connect(_furniture_arrives)
	root.child_exiting_tree.connect(_furniture_leaves)

func _furniture_arrives(child: Node) -> void:
	if child.name == HOUSE or child.name == SHOP: _fit.call_deferred()

func _furniture_leaves(child: Node) -> void:
	if child.name != HOUSE and child.name != SHOP: return
	_working = false
	_fitted = false
	hide()

func _set_state(shown: bool, delivered: bool) -> void:
	if not shown or delivered != _at_window: _working = false
	_enabled = shown
	_at_window = delivered
	if not shown:
		hide()
		return
	if not _fitted:
		_fit()
	elif not _working:
		_rest()

func _fit() -> void:
	if not _enabled or not is_inside_tree() or is_queued_for_deletion(): return
	var root := get_parent()
	var house := root.get_node_or_null(HOUSE) as Node3D
	var visual := root.get_node_or_null(HOUSE + "/AuthoredHouse") as MeshInstance3D
	var shop := root.get_node_or_null(SHOP + "/GreyfenSocialFurniture") as MeshInstance3D
	if house == null or visual == null or visual.mesh == null or shop == null or shop.mesh == null:
		return
	if not shop.mesh.has_meta("counter_height"): return
	var height := float(shop.mesh.get_meta("counter_height"))
	# The stock jars run across z=.30. Use the free front lip, with clearance
	# for the wrapping behind the left jar and the care worker behind the stall.
	var counter_top := shop.to_global(Vector3(0.02, height, 0.59))
	_pad.global_transform = Transform3D(shop.global_basis.orthonormalized(), counter_top)
	_counter_support = _pad.global_transform.translated_local(Vector3.UP * 0.012)
	# This specific rear window faces the stall. Its lower frame starts near
	# y=.98 and its glazing is at z=1.89 in the west-lane house's own axes.
	var shelf_height := maxf(0.985, house.to_local(counter_top).y + 0.054)
	_sill.global_transform = Transform3D(house.global_basis.orthonormalized(), house.to_global(Vector3(-1.42, shelf_height, 2.17)))
	_window_support = _sill.global_transform
	_fitted = true
	if not _working: _rest()

static func begin(layer: Node, area: Node3D):
	if not is_instance_valid(area) or area.get("interaction_id") != STATION or not layer.work_is_current(area): return null
	project(layer)
	var view = layer.game.zone_root.get_node_or_null(DISPLAY)
	if view == null or not view._fitted or view._at_window or not view.is_visible_in_tree(): return null
	var settings = layer.game.input_router.settings_manager
	view._reduced = settings != null and bool(settings.settings.get("reduced_motion", false))
	view._working = true
	view.advance(0.0)
	return view

func advance(fraction: float) -> void:
	if not _working or _reduced or not _fitted: return
	var t := clampf(fraction, 0.0, 1.0)
	var carry := smoothstep(0.17, 0.78, t)
	var lift := smoothstep(0.035, 0.22, t) * (1.0 - smoothstep(0.73, 0.89, t))
	var pose := _counter_support.interpolate_with(_window_support, carry)
	var clear_edge := _counter_support.basis.z * (0.052 * sin(carry * PI))
	pose.origin += clear_edge + Vector3.UP * (0.075 * lift)
	basin.global_transform = pose
	# Only the water yields as the bowl starts, stops, and touches the sill.
	_water.rotation.z = 0.018 * sin(carry * TAU)
	var spread := clampf((t - 0.83) / 0.17, 0.0, 1.0)
	_ring.visible = spread > 0.0 and spread < 0.98
	_ring.scale = Vector3.ONE * lerpf(0.32, 0.92, spread)

func cancel_work() -> void:
	if not _working: return
	_working = false
	if _enabled and _fitted: _rest()

func _rest() -> void:
	show()
	basin.global_transform = _window_support if _at_window else _counter_support
	_water.rotation = Vector3.ZERO
	_ring.hide()

func _build() -> void:
	_pad = Node3D.new()
	_pad.name = "CounterPad"
	add_child(_pad)
	# A folded square supports the round foot while it waits on the counter.
	_piece(_pad, "FoldedLinen", Joinery.box(Vector3(0.31, 0.012, 0.23)), Vector3(0, 0.006, 0), Joinery.material(Color("#aa9e84"), "cloth"))
	_sill = Node3D.new()
	_sill.name = "WindowLedge"
	add_child(_sill)
	var timber := Joinery.material(Color("#76634a"))
	_piece(_sill, "WashShelf", Joinery.box(Vector3(0.53, 0.04, 0.56)), Vector3(0, -0.020, -0.060), timber)
	for side: float in [-1.0, 1.0]:
		var bracket := _piece(_sill, "ShelfSupport", Joinery.box(Vector3(0.034, 0.042, 0.32)), Vector3(0.17 * side, -0.105, -0.18), timber)
		bracket.rotation.x = -0.43
	basin = Node3D.new()
	basin.name = "Basin"
	add_child(basin)
	var glaze := StandardMaterial3D.new()
	glaze.albedo_color = Color("#b6b0a0")
	glaze.roughness = 0.42
	bowl = _piece(basin, "CleanBowl", Held.vessel(0.147, 0.069, 0.089, 0.008, 24), Vector3(0, 0.0445, 0), glaze)
	_water = Node3D.new()
	_water.name = "WaterSurface"
	basin.add_child(_water)
	_water.position.y = 0.077
	var water := StandardMaterial3D.new()
	water.albedo_color = Color("#647d7b")
	water.roughness = 0.24
	var surface := CylinderMesh.new()
	surface.top_radius = 0.128
	surface.bottom_radius = 0.127
	surface.height = 0.003
	surface.radial_segments = 24
	surface.rings = 0
	_piece(_water, "CleanWater", surface, Vector3.ZERO, water)
	var seam := TorusMesh.new()
	seam.inner_radius = 0.101
	seam.outer_radius = 0.104
	seam.rings = 24
	seam.ring_segments = 4
	var glint := StandardMaterial3D.new()
	glint.albedo_color = Color("#91a29a")
	glint.roughness = 0.31
	_ring = _piece(_water, "LastRipple", seam, Vector3(0, 0.002, 0), glint)
	_ring.hide()

static func _piece(parent: Node3D, title: String, mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.name = title
	item.mesh = mesh
	item.material_override = material
	parent.add_child(item, true)
	item.position = at
	return item
