extends "res://scripts/builders/novel/community_work_geometry.gd"

const WEATHERED := Color(0.38, 0.30, 0.21)
const BOARD := Color(0.54, 0.43, 0.28)
const PAPER := Color(0.78, 0.73, 0.56)
const LEATHER := Color(0.27, 0.16, 0.09)
const INK := Color(0.095, 0.078, 0.06)
const BEAM_ACROSS := Vector3(-0.60, 0.71, 0)
const BEAM_ASIDE := Vector3(-0.45, 0.14, -1.28)
const BOARD_DOWN := Vector3(0.24, 0.07, -1.02)
const BOARD_UP := Vector3(-0.56, 1.03, -0.91)
const TRAY_SET := Vector3(0, 0.706, -0.85)
const BOOK_ON_TRAY := Vector3(0.012, 0.023, 0.015)

static func build(game: Object, assembly: Node3D) -> void:
	var lane := _at(assembly, "Lane")
	var supply := _at(assembly, "Supply")
	# Both footpoints are at the reserved, walkable sector positions. The beam
	# stands across the road just before the lane footpoint; the table is behind its own.
	_at(lane, "LaneApproach")
	_at(supply, "TrayApproach")
	_at(lane, "BeamWork", Vector3(-0.60, 0, 0.14))
	_at(lane, "BoardWork", Vector3(-0.56, 0, -0.47))
	for z: float in [-0.97, 0.97]:
		var post_height := 1.24 if z < 0 else 0.77
		_box(game, lane, Vector3(-0.60, post_height * 0.5, z), Vector3(0.12, post_height, 0.12), WEATHERED)
		_box(game, lane, Vector3(-0.60, 0.63, z), Vector3(0.18, 0.06, 0.18), IRON)
	var beam := _at(lane, "RetiredTollBeam")
	_box(game, beam, Vector3.ZERO, Vector3(2.08, 0.095, 0.09), WOOD)
	for x: float in [-0.77, 0.77]:
		_box(game, beam, Vector3(x, 0, 0), Vector3(0.045, 0.104, 0.101), IRON)
	for x: float in [-1.12, 0.22]:
		_box(game, lane, Vector3(x, 0.045, -1.28), Vector3(0.16, 0.09, 0.25), WEATHERED)
	var board := _at(lane, "OpenPassageBoard")
	_box(game, board, Vector3.ZERO, Vector3(0.83, 0.22, 0.045), BOARD)
	var heading := _letter(board, "Heading", Vector3(0, 0.038, 0.025), "OPEN PASSAGE", 0.00225)
	heading.outline_size = 0
	_letter(board, "RepairPlan", Vector3(0, -0.046, 0.025), "", 0.00122)
	_build_tray(game, supply)

static func _build_tray(game: Object, supply: Node3D) -> void:
	var table := _at(supply, "RepairTable", Vector3(0, 0, -0.85))
	for x: float in [-0.43, 0.43]:
		_box(game, table, Vector3(x, 0.32, 0), Vector3(0.09, 0.64, 0.38), WOOD)
	_box(game, table, Vector3(0, 0.24, 0), Vector3(0.86, 0.06, 0.06), WOOD)
	_box(game, table, Vector3(0, 0.66, 0), Vector3(1.10, 0.06, 0.60), WEATHERED)
	var tray := _at(supply, "SupplyTray")
	_box(game, tray, Vector3.ZERO, Vector3(0.82, 0.032, 0.43), BOARD)
	for z: float in [-0.21, 0.21]:
		_box(game, tray, Vector3(0, 0.038, z), Vector3(0.83, 0.045, 0.022), WOOD)
	for x: float in [-0.405, 0.405]:
		_box(game, tray, Vector3(x, 0.038, 0), Vector3(0.02, 0.045, 0.40), WOOD)
	for index in range(2):
		_box(game, tray, Vector3(0.275, 0.031 + 0.024 * index, -0.016), Vector3(0.085, 0.024, 0.25), WEATHERED).rotation.y = 0.04 * index
	var book := _at(supply, "MaintenanceLedger")
	_box(game, book, Vector3.ZERO, Vector3(0.226, 0.012, 0.295), LEATHER)
	_box(game, book, Vector3(0, 0.016, 0), Vector3(0.216, 0.02, 0.285), PAPER)
	var hinge := _at(book, "FrontCover", Vector3(-0.113, 0.034, 0))
	_box(game, hinge, Vector3(0.113, 0, 0), Vector3(0.226, 0.012, 0.295), LEATHER)
	_box(game, hinge, Vector3(0.025, 0.007, 0), Vector3(0.012, 0.002, 0.28), WOOD)
	var entry := _at(book, "MaintenanceEntry", Vector3(0, 0.027, -0.032))
	var note := _letter(entry, "Notation", Vector3.ZERO, "1 broken plank", 0.00057)
	note.rotation.x = -PI * 0.5
	# A carpenter's sketch beside the one entry. Both strokes meet at the break.
	var left := _box(game, entry, Vector3(-0.034, 0.0005, 0.053), Vector3(0.064, 0.001, 0.011), INK)
	left.rotation.y = -0.07
	var right := _box(game, entry, Vector3(0.032, 0.0005, 0.060), Vector3(0.060, 0.001, 0.011), INK)
	right.rotation.y = -0.18
	entry.hide()

