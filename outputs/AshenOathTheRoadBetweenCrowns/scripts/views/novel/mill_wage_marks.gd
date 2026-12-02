extends Node3D

const Table = preload("res://scripts/builders/novel/tabletop.gd")
const Grain = preload("res://scripts/prop_craft_geometry.gd")
const COUNT := "novel_workers_count_1"
const LEDGER := "novel_mill_measures_0"
const RECORD := "novel:seven_out"
const MOUNT := "SouthYardWageMarks"
const INK := Color("#352d25")
const FIRST := -0.107
const LAST := 0.089

var own_table: Node3D
var leaf: Node3D
var guide: Node3D
var checked := false
var working := false
var reduced := false

static func project(layer: Node) -> void:
	if layer.zone != "old_mill": return
	var active: bool = layer.turns.get("workers_count", {}).get("index", -1) == 1
	var earned: bool = layer.game.story_state.has_evidence(RECORD)
	var view = layer.get_node_or_null(MOUNT)
	if not active and not earned:
		if view != null: view._retire()
		return
	if view == null:
		view = new()
		view.name = MOUNT
		layer.add_child(view)
	view._seat(layer, active, earned)

func _seat(layer: Node, active: bool, earned: bool) -> void:
	var count_site := layer.stations.get(COUNT) as Node3D
	var ledger_site := layer.stations.get(LEDGER) as Node3D
	var shared: Node3D
	var place_table := false
	if is_instance_valid(ledger_site) and ledger_site.is_visible_in_tree() and layer.game.story_state.get_flag("mill_records_saved", false) == true:
		shared = ledger_site.get_node_or_null("Workpiece") as Node3D
	# Adopt the count station's original paper-and-timber workpiece. Its Use
	# area retires just before the result shot; the physical table can stay.
	if is_instance_valid(count_site):
		var original := count_site.get_node_or_null("Workpiece") as Node3D
		if original != null:
			if is_instance_valid(own_table):
				original.queue_free()
			else:
				original.reparent(self, false)
				own_table = original
				place_table = true
	if not is_instance_valid(own_table) and shared == null:
		# An already checked older journey may enter without either Use area.
		own_table = Table.dress(self, "copy")
		place_table = true
	if is_instance_valid(own_table):
		own_table.visible = shared == null
		if is_instance_valid(ledger_site):
			own_table.global_transform = ledger_site.global_transform
		elif place_table:
			own_table.global_transform = _ledger_transform(layer)
	var surface := shared if shared != null else own_table
	if not is_instance_valid(surface): return
	if not is_instance_valid(leaf):
		_build_leaf(surface)
	elif leaf.get_parent() != surface:
		leaf.reparent(surface, false)
	leaf.show()
	checked = earned
	if not active or checked: working = false
	if not working: _rest()
	if active and is_instance_valid(count_site):
		count_site.set_meta("interaction_anchor", count_site.to_local(leaf.global_position))

static func _ledger_transform(layer: Node) -> Transform3D:
	# Use the authored wage-ledger coordinate even when rescuing its chest was
	# skipped. The count sheet is independently available on that surface.
	var zone: Node3D = layer.game.zone_root
	for scene: Dictionary in layer._book(2):
		if scene.id == "mill_measures":
			var at: Array = scene.beats[0].at
			return Transform3D(zone.global_basis, zone.to_global(Vector3(at[0], 0.0, at[1])))
	# The original count workpiece is still a valid support in a partial book.
	var area := layer.stations.get(COUNT) as Node3D
	return area.global_transform if is_instance_valid(area) else zone.global_transform

func _build_leaf(surface: Node3D) -> void:
	leaf = Node3D.new()
	leaf.name = "SouthYardCountSheet"
	surface.add_child(leaf)
	# The generic ledger/copy's actual leaves top out at .3545. The tied
	# pencil occupies x=.17; leave the other papers and the pencil exposed.
	leaf.position = Vector3(-0.066, 0.3570, 0.012)
	leaf.rotation.y = -0.058
	var paper := Grain.material(Color("#d1c19c"), "cloth")
	_piece(leaf, "CountSlip", Vector3.ZERO, Vector3(0.281, 0.004, 0.146), paper)
	# Count five in one group (the diagonal counts as its fifth stroke), then
	# two in the clear. None is made, erased or crossed off as payment here.
	for i in 4:
		var x := FIRST + 0.031 * i
		_stroke(Vector2(x - 0.003, 0.027), Vector2(x + 0.002 * (i % 2), -0.032 + 0.002 * (i % 3)))
	_stroke(Vector2(-0.118, 0.015), Vector2(-0.004, -0.022))
	_stroke(Vector2(0.052, 0.027), Vector2(0.055, -0.030))
	_stroke(Vector2(LAST, 0.025), Vector2(LAST + 0.003, -0.031))
	guide = Node3D.new()
	guide.name = "FoldedCountingTab"
	leaf.add_child(guide)
	guide.position = Vector3(FIRST, 0.0054, 0.054)
	var buff := Grain.material(Color("#90774d"), "cloth")
	_piece(guide, "Fold", Vector3.ZERO, Vector3(0.018, 0.003, 0.026), buff)
	_piece(guide, "TurnedEdge", Vector3(0, 0.002, 0.009), Vector3(0.018, 0.003, 0.006), buff)

func _stroke(a: Vector2, b: Vector2) -> void:
	var mid := (a + b) * 0.5
	var delta := b - a
	var ink := _piece(leaf, "WageStroke", Vector3(mid.x, 0.0031, mid.y), Vector3(0.0058, 0.0012, delta.length()), Grain.material(INK))
	ink.rotation.y = atan2(delta.x, delta.y)

static func begin(layer: Node, area: Node3D):
	if not is_instance_valid(area) or area.get("interaction_id") != COUNT or not layer.work_is_current(area): return null
	var view = layer.get_node_or_null(MOUNT)
	if view == null or view.checked or not view.readable(): return null
	var settings = layer.game.input_router.settings_manager
	view.reduced = settings != null and bool(settings.settings.get("reduced_motion", false))
	view.working = true
	return view

func advance(fraction: float) -> void:
	if not working or reduced or not is_instance_valid(guide): return
	var t := clampf(fraction, 0.0, 1.0)
	# Slide under the group of five, pause at the break, then read the pair.
	var x := lerpf(FIRST, -0.014, smoothstep(0.08, 0.55, t))
	guide.position.x = lerpf(x, LAST, smoothstep(0.66, 0.93, t))

func cancel_work() -> void:
	working = false
	_rest()

func _rest() -> void:
	if is_instance_valid(guide): guide.position.x = LAST if checked else FIRST

func readable() -> bool:
	return is_instance_valid(leaf) and leaf.is_visible_in_tree() and not leaf.is_queued_for_deletion()

func _retire() -> void:
	working = false
	checked = false
	if is_instance_valid(leaf): leaf.hide()
	if is_instance_valid(own_table): own_table.hide()

func _exit_tree() -> void:
	if is_instance_valid(leaf) and not is_ancestor_of(leaf): leaf.queue_free()

static func _piece(parent: Node3D, title: String, at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = title
	piece.mesh = Grain.box(size)
	piece.material_override = material
	parent.add_child(piece, true)
	piece.position = at
	return piece
