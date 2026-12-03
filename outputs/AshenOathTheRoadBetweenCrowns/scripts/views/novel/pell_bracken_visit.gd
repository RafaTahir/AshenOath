extends "res://scripts/views/novel/pell_kitchen_insert.gd"

const Hearthscale = preload("res://scripts/views/novel/bracken_by_the_pallet.gd")
const TOE := ^"PellAndBracken"
const HEARTH_EYE := ^"FoldHearthEye"
const SECONDS := 4.2
var bracken: Hearthscale
var sun_at_hearth := false
var after_medicine := false

static func after_listen(state: Node) -> Dictionary:
	if state.get_flag("novel_edition",0) != 1 or int(state.get_flag("novel_step_pell_drawing",0)) != 1: return {}
	if state.get_flag("novel_done_pell_drawing",false): return {}
	if state.get_flag("bracken_home","") != "adopted" or not state.get_flag("bracken_rescued",false): return {}
	return {"shots":[new().hearth_shot()]}

func hearth_shot() -> Dictionary:
	return {"site_arrangement":self, "subject":"part:" + str(TOE), "interior_eye":HEARTH_EYE,
		"framing":"insert", "include_player":false, "target_height":0.0, "seconds":SECONDS,
		"caption":"Bracken lifts his head. Pell stretches a foot beneath the blanket, and he settles against it."}

func bind_site(game: Node, site: Node3D, _shot: Dictionary) -> bool:
	if game.current_zone_id != "greyfen" or site.get("interaction_id") != "farmer_toma" or not site.is_visible_in_tree(): return false
	if site.has_node(TOE) or site.has_node(HEARTH_EYE): return false
	kitchen = game.zone_root.get_node_or_null(HOUSE) as Node3D
	if kitchen == null: return false
	var house := kitchen.get_node_or_null("AuthoredHouse") as MeshInstance3D
	if house == null or house.mesh == null or not house.is_visible_in_tree(): return false
	if not ResourceLoader.exists(PALLET,"PackedScene"): return false
	bedding = load(PALLET) as PackedScene
	if bedding == null: return false
	bracken = Hearthscale.local_companion(game)
	if bracken == null: return false
	father = site
	var settings: Node = game.input_router.settings_manager
	still = settings != null and bool(settings.settings.get("reduced_motion",false))
	sun_at_hearth = is_instance_valid(game.day_night) and game.day_night.current_phase == "day" and game.day_night.current_weather == "clear"
	var screen: Vector2 = game.get_viewport().get_visible_rect().size
	portrait = screen.x < screen.y
	return true

func dress(stage: Node3D) -> void:
	var room := _kitchen_interior(stage)
	var pallet := bedding.instantiate() as Node3D
	room.add_child(pallet)
	var child := pallet.get_node("Pell") as MeshInstance3D
	if after_medicine:
		var drink = preload("res://scripts/views/novel/pell_medicine_performance.gd").take(pallet)
		if drink != null:
			drink.set_progress(1.)
			stage.tree_exiting.connect(drink.release, CONNECT_ONE_SHOT)
	# At the hearth end of the same pallet. Toma has folded away the bill;
	# the medicine is never a player action at this stop.
	var stone := Table.box(room,Vector3(.85,.006,.48),Vector3(.79,.012,.86),Color("#766d60"))
	stone.rotation.y = -.16
	if sun_at_hearth:
		var sun := SpotLight3D.new()
		sun.name = "SunAcrossTheHearthstone"
		room.add_child(sun)
		sun.position = Vector3(-.65,1.48,.61)
		sun.look_at(room.to_global(Vector3(.67,.035,.63)),Vector3.UP)
		sun.spot_angle = 15.0
		sun.spot_range = 2.65
		sun.spot_angle_attenuation = .76
		sun.light_color = Color("#ffe6be")
		sun.light_energy = 1.42
		sun.shadow_enabled = true
	bracken.arrange(pallet,child)
	aim = _mark(TOE,room.to_global(Vector3(.49,.293,.68)))
	var lens := Vector3(.31,.78,1.56) if not portrait else Vector3(.23,.88,1.88)
	if after_medicine and still:
		# Keep the half cup in Pell’s right hand and her foot at Bracken's
		# muzzle together in the one motion-free view.
		aim.global_position = room.to_global(Vector3(.14,.57,.23))
		lens = Vector3(-.61,1.08,1.76) if not portrait else Vector3(-.63,1.22,2.05)
	eye = _mark(HEARTH_EYE,room.to_global(lens))
	stage.tree_exiting.connect(_release_marks,CONNECT_ONE_SHOT)
	_skip_if_gone(kitchen, stage)
	_skip_if_gone(bracken.body, stage)
	if still:
		bracken.set_passage(1.0)
		return
	bracken.set_passage(0.)
	var motion := stage.create_tween()
	motion.tween_method(bracken.set_passage,0.,1.,SECONDS)

func release_unplaced() -> void:
	# A player can skip from the cup straight back to Toma, before the
	# prepared companion has ever joined a stage.
	if bracken != null and is_instance_valid(bracken.cast) and bracken.cast.get_parent() == null:
		bracken.cast.free()
