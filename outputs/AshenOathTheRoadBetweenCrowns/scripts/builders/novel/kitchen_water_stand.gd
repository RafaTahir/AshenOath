extends Node3D

const Fittings = preload("res://scripts/builders/novel/tabletop.gd")
const Paper = preload("res://scripts/views/novel/cinematic_paper_props.gd")
const WATER := "novel_kitchen_water_0"
const HOURS := "novel_kitchen_water_1"
const MOUNT := ^"KitchenWaterStand"
# Between the chopping bench and the reading table, outside the stone aisle.
const FOOT := Vector3(-3.94, 0, 4.26)
const TOP := 0.665
const BACK := Vector3(-0.16, TOP, -0.09)
const EDGE := Vector3(0.17, TOP, 0.06)
const NOTE := Vector3(-0.145, TOP + 0.002, 0.095)

var jar: Node3D
var slip: MeshInstance3D
var step := 0
var operation := ""
var reduced := false

static func project(layer: Node):
	if layer.zone != "record_hall": return null
	var root: Node3D = layer.game.zone_root
	var state: Node = layer.game.story_state
	var stand = root.get_node_or_null(MOUNT)
	var raw: Variant = state.get_flag("novel_step_kitchen_water", 0)
	var completed: Variant = state.get_flag("novel_done_kitchen_water", false)
	var reached := 2 if completed is bool and completed else (clampi(int(raw), 0, 2) if raw is float or raw is int else 0)
	if reached == 0 and not layer.turns.has("kitchen_water"):
		if stand != null:
			stand.cancel_work()
			stand.hide()
		return null
	if stand == null:
		var room := root.find_child("RecordHallAuthoredArchive", true, false) as MeshInstance3D
		if room == null or room.mesh == null or not room.is_visible_in_tree(): return null
		stand = new()
		stand.name = "KitchenWaterStand"
		root.add_child(stand)
		stand.global_transform = room.global_transform.translated_local(FOOT)
		stand._furnish()
	stand.show()
	if stand.step != reached: stand.operation = ""
	stand.step = reached
	if stand.operation.is_empty(): stand._pose(0.0)
	for id: String in [WATER, HOURS]:
		var area := layer.stations.get(id) as Node3D
		if is_instance_valid(area):
			var mark: Vector3 = EDGE + Vector3.UP * 0.15 if id == WATER else NOTE
			area.set_meta("interaction_anchor", area.to_local(stand.to_global(mark)))
	return stand

static func begin(layer: Node, area: Node3D):
	if not layer.work_is_current(area): return null
	var stand = project(layer)
	if stand == null: return null
	var id := str(area.get("interaction_id"))
	if (stand.step == 0 and id == WATER) or (stand.step == 1 and id == HOURS):
		stand.operation = id
		var settings = layer.game.input_router.settings_manager
		stand.reduced = settings != null and bool(settings.settings.get("reduced_motion", false))
		stand.advance(0.0)
		return stand
	return null

func advance(fraction: float) -> void:
	if not operation.is_empty():
		_pose(1.0 if reduced else smoothstep(0.0, 1.0, clampf(fraction, 0.0, 1.0)))

func cancel_work() -> void:
	operation = ""
	_pose(0.0)

func _pose(progress: float) -> void:
	jar.position = BACK if step == 0 else EDGE
	if operation == WATER:
		jar.position = BACK.lerp(EDGE, progress) + Vector3.UP * (0.055 * sin(PI * progress))
	slip.visible = step == 2 or operation == HOURS
	slip.position = NOTE
	slip.rotation = Vector3(0, -0.12, 0)
	if operation == HOURS:
		slip.position += Vector3(-0.025, 0.135, 0.13) * (1.0 - progress)
		slip.rotation.x = -0.46 * (1.0 - progress)

func _furnish() -> void:
	var timber := Color("#70503b")
	Fittings.box(self, Vector3(0, TOP - 0.028, 0), Vector3(0.73, 0.056, 0.49), timber)
	for x: float in [-0.266, 0.266]:
		for z: float in [-0.16, 0.16]:
			Fittings.box(self, Vector3(x, 0.306, z), Vector3(0.055, 0.612, 0.057), timber.darkened(0.12))
		Fittings.box(self, Vector3(x, 0.178, 0), Vector3(0.039, 0.052, 0.34), timber)
	Fittings.box(self, Vector3(0, 0.178, 0), Vector3(0.54, 0.042, 0.040), timber)
	jar = Node3D.new()
	jar.name = "CoveredWaterJar"
	add_child(jar)
	var clay := Color("#ad785b")
	_ring(0.008, 0.078, 0.083, 0.016, clay.darkened(0.15))
	_ring(0.070, 0.083, 0.128, 0.108, clay)
	_ring(0.153, 0.128, 0.124, 0.058, clay)
	_ring(0.210, 0.124, 0.075, 0.056, clay)
	_ring(0.249, 0.075, 0.080, 0.022, clay.darkened(0.08))
	_ring(0.263, 0.085, 0.082, 0.012, Color("#9b7858"))
	_ring(0.277, 0.019, 0.022, 0.018, Color("#74543c"))
	slip = Fittings.box(self, NOTE, Vector3(0.231, 0.003, 0.143), Color("#d6c7a6"))
	slip.name = "DeliveryHours"
	var ink := Paper.inscribe(slip, "Grain store\nDelivery hours", Paper.IRON_GALL)
	ink.font_size = 36
	ink.pixel_size = 0.00053
	ink.position.y = 0.0022
	# The rest of the public sheet stays folded beneath its heading.
	Fittings.box(slip, Vector3(0, -0.0010, -0.005), Vector3(0.224, 0.001, 0.144), Color("#c4b492"))
	_pose(0.0)

func _ring(y: float, lower: float, upper: float, height: float, tint: Color) -> void:
	var shell := CylinderMesh.new()
	shell.radial_segments = 18
	shell.rings = 1
	shell.bottom_radius = lower
	shell.top_radius = upper
	shell.height = height
	Fittings.part(jar, shell, Vector3(0, y, 0), tint)

static func passage() -> Dictionary:
	return {"shots":[{"site_arrangement":Reading.new(), "subject":"node:GuardDeliveryHours",
		"framing":"insert", "include_player":false, "elevation_degrees":54.0, "seconds":3.6,
		"caption":"The delivery hours lie beside the covered water jar. The guard can take them home."}]}

class Reading extends RefCounted:
	var stand: Node3D

	func bind_site(game: Node, site: Node3D, shot: Dictionary) -> bool:
		if game.current_zone_id != "record_hall" or site.get("interaction_id") != "novel_kitchen_water_1": return false
		stand = game.zone_root.get_node_or_null("KitchenWaterStand") as Node3D
		if stand == null or not stand.is_visible_in_tree() or stand.get("step") != 2: return false
		var size := game.get_viewport().get_visible_rect().size
		var aspect := maxf(0.1, size.x / maxf(1.0, size.y))
		var half_angle := tan(deg_to_rad(18.5)) * aspect * clampf(1.0 / aspect, 1.0, 1.7)
		shot.axis = stand.global_basis * Vector3(0.10, 0, 1.0)
		shot.distance = maxf(0.74, 0.33 / half_angle)
		return true

	func dress(stage: Node3D) -> void:
		var aim := Marker3D.new()
		aim.name = "GuardDeliveryHours"
		stage.add_child(aim)
		aim.global_position = stand.to_global(Vector3(0.015, 0.747, 0.065))
		stand.tree_exiting.connect(Callable(stage.get_parent(), "skip"), CONNECT_DEFERRED | CONNECT_ONE_SHOT)
