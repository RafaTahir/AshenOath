extends RefCounted

## The site is a projection of the saved work. Picking an object up never
## places it here. Legacy completions may have no surviving choice.
const Craft = preload("res://scripts/prop_craft_geometry.gd")
const Records = preload("res://scripts/campaign_record_presentation.gd")
const ARCHIVE := "saga_var_q05"
const OAK := Color(0.27, 0.17, 0.09)
const ASH := Color(0.42, 0.33, 0.21)

static func build(game: Variant, site: Node3D, id: String, outcome: String) -> void:
	if id == ARCHIVE:
		_archive(game, site, outcome)
	else:
		_stones(game, site, outcome)

static func _board(game: Variant, parent: Node3D, tag: String, at: Vector3, size: Vector3, tint: Color = OAK) -> void:
	var board := MeshInstance3D.new()
	board.name = tag
	board.position = at
	board.mesh = Craft.box(size)
	board.material_override = Craft.material(tint, "timber", game._mat(tint))
	parent.add_child(board)

static func _paper(parent: Node3D, tag: String, at: Vector3, upright: bool = false) -> void:
	var copy := Records.make_visual("register_mira") as Node3D
	if copy == null: return
	copy.name = tag
	copy.position = at
	if upright: copy.rotation.x = PI / 2.0
	parent.add_child(copy)

static func _archive(game: Variant, site: Node3D, outcome: String) -> void:
	_board(game, site, "Left", Vector3(-0.48,0.4,0), Vector3(0.065,0.8,0.4))
	_board(game, site, "Right", Vector3(0.48,0.4,0), Vector3(0.065,0.8,0.4))
	var desk := Node3D.new()
	desk.name = "Desk"
	site.add_child(desk)
	_board(game, desk, "Top", Vector3(0,0.82,0), Vector3(1.1,0.06,0.5))
	var copies := Node3D.new()
	copies.name = "Copies"
	desk.add_child(copies)
	if outcome == "public_panel":
		_board(game, desk, "Panel", Vector3(0,1.22,-0.22), Vector3(1.04,0.78,0.05), ASH)
		for i in range(3):
			_paper(copies, "Folio" + str(i), Vector3((i-1)*0.32,1.24,-0.17), true)
	elif outcome == "quiet_repository":
		_board(game, desk, "Shelf", Vector3(0,0.35,0), Vector3(0.9,0.045,0.4))
		_board(game, desk, "Back", Vector3(0,0.58,-0.19), Vector3(0.9,0.42,0.04))
		_board(game, copies, "Shutter", Vector3(0,0.58,0.19), Vector3(0.9,0.42,0.04), ASH)
		_board(game, copies, "Pull", Vector3(0,0.70,0.23), Vector3(0.17,0.04,0.05))
	else:
		_paper(copies, "Unattributed", Vector3(0,0.87,-0.07))
	var tray := Node3D.new()
	tray.name = "Replies"
	desk.add_child(tray)
	_board(game, tray, "Base", Vector3(0.22,0.87,0.04), Vector3(0.49,0.035,0.34), ASH)
	for x: float in [-0.01, 0.45]:
		_board(game, tray, "LeftRim" if x < 0 else "RightRim", Vector3(x,0.91,0.04), Vector3(0.025,0.065,0.34))
	_paper(tray, "Invitation", Vector3(-0.25,0.87,0.04))

static func _stones(game: Variant, site: Node3D, outcome: String) -> void:
	var walk := outcome == "named_walk"
	for i in range(4):
		var marker := game._make_role_visual("forest_rock", "environment", Vector3(0.14,0.22,0.10)) as Node3D
		if marker == null: continue
		marker.name = "Marker" + str(i)
		if walk:
			marker.position = Vector3((i-1.5)*0.52,0,0.16 if i in [0,3] else 0.0)
		else:
			marker.position = Vector3(-0.26 if i % 2 == 0 else 0.26,0,-0.22 if i < 2 else 0.22)
		site.add_child(marker)
		if walk and i < 3:
			_paper(site, "Source" + str(i), marker.position + Vector3(0,0.04,0.22))
	if outcome == "quiet_place":
		var chest := Node3D.new()
		chest.name = "ClosedCopies"
		site.add_child(chest)
		_board(game, chest, "Box", Vector3(0,0.10,-0.64), Vector3(0.54,0.20,0.32))
		_board(game, chest, "Lid", Vector3(0,0.22,-0.64), Vector3(0.56,0.04,0.34), ASH)

static func sync(site: Node3D, id: String, progress: Callable) -> void:
	if id == ARCHIVE:
		var supports := roundi(float(progress.call("prepare_place")) * 3.0)
		var replies := roundi(float(progress.call("leave_response_space")) * 2.0)
		site.get_node("Left").visible = supports >= 2
		site.get_node("Right").visible = supports >= 3
		site.get_node("Desk").visible = supports >= 3
		site.get_node("Desk/Copies").visible = progress.call("place_accounts") >= 1.0
		site.get_node("Desk/Replies").visible = replies >= 1
		var invitation := site.get_node_or_null("Desk/Replies/Invitation") as Node3D
		if invitation != null: invitation.visible = replies >= 2
		return
	var carried_parts := roundi(float(progress.call("set_stones")) * 6.0)
	var delivered := floori(carried_parts / 2.0)
	for i in range(4):
		var stone := site.get_node_or_null("Marker" + str(i)) as Node3D
		var source := site.get_node_or_null("Source" + str(i)) as Node3D
		if stone != null: stone.visible = i < delivered if i < 3 else progress.call("leave_space") >= 1.0
		if source != null: source.visible = i < delivered
	var copies := site.get_node_or_null("ClosedCopies") as Node3D
	if copies != null: copies.visible = delivered == 3
