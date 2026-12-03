extends RefCounted

const PALLET := "res://assets/narrative_props/greyfen/pell_kitchen_pallet.scn"
const BILL := "res://assets/narrative_props/greyfen/pell_feed_bill.tscn"
const HOUSE := ^"DressedVillageHouse_ShrineFrame"
const FOCUS := ^"PellDrawingAtThePallet"
const EYE := ^"PellKitchenEye"
const Table = preload("res://scripts/builders/novel/tabletop.gd")

var kitchen: Node3D
var father: Node3D
var bedding: PackedScene
var drawing: PackedScene
var aim: Marker3D
var eye: Marker3D
var still := false
var portrait := false

static func passage(state: Node) -> Dictionary:
	if state.get_flag("novel_edition",0) != 1 or state.get_flag("novel_done_pell_drawing",false): return {}
	if int(state.get_flag("novel_step_pell_drawing",0)) != 0: return {}
	return {"shots":[{"site_arrangement":new(), "subject":"part:" + str(FOCUS), "interior_eye":EYE,
		"framing":"insert", "include_player":false, "target_height":0.0, "seconds":4.8,
		"caption":"Propped on the kitchen pillows, Pell holds the drawing out of reach. Her blanket slips from one shoulder."}]}

func bind_site(game: Node, site: Node3D, _shot: Dictionary) -> bool:
	if game.current_zone_id != "greyfen" or site.get("interaction_id") != "farmer_toma" or not site.is_visible_in_tree(): return false
	if site.has_node(FOCUS) or site.has_node(EYE): return false
	kitchen = game.zone_root.get_node_or_null(HOUSE) as Node3D
	if kitchen == null: return false
	var house := kitchen.get_node_or_null("AuthoredHouse") as MeshInstance3D
	if house == null or house.mesh == null or not house.is_visible_in_tree(): return false
	if not ResourceLoader.exists(PALLET,"PackedScene") or not ResourceLoader.exists(BILL,"PackedScene"): return false
	bedding = load(PALLET) as PackedScene
	drawing = load(BILL) as PackedScene
	if bedding == null or drawing == null: return false
	father = site
	var settings: Node = game.input_router.settings_manager
	still = settings != null and bool(settings.settings.get("reduced_motion",false))
	var screen: Vector2 = game.get_viewport().get_visible_rect().size
	portrait = screen.x < screen.y
	return true

func _kitchen_interior(stage: Node3D) -> Node3D:
	var room := Node3D.new()
	room.name = "FoldKitchen"
	stage.add_child(room)
	# The solid authored house nearest the sheepfold. The marks stay in its
	# room even when Toma's ordinary NPC routine takes him along another path.
	room.global_transform = kitchen.global_transform * Transform3D(Basis.IDENTITY,Vector3(.19,.065,-.12))
	_room(room)
	return room

func dress(stage: Node3D) -> void:
	var room := _kitchen_interior(stage)
	var pallet := bedding.instantiate() as Node3D
	room.add_child(pallet)
	var child := pallet.get_node("Pell") as MeshInstance3D
	var near := pallet.get_node("PaperLooking") as Marker3D
	var aside := pallet.get_node("PaperKeeping") as Marker3D
	var bill := drawing.instantiate() as Node3D
	pallet.add_child(bill)
	aim = _mark(FOCUS,room.to_global(Vector3(.063,.780,-.140)))
	var lens := Vector3(-.105,.934,.68)
	if portrait: lens.z += .20
	eye = _mark(EYE,room.to_global(lens))
	stage.tree_exiting.connect(_release_marks, CONNECT_ONE_SHOT)
	_skip_if_gone(kitchen, stage)
	var looking := near.transform
	var keeping := aside.transform
	if still:
		_position_bill(1.0,child,bill,looking,keeping)
		return
	_position_bill(0.0,child,bill,looking,keeping)
	var motion := stage.create_tween()
	motion.tween_interval(.87)
	motion.tween_method(_position_bill.bind(child,bill,looking,keeping),0.0,1.0,1.06).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _position_bill(weight: float, child: MeshInstance3D, bill: Node3D, looking: Transform3D, keeping: Transform3D) -> void:
	child.set_blend_shape_value(0,weight)
	bill.transform = looking.interpolate_with(keeping,weight)

func _mark(path: NodePath, world_position: Vector3) -> Marker3D:
	var marker := Marker3D.new()
	marker.name = path.get_name(0)
	marker.top_level = true
	father.add_child(marker)
	marker.global_position = world_position
	return marker

func _skip_if_gone(resident_or_room: Node, stage: Node) -> void:
	var stop := Callable(stage.get_parent(), "skip")
	if not resident_or_room.tree_exiting.is_connected(stop):
		resident_or_room.tree_exiting.connect(stop, CONNECT_ONE_SHOT | CONNECT_DEFERRED)

func _release_marks() -> void:
	for marker: Marker3D in [aim,eye]:
		if is_instance_valid(marker):
			if is_instance_valid(marker.get_parent()): marker.get_parent().remove_child(marker)
			marker.queue_free()

func _room(room: Node3D) -> void:
	# Interior faces for the normally closed house; its exterior and collision
	# stay in place. The muted limewash backs the linen and dark hair.
	Table.box(room,Vector3(0,1.03,-.79),Vector3(3.0,2.06,.075),Color("#897c69"))
	Table.box(room,Vector3(0,.42,-.74),Vector3(3.0,.075,.065),Color("#625343"))
	Table.box(room,Vector3(-.89,1.03,-.74),Vector3(.10,2.05,.08),Color("#615344"))
	Table.box(room,Vector3(0,-.018,.05),Vector3(3.00,.043,2.7),Color("#746652"))
	var window := OmniLight3D.new()
	window.name = "LightFromTheKitchenWindow"
	window.position = Vector3(-.65,1.48,.61)
	window.light_color = Color("#ffefd5")
	window.light_energy = .94
	window.omni_range = 2.4
	window.shadow_enabled = false
	room.add_child(window)
