extends Node3D

const Table = preload("res://scripts/builders/novel/tabletop.gd")
const WEEKLY := "novel_weekly_count_1"
const KEY := "novel_refusal_book_2"
const HINGE := "novel_refusal_book_3"
const COMPARE := "novel_refusal_book_4"
const SITE := ^"KitchenRefusalBench"
# The old west worktable is centered at (-4.2,0,0.5), with its long axis
# along Z. Two bearers support the case under its open west edge.
const CASE_FOOT := Vector3(-4.78, 0.203, 0.94)
const DESK_TOP := Vector3(-3.922, 0.783, 5.70)
const TURN := PI * 0.5

var layer: Node
var archive: Node3D
var chest: Node3D
var clerk: MeshInstance3D
var lid: MeshInstance3D
var book: MeshInstance3D
var key: Node3D
var volume_rest: Transform3D
var desk: Marker3D
var entry_leaf: MeshInstance3D
var shape := -1
var stage := 0
var open_hinge := false
var compared := false
var working := ""
var reduced := false
var compare_start: Transform3D

static func project(owner: Node) -> void:
	var root := owner.game.zone_root as Node3D
	if owner.zone != "record_hall" or not is_instance_valid(root): return
	var state: Node = owner.game.story_state
	var saved: Variant = state.get_flag("novel_step_refusal_book", 0)
	var step := int(saved) if saved is int or saved is float else 0
	var hinge_receipt: Variant = state.get_flag("novel_hinge_open", false)
	var done: Variant = state.get_flag("novel_done_refusal_book", false)
	var read: bool = state.has_evidence("novel:duplicate_refusal") or step >= 5 or (done is bool and done)
	var opened: bool = (hinge_receipt is bool and hinge_receipt) or step >= 4 or read
	var known: bool = owner.turns.get("weekly_count", {}).get("index", -1) == 1 or state.has_evidence("novel:refusal_glimpse") or step >= 1 or opened or read
	var bench = root.get_node_or_null(SITE)
	if not known:
		if bench != null:
			bench.cancel_work()
			bench.hide()
			bench.set_process(false)
		return
	if bench == null:
		var room := root.find_child("RecordHallAuthoredArchive", true, false) as MeshInstance3D
		var packed := Table.keepsake("merrow_strongbox")
		if room == null or room.mesh == null or packed == null: return
		bench = new()
		bench.name = SITE
		bench.archive = room
		root.add_child(bench)
		bench.global_transform = room.global_transform * Transform3D(Basis(Vector3.UP, TURN), CASE_FOOT)
		bench._mount(packed)
	if not is_instance_valid(bench.book): return
	bench.layer = owner
	bench.show()
	bench._restore_from_receipts(step, opened, read)
	for id: String in [WEEKLY, KEY, HINGE, COMPARE]:
		var area := owner.stations.get(id) as Node3D
		if not is_instance_valid(area): continue
		var mark: Node3D = bench.desk if id == COMPARE else bench.chest.get_node_or_null("LidHinge/PryCorner" if id == HINGE else "ClerkLock/KeySocket")
		if mark != null: area.set_meta("interaction_anchor", area.to_local(mark.global_position))

static func weekly_chest(root: Node3D) -> Node3D:
	var bench = root.get_node_or_null(SITE)
	if bench == null or not bench.is_visible_in_tree() or bench.stage >= 3 or bench.open_hinge or bench.compared: return null
	return bench.chest

func _mount(packed: PackedScene) -> void:
	set_process(false)
	chest = packed.instantiate() as Node3D
	if chest == null: return
	add_child(chest)
	clerk = chest.get_node_or_null("ClerkLock") as MeshInstance3D
	lid = chest.get_node_or_null("LidHinge/Lid") as MeshInstance3D
	book = chest.get_node_or_null("WrappedVolume") as MeshInstance3D
	if clerk == null or lid == null or book == null:
		book = null
		hide()
		return
	shape = lid.find_blend_shape_by_name(&"PriedCorner")
	volume_rest = book.transform
	# The chest's original feet and through-bolts land on this timber. The
	# two uprights meet the underside of the actual table, inside its rim.
	for x: float in [-0.251, 0.251]:
		Table.box(self, Vector3(x, -0.030, 0.154), Vector3(0.067, 0.060, 0.704), Color("#604737"))
		Table.box(self, Vector3(x, 0.244, 0.405), Vector3(0.071, 0.548, 0.075), Color("#614738"))
	Table.box(self, Vector3(0, -0.030, -0.12), Vector3(0.556, 0.058, 0.072), Color("#72543d"))
	var tray_rest := Marker3D.new()
	tray_rest.name = "WeeklyTrayRest"
	chest.add_child(tray_rest)
	tray_rest.position = Vector3(-0.17, 0.044 - CASE_FOOT.y, -0.49)
	var socket := clerk.get_node_or_null("KeySocket") as Marker3D
	if socket != null:
		key = Node3D.new()
		key.name = "FlatClerksKey"
		socket.add_child(key)
		var bronze := Color("#927b55")
		Table.box(key, Vector3(0, 0, -0.034), Vector3(0.0026, 0.0075, 0.081), bronze)
		Table.box(key, Vector3(0, -0.004, -0.002), Vector3(0.0026, 0.008, 0.008), bronze)
		var bow := TorusMesh.new()
		bow.inner_radius = 0.016
		bow.outer_radius = 0.021
		bow.rings = 12
		bow.ring_segments = 5
		var ring := Table.part(key, bow, Vector3(0, 0, -0.087), bronze)
		ring.rotation.z = TURN
		ring.scale = Vector3(0.80, 0.48, 1.0)
	desk = Marker3D.new()
	desk.name = "DuplicateComparisonDesk"
	add_child(desk)
	var bottom := (book.mesh.get_aabb().position.y if book.mesh != null else 0.0)
	desk.global_transform = archive.global_transform * Transform3D(Basis(Vector3.UP, -0.12), DESK_TOP - Vector3.UP * bottom)

	# An opened leaf rests against the volume's spine on the reading table.
	# Its single line appears only after this comparison has actually landed.
	entry_leaf = Table.box(desk, Vector3(-0.134, 0.019, 0.0), Vector3(0.147, 0.002, 0.212), Color("#c4b391"))
	entry_leaf.name = "OpenedRefusalEntry"
	entry_leaf.rotation.z = 0.22
	var paper := preload("res://scripts/views/novel/cinematic_paper_props.gd")
	var ink := paper.inscribe(entry_leaf, "Would not\nassent.", Color("#483d2f")) as Label3D
	ink.font_size = 36
	ink.pixel_size = 0.00042
	ink.rotation.y = TURN
	ink.position.y = 0.002
	entry_leaf.hide()

