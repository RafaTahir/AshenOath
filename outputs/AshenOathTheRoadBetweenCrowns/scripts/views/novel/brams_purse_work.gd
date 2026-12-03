extends RefCounted

const STATION := "novel_brush_and_button_0"
const PURSE := "res://assets/narrative_props/wychwood/brams_little_purse.tscn"
const LEDGER = preload("res://scripts/views/novel/brams_freight_book.gd")
const SIGHTLINES := ^"WychwoodAuthoredPresentation/WychwoodClueSightlines"
const TABLE := ^"AnwenCareTable"
const COVER := ^"BramsShirtPurse"
const RETURNED := ^"BramsReturnedThings"
const BESIDE_LEDGER := Vector3(.70,.003,-.31)

var purse: Node3D
var body_at_cart: MeshInstance3D
var original: Transform3D
var table_pose: Transform3D
var reduced := false

static func roadside(zone: Node3D) -> MeshInstance3D:
	var route := zone.get_node_or_null(SIGHTLINES)
	if route == null: return null
	for anchor: Node in route.get_children():
		var body := anchor.get_node_or_null("WychwoodInvestigationEvidence") as MeshInstance3D
		if body != null and body.mesh != null and body.mesh.has_meta("purse_opening"): return body
	return null

static func near_bram(zone: Node3D) -> Vector2:
	var body := roadside(zone)
	if body == null: return Vector2(-.2,8.7)
	var ground := zone.to_local(body.to_global(BESIDE_LEDGER))
	return Vector2(ground.x, ground.z)

static func _make_purse() -> Node3D:
	if not ResourceLoader.exists(PURSE, "PackedScene"): return null
	var scene := load(PURSE) as PackedScene
	return scene.instantiate() as Node3D if scene != null else null

static func dress_body(body: MeshInstance3D, state: Node) -> Node3D:
	if body == null or body.mesh == null or not body.mesh.has_meta("purse_opening"): return null
	var item := body.get_node_or_null(COVER) as Node3D
	var carried: bool = int(state.get_flag("novel_step_brush_and_button",0)) > 0 or state.has_evidence("novel:cart_purse")
	if state.get_flag("novel_edition",0) != 1 or carried:
		if is_instance_valid(item): item.hide()
		return null
	if item == null:
		item = _make_purse()
		if item == null: return null
		item.name = COVER.get_name(0)
		body.add_child(item)
		# The opening follows the left shirt panel in the original death
		# pose. Only the mouth and its cord emerge through the turned edge.
		var opening: Transform3D = body.mesh.get_meta("purse_opening")
		item.transform = opening * Transform3D(Basis(Vector3.RIGHT,.75), Vector3(0,-.050,-.039))
		item.set_open(0.)
	item.show()
	return item

static func begin(layer: Node, site: Node3D):
	if site.get("interaction_id") != STATION: return null
	var body := roadside(layer.game.zone_root)
	var item := dress_body(body,layer.game.story_state)
	if item == null or not item.is_visible_in_tree(): return null
	var work := new()
	work.purse = item
	work.original = item.transform
	work.table_pose = Transform3D(Basis(Vector3.UP,-.25),BESIDE_LEDGER)
	var settings: Node = layer.game.input_router.settings_manager
	work.reduced = settings != null and bool(settings.settings.get("reduced_motion",false))
	return work

func advance(fraction: float) -> void:
	if reduced or not is_instance_valid(purse): return
	var lift := smoothstep(.03,.71,fraction)
	purse.transform = original.interpolate_with(table_pose,lift)
	purse.position += Vector3.UP*.13*sin(PI*lift)
	purse.set_open(smoothstep(.59,1.,fraction))

func cancel_work() -> void:
	if is_instance_valid(purse):
		purse.transform = original
		purse.set_open(0.)

static func passage(state: Node) -> Dictionary:
	if state.get_flag("novel_edition",0) != 1 or int(state.get_flag("novel_step_brush_and_button",0)) != 1: return {}
	return {"shots":[{"site_arrangement":new(), "subject":"node:BramsFourKeepsakes", "framing":"insert",
		"include_player":false,"target_height":0.,"elevation_degrees":57.,"distance":.34,"seconds":3.65,
		"caption":"Three coins and a button. Bram kept all four in the same little purse."}]}

func bind_site(host: Node, area: Node3D, shot: Dictionary) -> bool:
	if host.current_zone_id != "wychwood" or area.get("interaction_id") != STATION: return false
	body_at_cart = roadside(host.zone_root)
	if body_at_cart == null or not body_at_cart.is_visible_in_tree(): return false
	purse = _make_purse()
	if purse == null: return false
	shot.axis = (body_at_cart.global_basis * Vector3(.91,0,.44)).normalized()
	var old := body_at_cart.get_node_or_null(COVER) as Node3D
	if old != null: old.hide()
	return true

func dress(stage: Node3D) -> void:
	stage.add_child(purse)
	purse.global_transform = body_at_cart.global_transform * Transform3D(Basis(Vector3.UP,-.25),BESIDE_LEDGER)
	purse.set_open(1.)
	var center := purse.get_node("ThreeCoinsAndButton") as Marker3D
	var focus := Marker3D.new()
	focus.name = "BramsFourKeepsakes"
	stage.add_child(focus)
	focus.global_position = center.global_position

static func shrine_table(game: Node) -> Node3D:
	if game.current_zone_id != "greyfen": return null
	var table := game.zone_root.get_node_or_null(TABLE) as Node3D
	if table == null: return null
	var display := table.get_node_or_null(RETURNED) as Node3D
	var found: bool = int(game.story_state.get_flag("novel_step_brush_and_button",0)) > 0 or game.story_state.has_evidence("novel:cart_purse")
	var reported: bool = game.quests.is_completed("main_road_of_crows") or game.quests.is_objective_done("main_road_of_crows","return_village")
	if not found or not reported or game.story_state.get_flag("final_choice_completed",false):
		if display != null: display.hide()
		return null
	if display != null:
		display.show()
		return display
	var item := _make_purse()
	if item == null: return null
	display = Node3D.new()
	display.name = RETURNED.get_name(0)
	table.add_child(display)
	display.position = Vector3(-.18,1.016,-.042)
	var book := Node3D.new()
	book.name = "BramFreightLedger"
	book.rotation.y = -.21
	book.scale = Vector3.ONE*.40
	display.add_child(book)
	var corner := LEDGER.lay(book)
	var page := Marker3D.new()
	page.name = "LedgerLeaf"
	display.add_child(page)
	page.global_transform = corner.global_transform.orthonormalized()
	item.name = "Purse"
	display.add_child(item)
	item.position = Vector3(.22,0.,.06)
	item.rotation.y = .32
	item.set_open(1.)
	preload("res://scripts/views/novel/brams_purse_at_the_shrine.gd").install(game, display)
	return display
