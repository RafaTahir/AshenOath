extends Node3D

const Held = preload("res://scripts/held_prop_geometry.gd")
const Craft = preload("res://scripts/prop_craft_geometry.gd")
const Reach = preload("res://scripts/views/novel/mill_cup_reach.gd")
const STATION := "novel_workers_count_0"
const BENCH := "MillSouthYardDryBench"
const DISPLAY := "SouthYardWater"
const WATER_FOOT := Vector3(-3.8, 0, 9.7)
const SEAT_TOP := 0.49
const SERVING_TOP := 0.66
const CUP_HOME := Vector3(0.18, SERVING_TOP, -0.092)
const CUP_LEFT := Vector3(0.558, SERVING_TOP, -0.070)
const JUG_FOOT := Vector3(0.18, SERVING_TOP, 0.085)
const MOUTH := Vector3(CUP_HOME.x, SERVING_TOP + 0.182, CUP_HOME.z)
const FILL_LOW := 0.018
const FILL_HIGH := 0.101

var cup: Node3D
var cup_water: MeshInstance3D
var jug_water: MeshInstance3D
var stream: MeshInstance3D
var peg: Node3D
var peg_grip: Marker3D
var cup_grip: Marker3D
var palm: Marker3D
var reach: Reach
var _working := false
var _reduced := false
var _passed := false
var _jug_material: Material
var _tap_material: Material
static var _ring: TorusMesh
static var _unit_cylinder: CylinderMesh

## Keep the everyday seat, both existing feet and their original solid collider.
## Neither Use point moves. Both feet stand beyond an end of its 1.3 m seat.
static func attach(service: Node, bench: Node3D, rest_at: Vector3) -> void:
	var root: Node3D = service.host.zone_root
	bench.name = BENCH
	var rest := root.get_node_or_null("rest_mill") as Node3D
	var start := root.to_local(rest.global_position) if rest != null else rest_at
	_align(bench, start, WATER_FOOT)
	var display := new()
	display.name = DISPLAY
	bench.add_child(display)
	display.hide()
	var layer := service.get_parent().get_node_or_null("NovelScenes")
	if layer != null:
		project(layer)
		# A cold sector can publish the everyday furniture while the first
		# water action is already running. Join that timer at its actual time.
		var site := layer.stations.get(STATION) as Node3D
		if is_instance_valid(site) and layer.work_is_current(site) and not is_instance_valid(layer.station_work):
			var work = begin(layer, site)
			if work != null:
				layer.station_work = work
				work.advance(layer.elapsed / float(layer.turns.workers_count.beat.seconds))

static func _align(bench: Node3D, rest: Vector3, water: Vector3) -> void:
	var along := (water - rest).slide(Vector3.UP).normalized()
	if along.is_zero_approx(): return
	var across := along.cross(Vector3.UP)
	# Keep the adjacent ash-wash bowl clear to +across and the cookpot clear
	# to -across. The serving end faces the already established clean yard.
	bench.transform = Transform3D(Basis(along, Vector3.UP, across), (rest + water) * 0.5 - across * 0.075)

static func _served(state: Node) -> bool:
	var step: Variant = state.get_flag("novel_step_workers_count", 0)
	var done: Variant = state.get_flag("novel_done_workers_count", false)
	return (typeof(done) == TYPE_BOOL and done) or ((step is int or step is float) and step >= 1)

static func project(layer: Node) -> void:
	if layer.zone != "old_mill": return
	var root: Node3D = layer.game.zone_root
	var view = root.get_node_or_null(BENCH + "/" + DISPLAY)
	if view == null: return # The everyday builder also projects when its real bench arrives.
	var served := _served(layer.game.story_state)
	var turn: Dictionary = layer.turns.get("workers_count", {})
	var waiting: bool = turn.get("index", -1) == 0
	view.visible = served or waiting
	if not view.visible:
		view.cancel_work()
		return
	if view.cup == null: view._build()
	var rest := root.get_node_or_null("rest_mill") as Node3D
	var area := layer.stations.get(STATION) as Node3D
	if is_instance_valid(area) and is_instance_valid(rest):
		_align(view.get_parent(), root.to_local(rest.global_position), root.to_local(area.global_position))
		area.set_meta("interaction_anchor", area.to_local(view.peg_grip.global_position))
	if view._passed != served or not waiting: view.cancel_work()
	view._passed = served
	if not view._working: view._settle()

