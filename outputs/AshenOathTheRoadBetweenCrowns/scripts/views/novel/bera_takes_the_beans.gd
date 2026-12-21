extends RefCounted

const Cast = preload("res://scripts/story_cast_profile.gd")
const Presence = preload("res://scripts/character_presence.gd")
const Direction = preload("res://scripts/views/novel/cinematic_direction.gd")
const ACTION := preload("res://scripts/models/novel_dialogue_page.gd").BERAS_GAME_ACTION
const BOARD := "res://assets/narrative_props/greyfen/bera_three_marks.tscn"
const BERA := "res://assets/narrative_props/greyfen/bera_after_supper.tscn"
const PLACE := Vector3(-.445, .84, .170)
const SEAT := Vector3(0, -.34, .53)
const REACH_SECONDS := 3.45

var trestle: Node3D
var room: Node3D
var board: Node3D
var bera: Node3D
var figure_scene: PackedScene
var steady := false
var reaction := {}

static func can_recall(state: Node) -> bool:
	return _earned(state) and state.get_flag("final_covenant", "") == "" and not state.get_flag("open_road_relocation_started", false)

static func passage(state: Node) -> Dictionary:
	if not can_recall(state): return {}
	return {"shots":[{"site_arrangement":new(), "subject":"node:BeraAfterTheGame", "framing":"insert",
		"include_player":false, "target_height":0., "elevation_degrees":18., "distance":1.32,
		"seconds":4.35, "caption":"Three dark beans in a row. Bera sweeps them into her hand."}]}

static func _earned(state: Node) -> bool:
	return state.get_flag("novel_edition", 0) == 1 and state.get_flag("novel_done_three_marks_after_supper", false) == true

static func leave_plank(game: Node) -> Node3D:
	var table := game.zone_root.get_node_or_null("CommunityWork/kitchen_trestle") as Node3D
	if table == null: return null
	var existing := table.get_node_or_null("BeraThreeMarks") as Node3D
	if not _earned(game.story_state):
		if is_instance_valid(existing): existing.hide()
		return null
	if is_instance_valid(existing):
		existing.show()
		return existing
	if not ResourceLoader.exists(BOARD, "PackedScene"): return null
	var scene := load(BOARD) as PackedScene
	if scene == null: return null
	var plank := scene.instantiate() as Node3D
	table.add_child(plank)
	plank.position = PLACE
	plank.show_beans(false)
	return plank

static func revisit(layer: Node, game: Node, site: Node3D) -> void:
	if not is_instance_valid(layer) or not is_instance_valid(site) or not layer.pending.is_empty(): return
	if game.current_zone_id != "lantern_reach" or site != Cast.registered_actor(game.zone_root, "saga_nessa"): return
	if not site.is_visible_in_tree() or not site.is_interaction_enabled() or not is_instance_valid(game.player): return
	if site.global_position.distance_squared_to(game.player.global_position) > 3.6 * 3.6: return
	var entry := passage(game.story_state)
	if entry.is_empty() or not game.input_router.is_gameplay_context() or game._story_has_active_combat(): return
	if not Direction.play_arrangement(layer, game, ACTION, site, entry.shots[0], "After the last pot"):
		game.hud.toast("Nessa points to the scratched plank by the kitchen pot. Two of Rook’s pebbles are still there.", 5.)

func bind_site(game: Node, site: Node3D, shot: Dictionary) -> bool:
	if game.current_zone_id != "lantern_reach" or site != Cast.registered_actor(game.zone_root, "saga_nessa"): return false
	room = game.zone_root
	trestle = room.get_node_or_null("CommunityWork/kitchen_trestle") as Node3D
	if trestle == null or not trestle.is_visible_in_tree(): return false
	if not ResourceLoader.exists(BOARD, "PackedScene") or not ResourceLoader.exists(BERA, "PackedScene"): return false
	var seat := trestle.to_global(PLACE + SEAT)
	if _at_stool(game.player, seat): return false
	var registry: Dictionary = room.get_meta("design_cast_registry", {})
	for reference: Variant in registry.values():
		var resident := reference.get_ref() as Node3D if reference is WeakRef else null
		if _at_stool(resident, seat): return false
	board = leave_plank(game)
	figure_scene = load(BERA) as PackedScene
	if board == null or figure_scene == null or board.has_node("BeraAtTheGame"): return false
	var settings: Node = game.input_router.settings_manager
	steady = settings != null and bool(settings.settings.get("reduced_motion", false))
	shot.axis = (trestle.global_basis * Vector3(-.82, 0, -.57)).normalized()
	var rook := Cast.registered_actor(room, "rook")
	if not steady and is_instance_valid(rook) and rook.is_visible_in_tree() and not Presence.has_protected_owner(rook):
		var toward_game := (seat - rook.global_position).slide(Vector3.UP)
		var driver := rook.find_child("CharacterAnimationDriver", true, false)
		if driver != null and driver.is_valid() and not driver.dead and not driver.has_active_action() and not driver.distance_suspended \
			and toward_game.length_squared() < 4.8 * 4.8 and driver.get_visible_forward().dot(toward_game.normalized()) > .22:
			reaction = {"subject":"actor:rook", "framing":"reaction", "include_player":false, "gesture":"acknowledge",
				"axis":toward_game.normalized(), "target_height":Presence.eye_height(rook)-.08, "distance":1.42,
				"seconds":2.1, "caption":"“It was an instructional game,” Rook says."}
	return true

func _at_stool(person: Node3D, seat: Vector3) -> bool:
	if not is_instance_valid(person) or not person.is_visible_in_tree(): return false
	return (person.global_position - seat).slide(Vector3.UP).length_squared() < .43 * .43

func followup_shots() -> Array:
	return [] if reaction.is_empty() else [reaction]

func dress(stage: Node3D) -> void:
	if not is_instance_valid(board): return
	bera = figure_scene.instantiate() as Node3D
	bera.name = "BeraAtTheGame"
	board.add_child(bera)
	# Bera stays seated across an optional reverse shot of Rook. The empty
	# winning file remains on the trestle when the player takes control.
	stage.get_parent().tree_exiting.connect(_put_down, CONNECT_ONE_SHOT)
	var palm := bera.get_node_or_null("BeraBeanPalm") as Node3D
	var eyes := bera.get_node_or_null("BeraTableEyes") as Node3D
	var center := board.get_node_or_null("BoardCenter") as Node3D
	if palm == null or eyes == null or center == null: return
	board.show_beans(true)
	var pose := func(t: float) -> void:
		bera.set_collection(t)
		board.set_collection(t, palm)
	pose.call(1. if steady else 0.)
	var focus := Marker3D.new()
	focus.name = "BeraAfterTheGame"
	stage.add_child(focus)
	focus.global_position = center.global_position.lerp(eyes.global_position, .43)
	if not steady:
		var hands := stage.create_tween()
		hands.tween_interval(.24)
		hands.tween_method(pose, 0., 1., REACH_SECONDS)

func _put_down() -> void:
	if is_instance_valid(bera):
		bera.hide()
		bera.queue_free()
	if is_instance_valid(board): board.show_beans(false)
