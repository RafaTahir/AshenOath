extends RefCounted

const Props = preload("res://scripts/builders/novel/tabletop.gd")
const Paper = preload("res://scripts/views/novel/cinematic_paper_props.gd")
const STATION := "novel_coast_money_0"
const SITE := ^"MiraLocumRoster"
const POSITION := Vector3(-4.2, 0, 6.1)

static func project(layer: Node) -> void:
	var state: Node = layer.game.story_state
	var placed := int(state.get_flag("novel_step_coast_money", 0)) >= 1
	var open: bool = layer.turns.get("coast_money", {}).get("index", -1) == 0
	var desk := layer.get_node_or_null(SITE) as Node3D
	if not open and not placed:
		if desk != null: desk.hide()
		return
	if desk == null:
		desk = Node3D.new()
		desk.name = &"MiraLocumRoster"
		layer.add_child(desk)
		desk.global_position = layer.game.zone_root.to_global(POSITION + Vector3(-0.30, 0, 0.24))
		_build(desk)
	desk.show()
	desk.get_node(^"Roster").visible = placed

static func _build(desk: Node3D) -> void:
	Props.box(desk, Vector3(0, 0.35, 0), Vector3(0.84, 0.068, 0.46), Props.WOOD)
	for x: float in [-0.33, 0.33]:
		Props.box(desk, Vector3(x, 0.16, 0), Vector3(0.057, 0.32, 0.36), Props.WOOD.darkened(0.12))
	var chest := Vector3(0.18, 0.48, -0.016)
	Props.box(desk, chest, Vector3(0.35, 0.19, 0.29), Color("#866044"))
	Props.box(desk, chest + Vector3.UP * 0.102, Vector3(0.36, 0.027, 0.30), Color("#996e4d"))
	Props.box(desk, chest + Vector3(0, 0.056, 0.151), Vector3(0.06, 0.065, 0.009), Props.IRON)
	var sheet := Props.box(desk, Vector3(-0.185, 0.387, 0.022), Vector3(0.24, 0.004, 0.18), Props.PAPER.lightened(0.10))
	sheet.name = "Roster"
	sheet.rotation.y = 0.09
	var heading := Paper.inscribe(sheet, "Herb beds\nSick calls", Paper.IRON_GALL)
	heading.font_size = 37
	heading.pixel_size = 0.0005
	heading.position = Vector3(0, 0.003, -0.039)
	for row: int in 3:
		var ink := Props.box(sheet, Vector3(-0.017, 0.0025, 0.015 + row * 0.019), Vector3(0.098 + row * 0.009, 0.0006, 0.0025), Paper.IRON_GALL)
		ink.rotation.y = 0.018 * (row - 1)

static func passage() -> Dictionary:
	return {"shots":[{"site_arrangement":Reading.new(), "subject":"node:LocumRosterClose",
		"framing":"insert", "include_player":false, "elevation_degrees":57.0, "seconds":4.2,
		"caption":"Three people cover the herb beds and sick calls. Mira paid for the coast out of her own work."}]}

class Reading extends RefCounted:
	var desk: Node3D

	func bind_site(game: Node, site: Node3D, shot: Dictionary) -> bool:
		if game.current_zone_id != "hearthward" or site.get("interaction_id") != "novel_coast_money_0": return false
		desk = game.zone_root.get_node_or_null("StoryActivities/NovelScenes/MiraLocumRoster") as Node3D
		if desk == null or not desk.get_node(^"Roster").is_visible_in_tree(): return false
		var size := game.get_viewport().get_visible_rect().size
		var aspect := maxf(0.1, size.x / maxf(1.0, size.y))
		var half_width := tan(deg_to_rad(18.5)) * aspect * clampf(1.0 / aspect, 1.0, 1.7)
		shot.distance = maxf(0.8, 0.34 / half_width)
		shot.axis = desk.global_basis * Vector3(-0.08, 0, 1.0)
		return true

	func dress(stage: Node3D) -> void:
		var aim := Marker3D.new()
		aim.name = "LocumRosterClose"
		stage.add_child(aim)
		aim.global_position = desk.to_global(Vector3(-0.036, 0.45, 0.025))
		desk.tree_exiting.connect(Callable(stage.get_parent(), "skip"), CONNECT_DEFERRED | CONNECT_ONE_SHOT)