static func begin(layer: Node, area: Node3D):
	if not is_instance_valid(area) or area.get("interaction_id") != STATION or not layer.work_is_current(area): return null
	project(layer)
	var view = layer.game.zone_root.get_node_or_null(BENCH + "/" + DISPLAY)
	if view == null or not view.is_visible_in_tree() or view._passed or view.cup == null: return null
	var settings = layer.game.input_router.settings_manager
	view._reduced = settings != null and bool(settings.settings.get("reduced_motion", false))
	view._working = true
	view.advance(0.0)
	view.reach = Reach.fit(layer.game.player, view.palm)
	return view

func _build() -> void:
	var wood := Craft.material(Color("#685139"))
	_tap_material = Craft.material(Color("#907553"))
	_jug_material = Craft.material(Color("#9b674c"), "clay")
	var tin := Craft.material(Color("#a6aaa0"), "iron")
	var water := StandardMaterial3D.new()
	water.albedo_color = Color("#719b9f")
	water.roughness = 0.23
	water.metallic = 0.16
	# A short serving board sits over this end of the existing dry bench.
	# Its other end stays bare and reachable from the regular rest footpoint.
	for x in [-0.012, 0.54]:
		_piece(self, "Cleat", Craft.box(Vector3(0.073, 0.129, 0.33)), Vector3(x, SEAT_TOP + 0.0645, 0), wood)
	_piece(self, "ServingBoard", Craft.box(Vector3(0.70, 0.041, 0.40)), Vector3(0.285, SERVING_TOP - 0.0205, 0), wood)
	_piece(self, "WaterJug", Held.vessel(0.109, 0.080, 0.337, 0.010, 20), JUG_FOOT + Vector3.UP * 0.1685, _jug_material)
	_handle(self, "JugHandle", JUG_FOOT + Vector3(-0.112, 0.204, 0), 0.058, 0.084, _jug_material)
	jug_water = _disc(self, "JugWater", JUG_FOOT, water)
	var tap := Vector3(JUG_FOOT.x, SERVING_TOP + 0.205, CUP_HOME.z)
	_rod(self, "WoodenTap", Vector3(JUG_FOOT.x, tap.y, JUG_FOOT.z - 0.084), tap, 0.016, _tap_material)
	_rod(self, "DownturnedSpout", tap, MOUTH, 0.011, _tap_material)
	peg = Node3D.new()
	peg.name = "Stopcock"
	peg.position = tap + Vector3(0, 0.014, 0.030)
	add_child(peg)
	_piece(peg, "TurningPeg", Craft.box(Vector3(0.106, 0.019, 0.023)), Vector3(0.024, 0, 0), _tap_material)
	peg_grip = _mark(peg, "ThumbOnPeg", Vector3(0.061, 0, 0))
	cup = Node3D.new()
	cup.name = "SharedCup"
	add_child(cup)
	_piece(cup, "HollowTinCup", Held.vessel(0.064, 0.048, 0.118, 0.0045, 20), Vector3.UP * 0.059, tin)
	_handle(cup, "CupHandle", Vector3(0.078, 0.070, 0), 0.033, 0.040, tin)
	cup_grip = _mark(cup, "PalmAtHandle", Vector3(0.106, 0.069, 0))
	cup_water = _disc(cup, "DrinkingWater", Vector3.ZERO, water)
	stream = _disc(self, "WaterFromSpout", MOUTH, water)
	palm = _mark(self, "WorkHand", MOUTH)
	_settle()