func _restore_from_receipts(step: int, opened: bool, read: bool) -> void:
	var changed := stage != step or open_hinge != opened or compared != read
	stage = step
	open_hinge = opened
	compared = read
	if changed: working = ""
	if working.is_empty(): _settle()

func _settle() -> void:
	if not is_instance_valid(book) or not is_instance_valid(desk): return
	if is_instance_valid(key): key.hide()
	clerk.rotation.z = TURN if stage >= 3 or open_hinge or compared else 0.0
	_bend(1.0 if open_hinge or compared else 0.0)
	book.show()
	entry_leaf.visible = compared
	set_process(open_hinge and not compared)
	if compared:
		book.global_transform = desk.global_transform
	elif open_hinge:
		_carry()
	else:
		book.transform = volume_rest

static func begin(owner: Node, area: Node3D):
	if not owner.work_is_current(area): return null
	project(owner)
	var bench = owner.game.zone_root.get_node_or_null(SITE)
	if bench == null or not is_instance_valid(bench.book) or not is_instance_valid(bench.desk): return null
	var id := str(area.get("interaction_id"))
	if id == KEY and not is_instance_valid(bench.key): return null
	if id == HINGE and bench.shape < 0: return null
	if id == COMPARE and (not bench.open_hinge or bench.compared): return null
	bench.working = id
	var settings = owner.game.input_router.settings_manager
	bench.reduced = settings != null and bool(settings.settings.get("reduced_motion", false))
	if id == COMPARE:
		bench.set_process(false)
		bench.compare_start = bench.book.global_transform
		# A permissive Use radius can reach farther than Kael's arms. Start
		# with his volume at the table edge in that case.
		if not bench.book.visible or bench.compare_start.origin.distance_to(bench.desk.global_position) > 1.10:
			bench.compare_start = bench.desk.global_transform.translated_local(Vector3(0.074, 0.006, -0.030))
		bench.book.show()
	bench.advance(0.0)
	return bench

func advance(fraction: float) -> void:
	var p := clampf(fraction, 0.0, 1.0)
	match working:
		KEY:
			# Blade enters straight. The outer barrel follows the bow's turn;
			# the separate household plate and barrel remain completely fixed.
			var f := 0.58 if reduced else p
			var fit := smoothstep(0.03, 0.38, f)
			var withdraw := smoothstep(0.79, 1.0, f)
			key.visible = reduced or p < 0.995
			key.position.z = -0.095 * (1.0 - fit + withdraw)
			clerk.rotation.z = TURN * smoothstep(0.40, 0.73, f)
		HINGE:
			# Authored deformation lifts the rear left lip while the front lock
			# tongues and both barrel housings stay seated.
			_bend(0.67 if reduced else smoothstep(0.16, 0.90, p))
		COMPARE:
			var t := 1.0 if reduced else smoothstep(0.02, 0.59, p)
			var resting := desk.global_transform
			book.global_transform = compare_start.interpolate_with(resting, t)
			if not reduced: book.global_position.y += sin(PI * t) * 0.085

func _bend(fraction: float) -> void:
	if shape >= 0: lid.set_blend_shape_value(shape, fraction)

func _process(_delta: float) -> void:
	if working.is_empty(): _carry()

func _carry() -> void:
	# Keep the single mesh owned by its sector. A cached room cannot leave a
	# book parented to a player who has continued somewhere else.
	if not is_instance_valid(layer) or layer.is_queued_for_deletion() or not is_instance_valid(layer.game):
		book.hide()
		set_process(false)
		return
	var game: Node = layer.game
	var player: Node3D = game.player
	if not is_instance_valid(player) or game.zone_root != get_parent() or not is_visible_in_tree():
		book.hide()
		return
	var body := player.get("visual_root") as Node3D
	if body == null or not body.is_visible_in_tree() or bool(player.get("_camera_close_view")) or game.input_router.get_context() == "cinematic":
		book.hide()
		return
	var facing := body.global_basis.orthonormalized()
	var grip := player.global_position + facing * Vector3(-0.17, 0.91, 0.16)
	book.global_transform = Transform3D(facing * Basis(Vector3.FORWARD, 0.11) * Basis(Vector3.RIGHT, TURN), grip)
	book.show()

func cancel_work() -> void:
	working = ""
	_settle()
