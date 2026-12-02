extends RefCounted

const Board = preload("res://scripts/models/woodland_name_board.gd")
const Timber = preload("res://scripts/builders/novel/tabletop.gd")
const Cloth = preload("res://scripts/held_prop_geometry.gd")
const Finish = preload("res://scripts/prop_craft_geometry.gd")
const Director = preload("res://scripts/views/novel/cinematic_direction.gd")
const OAK := Color("#806345")
const CUT := Color("#503f30")
const LINEN := Color("#b4a88b")

static func project(zone: Node3D, state) -> Node3D:
	var station := zone.get_node_or_null("root_testimony") as Node3D
	if station == null: return null
	var form := Board.condition(state)
	var board := zone.get_node_or_null("NameBoardAtRoots") as Node3D
	if board != null and board.get_meta("condition", "") == form: return board
	if board != null:
		zone.remove_child(board)
		board.queue_free()
	board = Node3D.new()
	board.name = "NameBoardAtRoots"
	board.set_meta("condition", form)
	zone.add_child(board)
	board.position = station.position + Vector3(0, 0.052, -0.24)
	board.rotation.y = -0.28
	var kept := form in ["whole", "fragments"]
	var split := form in ["broken", "fragments"]
	if kept:
		var linen := MeshInstance3D.new()
		linen.mesh = Cloth.cloth()
		linen.material_override = Finish.material(LINEN, "cloth")
		linen.scale = Vector3(4.7, 2.9, 0.8)
		linen.rotation.x = -PI * 0.5
		board.add_child(linen)
	var left := Node3D.new()
	var right := Node3D.new()
	board.add_child(left)
	board.add_child(right)
	left.name = "LeftEnd"
	right.name = "RightEnd"
	if split:
		left.position = Vector3(-0.038, 0, -0.022)
		right.position = Vector3(0.056, 0.005, 0.038)
		right.rotation.y = -0.14 if kept else -0.30
	var left_marks: Array[Transform3D] = []
	var right_marks: Array[Transform3D] = []
	var seams := [-0.026, 0.056, -0.009]
	for row in range(3):
		var z := float(row - 1) * 0.098
		var cut: float = seams[row]
		var shade := OAK.lightened(0.025 * row)
		Timber.box(left, Vector3((-0.34 + cut) * 0.5, 0.032, z), Vector3(0.34 + cut, 0.046, 0.096), shade)
		Timber.box(right, Vector3((0.34 + cut) * 0.5, 0.032, z), Vector3(0.34 - cut, 0.046, 0.096), shade)
		# Clusters of worn incisions stay on the timber that bears them.
		for index in range(8):
			var x := -0.283 + 0.080 * index
			var marks := left_marks if x < cut else right_marks
			var angle := 0.16 if index % 3 == 0 else -0.07
			marks.append(_cut(Vector3(x, 0.055, z), Vector3(0.030 + 0.005 * ((row + index) % 3), 0.002, 0.005), angle))
			marks.append(_cut(Vector3(x - 0.008, 0.0555, z - 0.006), Vector3(0.004, 0.002, 0.018), -0.25))
	_inscribe(left, left_marks)
	_inscribe(right, right_marks)
	var focus := Marker3D.new()
	focus.name = "Inscription"
	left.add_child(focus)
	focus.position = Vector3(-0.05, 0.058, 0)
	return board

static func _cut(at: Vector3, extent: Vector3, yaw: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(extent), at)

static func _inscribe(wood: Node3D, marks: Array[Transform3D]) -> void:
	var cuts := MultiMesh.new()
	cuts.transform_format = MultiMesh.TRANSFORM_3D
	cuts.mesh = BoxMesh.new()
	cuts.instance_count = marks.size()
	for index in marks.size():
		cuts.set_instance_transform(index, marks[index])
	var letters := MultiMeshInstance3D.new()
	letters.name = "WornInscription"
	letters.multimesh = cuts
	letters.material_override = Finish.material(CUT, "timber")
	letters.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wood.add_child(letters)

static func present(owner: Node) -> bool:
	var host: Node = owner.host
	var game: Node = host.coordinator if host is ZoneConstructionApi else host
	if not is_instance_valid(game) or not is_instance_valid(game.zone_root) or str(game.current_zone_id) != "deep_wood" or owner.get_parent() != game.zone_root: return false
	var form := Board.condition(game.story_state)
	if form not in ["whole", "fragments"]: return false
	var board := project(game.zone_root, game.story_state)
	if not is_instance_valid(board) or not board.is_visible_in_tree() or not is_instance_valid(game.player) or board.global_position.distance_squared_to(game.player.global_position) > 20.25: return false
	var focus := board.get_node_or_null("LeftEnd/Inscription") as Node3D
	if focus == null: return false
	var whole := form == "whole"
	var caption := "One length of oak lies in the dry cloth. The rows can still be read from one end to the other." if whole else "The dry cloth keeps the pieces together. Several names survive. At the split, the cuts in the oak run out."
	var shot := {"subject":"site", "framing":"insert", "target_height":0.0, "distance":0.91,
		"axis":Vector3(0.20 if whole else -0.27, 0, 1), "seconds":4.4, "caption":caption}
	return Director.look_at_landmark(board, game, "deep_wood_name_board_" + form, focus, shot, "The name-board in the roots")