func advance(fraction: float) -> void:
	if not _working: return
	# The still version holds one readable contact under the open tap until the
	# existing action commits; its final position comes from that same receipt.
	var p := 0.38 if _reduced else clampf(fraction, 0.0, 1.0)
	var valve := smoothstep(0.035, 0.20, p) * (1.0 - smoothstep(0.47, 0.58, p))
	peg.rotation.y = -valve * PI * 0.48
	var amount := smoothstep(0.15, 0.56, p)
	_levels(amount)
	var handoff := smoothstep(0.68, 0.93, p)
	cup.position = CUP_HOME.lerp(CUP_LEFT, handoff)
	cup.position.y += 0.021 * sin(handoff * PI)
	var surface := cup.position + Vector3.UP * lerpf(FILL_LOW, FILL_HIGH, amount)
	stream.visible = valve > 0.075
	if stream.visible:
		stream.position = (MOUTH + surface) * 0.5
		stream.scale = Vector3(0.0075 * valve, maxf(0.001, MOUTH.y - surface.y), 0.0075 * valve)
	palm.global_position = peg_grip.global_position.lerp(cup_grip.global_position, smoothstep(0.57, 0.67, p))
	if is_instance_valid(reach): reach.weight = smoothstep(0.0, 0.13, p) * (1.0 - smoothstep(0.92, 1.0, p))

func cancel_work() -> void:
	_working = false
	if is_instance_valid(reach):
		reach.active = false
		reach.queue_free()
		reach = null
	if cup != null: _settle()

func _settle() -> void:
	cup.position = CUP_LEFT if _passed else CUP_HOME
	peg.rotation = Vector3.ZERO
	stream.hide()
	_levels(1.0 if _passed else 0.0)
	if _passed:
		# A wet bottom inside the one cup left at the far end.
		cup_water.position.y = FILL_LOW
		cup_water.scale = Vector3(0.088, 0.0014, 0.088)

func _levels(amount: float) -> void:
	cup_water.visible = amount > 0.001
	cup_water.position.y = lerpf(FILL_LOW, FILL_HIGH, amount)
	var radius := lerpf(0.046, 0.057, amount)
	cup_water.scale = Vector3(radius * 2.0, 0.002, radius * 2.0)
	# The cup takes one portion. Both surfaces remain inside their tapered rims.
	jug_water.position = JUG_FOOT + Vector3.UP * lerpf(0.291, 0.262, amount)
	var jug_radius := lerpf(0.093, 0.090, amount)
	jug_water.scale = Vector3(jug_radius * 2.0, 0.002, jug_radius * 2.0)

func _exit_tree() -> void:
	if is_instance_valid(reach):
		reach.active = false
		reach.queue_free()
		reach = null

static func _piece(parent: Node3D, title: String, mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = title
	part.mesh = mesh
	part.material_override = material
	part.position = at
	parent.add_child(part, true)
	return part

static func _mark(parent: Node3D, title: String, at: Vector3) -> Marker3D:
	var point := Marker3D.new()
	point.name = title
	point.position = at
	parent.add_child(point)
	return point

static func _disc(parent: Node3D, title: String, at: Vector3, material: Material) -> MeshInstance3D:
	if _unit_cylinder == null:
		_unit_cylinder = CylinderMesh.new()
		_unit_cylinder.top_radius = 0.5
		_unit_cylinder.bottom_radius = 0.5
		_unit_cylinder.height = 1.0
		_unit_cylinder.radial_segments = 20
		_unit_cylinder.rings = 1
	return _piece(parent, title, _unit_cylinder, at, material)

static func _rod(parent: Node3D, title: String, a: Vector3, b: Vector3, radius: float, material: Material) -> void:
	var part := _disc(parent, title, (a + b) * 0.5, material)
	var up := (b - a).normalized()
	part.quaternion = Quaternion(Vector3.UP, up) if up.dot(Vector3.UP) > -0.999 else Quaternion(Vector3.RIGHT, PI)
	part.scale = Vector3(2.0 * radius, a.distance_to(b), 2.0 * radius)

static func _handle(parent: Node3D, title: String, at: Vector3, width: float, height: float, material: Material) -> void:
	if _ring == null:
		_ring = TorusMesh.new()
		_ring.inner_radius = 0.72
		_ring.outer_radius = 1.0
		_ring.rings = 18
		_ring.ring_segments = 6
	var part := _piece(parent, title, _ring, at, material)
	part.rotation.x = PI * 0.5
	part.scale = Vector3(width, width, height)
