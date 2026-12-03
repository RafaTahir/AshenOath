extends RefCounted

const HAND := "res://assets/characters/senn_account_hand.res"
const STATION := "novel_weather_paragraph_1"
const Paper = preload("res://scripts/views/novel/cinematic_paper_props.gd")

var desk: MeshInstance3D
var sheet: MeshInstance3D
var model: ArrayMesh
var still := false

static func passage(state: Node) -> Dictionary:
	if state.get_flag("senn_fate","") != "testimony" or state.get_flag("novel_done_weather_paragraph",false) or state.get_flag("novel_senn_copy","") != "": return {}
	return {"shots":[{"site_arrangement":new(), "subject":"node:OfficersHand", "framing":"insert",
		"include_player":false, "target_height":0.0, "elevation_degrees":53.0, "seconds":3.5,
		"caption":"Senn rests his right hand beside the account. His crooked little finger presses down."}]}

func bind_site(game: Node, site: Node3D, shot: Dictionary) -> bool:
	if game.current_zone_id != "bandit_road" or site.get("interaction_id") != STATION or not site.is_visible_in_tree(): return false
	if not ResourceLoader.exists(HAND,"ArrayMesh"): return false
	model = load(HAND) as ArrayMesh
	if model == null or model.get_blend_shape_count() != 1: return false
	var work := site.get_node_or_null("Workpiece") as Node3D
	if work == null or work.get_child_count() < 3: return false
	desk = work.get_child(0) as MeshInstance3D
	sheet = work.get_child(2) as MeshInstance3D
	if desk == null or desk.mesh == null or sheet == null or sheet.mesh == null: return false
	shot.axis = desk.global_basis * Vector3(-.18,0,1)
	var screen := game.get_viewport().get_visible_rect().size
	var aspect := screen.x / maxf(screen.y,1.0)
	shot.distance = maxf(.47,.38 / maxf(.47,aspect))
	var settings: Node = game.input_router.settings_manager
	still = settings != null and bool(settings.settings.get("reduced_motion",false))
	return true

func dress(stage: Node3D) -> void:
	if not is_instance_valid(desk) or not is_instance_valid(sheet): return
	var top := desk.mesh.get_aabb()
	var hand := MeshInstance3D.new()
	hand.name = "SennsWritingHand"
	hand.mesh = model
	stage.add_child(hand)
	hand.global_transform = desk.global_transform * Transform3D(Basis.IDENTITY,Vector3(top.position.x+.087,top.end.y+.0004,-.066))
	var line := Paper.inscribe(stage,"It was raining.",Paper.IRON_GALL)
	line.font_size = 42
	line.pixel_size = .00029
	line.global_transform = sheet.global_transform * Transform3D(Basis(Vector3.RIGHT,-PI/2),Vector3(-.018,sheet.mesh.get_aabb().end.y+.0005,-.022))
	var focus := Marker3D.new()
	focus.name = "OfficersHand"
	stage.add_child(focus)
	focus.global_position = hand.to_global(Vector3(-.043,.016,.145)).lerp(line.global_position,.40)
	desk.tree_exiting.connect(Callable(stage.get_parent(),"skip"),CONNECT_DEFERRED | CONNECT_ONE_SHOT)
	if still: return
	var lift := stage.create_tween()
	var finger := NodePath("blend_shapes/" + str(model.get_blend_shape_name(0)))
	lift.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	lift.tween_interval(.68)
	lift.tween_property(hand,finger,1.0,.61)
	lift.tween_interval(.34)
	lift.tween_property(hand,finger,0.0,.52)
