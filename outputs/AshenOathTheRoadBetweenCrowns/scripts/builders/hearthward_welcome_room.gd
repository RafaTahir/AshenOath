extends RefCounted

const Rules = preload("res://scripts/community_campaign.gd")
const Craft = preload("res://scripts/prop_craft_geometry.gd")
const Held = preload("res://scripts/held_prop_geometry.gd")
const QUEST := "main_house_many_names"
const PUBLIC_LEAF := "PublicAccount/OpenPage"
const BUNKS := "refuge_bunks"
const OPEN_BED := "refuge_places"
const LINEN := Color("#b4ad98")
const WEAVE := Color("#938b78")
const PAPER := Color("#c2b28e")

static func welcomed(state) -> bool:
	return state != null and Rules.enabled(state) and Rules._true(state, "community_aftermath:" + QUEST)

static func custody(state) -> String:
	if state == null or not Rules.enabled(state): return ""
	var recorded: Variant = state.get_flag("community_records", "")
	return str(recorded) if recorded is String and recorded in ["distributed", "protected"] else ""

static func project_bedding(work: Node3D, state) -> void:
	var ready := Rules._true(state, "community_refuge_ready") or welcomed(state)
	for id: String in [BUNKS, OPEN_BED]:
		var mattress := work.get_node_or_null(NodePath(id + "/WorkingPart")) as MeshInstance3D
		if mattress == null: continue
		var prepared := ready or Rules._true(state, "community_work:" + id)
		var fold := mattress.get_node_or_null("FootBlanket") as Node3D
		if prepared:
			# A recorded welcome also entails the prepared platform in older saves.
			mattress.rotation = Vector3.ZERO
			if fold == null: fold = _blanket(mattress)
		if fold != null: fold.visible = prepared

static func _blanket(mattress: MeshInstance3D) -> Node3D:
	var blanket := _group(mattress, "FootBlanket", Vector3(0, mattress.get_aabb().end.y, 0.59))
	_part(blanket, "FoldedBlanket", Craft.box(Vector3(1.04, 0.053, 0.34)), Vector3.UP * 0.027, LINEN)
	var flap := _part(blanket, "TurnedEdge", Held.cloth(), Vector3(0.065, 0.062, -0.038), LINEN.lightened(0.08))
	flap.rotation.x = -PI * 0.5
	flap.rotation.y = 0.045
	flap.scale = Vector3(4.32, 1.48, 0.50)
	_part(blanket, "WovenHem", Craft.box(Vector3(0.98, 0.008, 0.014)), Vector3(0, 0.051, 0.147), WEAVE)
	return blanket

static func dress_public_table(table: Node3D, choice: String) -> void:
	if choice not in ["distributed", "protected"]: return
	# This is the public welcome table. Neither custody arrangement places
	# someone's private statement here to be inspected or signed.
	if choice == "distributed":
		_folio(table, "PublicAccount", Vector3(0.00, 0.842, 0.105), 0.02, false)
		_folio(table, "LeftCopy", Vector3(-0.445, 0.842, -0.060), 0.08, false)
		_folio(table, "RightCopy", Vector3(0.455, 0.842, -0.046), -0.10, false)
	else:
		_folio(table, "PublicAccount", Vector3(0, 0.842, 0.085), -0.09, true)

static func _folio(table: Node3D, id: String, at: Vector3, turn: float, summary: bool) -> void:
	var book := _group(table, id, at)
	book.rotation.y = turn
	var width := 0.318 if summary else 0.368
	_part(book, "Cover", Craft.box(Vector3(width + 0.016, 0.018, 0.260)), Vector3.UP * 0.009, Color("#775c42"), "timber")
	var page := _part(book, "OpenPage", Craft.box(Vector3(width, 0.014, 0.246)), Vector3.UP * 0.022, PAPER)
	var strokes := 2 if summary else 3
	for i in strokes:
		_part(page, "Line%d" % i, Craft.box(Vector3(0.12 if i < 2 else 0.075, 0.0015, 0.003)),
			Vector3(-width * 0.22, 0.008, -0.058 + i * 0.032), Color("#746959"))
	if not summary:
		_part(page, "Gutter", Craft.box(Vector3(0.004, 0.002, 0.231)), Vector3.UP * 0.0078, Color("#a5977b"))

static func bedding_subject(zone_root: Node3D, state, id: String) -> MeshInstance3D:
	if not welcomed(state) or id not in [BUNKS, OPEN_BED]: return null
	return _visible_part(zone_root, "CommunityWork/" + id + "/WorkingPart/FootBlanket/TurnedEdge")

static func public_subject(zone_root: Node3D, state) -> MeshInstance3D:
	var choice := custody(state)
	if not welcomed(state) or choice.is_empty(): return null
	return _visible_part(zone_root, "CommunityWork/Arrangement_" + choice + "/" + PUBLIC_LEAF)

static func _visible_part(root: Node3D, path: String) -> MeshInstance3D:
	if not is_instance_valid(root): return null
	var part := root.get_node_or_null(NodePath(path)) as MeshInstance3D
	return part if is_instance_valid(part) and part.mesh != null and part.is_inside_tree() and part.is_visible_in_tree() and not part.is_queued_for_deletion() else null

static func _group(parent: Node3D, id: String, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = id
	node.position = at
	parent.add_child(node)
	return node

static func _part(parent: Node3D, id: String, shape: Mesh, at: Vector3, color: Color, finish: String = "cloth") -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = id
	part.mesh = shape
	part.position = at
	part.material_override = Craft.material(color, finish)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part
