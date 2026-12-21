extends "res://scripts/views/novel/pell_kitchen_insert.gd"

const Cast = preload("res://scripts/story_cast_profile.gd")
const Drink = preload("res://scripts/views/novel/pell_medicine_performance.gd")
const Hearth = preload("res://scripts/views/novel/pell_bracken_visit.gd")
const Direction = preload("res://scripts/views/novel/cinematic_direction.gd")
const ACTION := preload("res://scripts/models/novel_dialogue_page.gd").PELLS_CUP_ACTION
const CUP := ^"PellWithHerCup"
const CUP_EYE := ^"PellsBedsideEye"
const SECONDS := 5.8

var hearth: Hearth
var next_shot := {}

static func can_remember(state: Node) -> bool:
	return state.get_flag("novel_edition", 0) == 1 and state.get_flag("novel_heard_farmer_toma_pell_drawing", false) \
		and state.get_flag("final_covenant", "") == "" and not state.get_flag("open_road_relocation_started", false)

static func after_drawing(state: Node) -> Dictionary:
	if int(state.get_flag("novel_step_pell_drawing", 0)) != 1 or state.get_flag("novel_done_pell_drawing", false): return {}
	return {"shots":[new()._cup_shot()]} if can_remember(state) else {}

func _cup_shot() -> Dictionary:
	return {"site_arrangement":self, "subject":"part:" + str(CUP), "interior_eye":CUP_EYE,
		"framing":"insert", "include_player":false, "target_height":0., "seconds":SECONDS,
		"caption":"Pell smells the cup. At Mira’s “Half,” she takes a drink and gives her father a long look."}

static func remember(layer: Node, game: Node, site: Node3D) -> void:
	if not is_instance_valid(layer) or not layer.pending.is_empty() or not is_instance_valid(site) or not is_instance_valid(game.player): return
	if game.current_zone_id != "greyfen" or site != Cast.registered_actor(game.zone_root, "farmer_toma"): return
	if not site.is_visible_in_tree() or not site.is_interaction_enabled() or game.player.global_position.distance_to(site.global_position) > 3.6: return
	if not can_remember(game.story_state) or not game.input_router.is_gameplay_context() or game._story_has_active_combat(): return
	if not Direction.play_arrangement(layer, game, ACTION, site, new()._cup_shot(), "Six arms and a hat"):
		game.hud.toast("“Half,” Toma says. “And not a drop more.”", 4.)

func bind_site(game: Node, site: Node3D, shot: Dictionary) -> bool:
	if site != Cast.registered_actor(game.zone_root, "farmer_toma") or not super.bind_site(game, site, shot): return false
	if site.has_node(CUP) or site.has_node(CUP_EYE): return false
	if game.story_state.get_flag("bracken_home", "") != "adopted" or not game.story_state.get_flag("bracken_rescued", false): return true
	var visit := Hearth.new()
	var view := visit.hearth_shot()
	if not visit.bind_site(game, site, view): return true
	hearth = visit
	hearth.after_medicine = true
	if still:
		shot.subject = view.subject
		shot.interior_eye = view.interior_eye
		shot.caption = "Pell gives her father a long look over the half-full cup. Under her blanket, her foot rests against Bracken."
	else:
		next_shot = view
	return true

func followup_shots() -> Array:
	return [] if next_shot.is_empty() else [next_shot]

func dress(stage: Node3D) -> void:
	if hearth != null and still:
		hearth.dress(stage)
		return
	var room := _kitchen_interior(stage)
	var pallet := bedding.instantiate() as Node3D
	room.add_child(pallet)
	var director := stage.get_parent()
	if hearth != null:
		director.tree_exiting.connect(hearth.release_unplaced, CONNECT_ONE_SHOT)
		_skip_if_gone(hearth.bracken.body, stage)
	var drink = Drink.take(pallet)
	if drink == null: return
	drink.set_progress(1. if still else 0.)
	var eyes := pallet.get_node("PellMedicineEyes") as Marker3D
	var lip := pallet.get_node("PellMedicineLip") as Marker3D
	var center := eyes.global_position.lerp(lip.global_position, .65)
	# The right hand and cup rise into the same frame as her nose and
	# mouth. Leave room at her shoulder for the look back towards Toma.
	center -= Vector3.UP * .052
	aim = _mark(CUP, center)
	var lens := Vector3(-.23,.14,.70) if not portrait else Vector3(-.28,.15,.84)
	eye = _mark(CUP_EYE, center + room.global_basis.orthonormalized() * lens)
	stage.tree_exiting.connect(_release_marks, CONNECT_ONE_SHOT)
	stage.tree_exiting.connect(drink.release, CONNECT_ONE_SHOT)
	_skip_if_gone(kitchen, stage)
	if not still:
		var motion := stage.create_tween()
		motion.tween_interval(.22)
		motion.tween_method(drink.set_progress, 0., 1., SECONDS - .67)