static func sync(assembly: Node3D, work: float, outcome: String, tray_set: bool, handed_over: bool) -> void:
	move_part(assembly, 0, clampf(work * 2.0, 0.0, 1.0))
	move_part(assembly, 1, clampf(work * 2.0 - 1.0, 0.0, 1.0))
	var plan := assembly.get_node("Lane/OpenPassageBoard/RepairPlan") as Label3D
	match outcome:
		"shared_rota": plan.text = "Voluntary repair rota"
		"open_keeper": plan.text = "Keeper · open records"
		_: plan.text = ""
	var tray := assembly.get_node("Supply/SupplyTray") as Node3D
	tray.position = TRAY_SET if tray_set or handed_over else TRAY_SET + Vector3(0.056, 0, -0.028)
	tray.rotation.y = 0.0 if tray_set or handed_over else -0.13
	var book := assembly.get_node("Supply/MaintenanceLedger") as Node3D
	book.transform = tray.transform.translated_local(BOOK_ON_TRAY)
	var hinge := book.get_node("FrontCover") as Node3D
	hinge.position.y = 0.013 if handed_over else 0.034
	hinge.rotation.z = PI if handed_over else 0.0
	(book.get_node("MaintenanceEntry") as Node3D).visible = handed_over

static func move_part(assembly: Node3D, part: int, fraction: float) -> void:
	if part == 0:
		var beam := assembly.get_node("Lane/RetiredTollBeam") as Node3D
		beam.position = BEAM_ACROSS.lerp(BEAM_ASIDE, fraction) + Vector3.UP * (0.22 * sin(PI * fraction))
		beam.rotation.y = lerpf(PI * 0.5, 0.0, fraction)
	elif part == 1:
		var board := assembly.get_node("Lane/OpenPassageBoard") as Node3D
		board.position = BOARD_DOWN.lerp(BOARD_UP, fraction) + Vector3.UP * (0.10 * sin(PI * fraction))
		board.rotation.x = lerpf(PI * 0.5, 0.0, fraction)
		(board.get_node("Heading") as Label3D).visible = fraction > 0.5
		(board.get_node("RepairPlan") as Label3D).visible = fraction > 0.5

static func _at(parent: Node3D, node_name: String, position: Vector3 = Vector3.ZERO) -> Marker3D:
	var marker := Marker3D.new()
	marker.name = node_name
	marker.position = position
	parent.add_child(marker)
	return marker

static func _letter(parent: Node3D, node_name: String, position: Vector3, words: String, size: float) -> Label3D:
	var label := Label3D.new()
	label.name = node_name
	label.position = position
	label.pixel_size = size
	label.font_size = 40
	label.outline_size = 0
	label.modulate = INK
	label.double_sided = false
	label.text = words
	parent.add_child(label)
	return label
