extends RefCounted

const Lodging = preload("res://scripts/models/flour_store_lodging.gd")
const Loft = preload("res://scripts/builders/novel/flour_store_loft.gd")
const Shutter = preload("res://scripts/builders/novel/flour_store_shutter.gd")
const Director = preload("res://scripts/views/novel/cinematic_direction.gd")
const Text = preload("res://scripts/source_text.gd")

static func action(area: Node3D) -> Dictionary:
	return {"type":"rest_place", "operation":"look_in_loft", "rest_id":Lodging.STATION,
		"rest_actor_instance":area.get_instance_id(), "label":"Look around the room", "record_in_history":false}

static func available(owner: Node, area: Node3D) -> bool:
	if not is_instance_valid(owner) or not is_instance_valid(area) or not owner.is_rest_place(area) or area.get("interaction_id") != Lodging.STATION: return false
	var game: Node = owner.host.coordinator if owner.host is ZoneConstructionApi else owner.host
	if not is_instance_valid(game.player) or not game.player.can_control or game.player.transition_locked or game.player.health_component.dead: return false
	if game.current_zone_id != "greyfen" or game.zone_transition_pending or game.zone_load_request_pending or game._journey_load_pending() or not game.pending_player_restore.is_empty(): return false
	if game.story_action_in_progress or str(game.pending_ending) != "" or game._story_has_active_combat(): return false
	if game.player.global_position.distance_squared_to(area.global_position) > 7.84: return false
	var novel := owner.get_node_or_null("NovelScenes")
	return novel != null and novel.stations.get(Lodging.STATION) == area and novel.pending.is_empty() and novel.get_node_or_null("CinematicDirection") == null and owner.get_node_or_null("CinematicDirection") == null

static func look(owner: Node, area: Node3D) -> void:
	if not available(owner, area): return
	var game: Node = owner.host.coordinator if owner.host is ZoneConstructionApi else owner.host
	if game.get_tree().paused or not game.input_router.is_gameplay_context() or game.hud._gameplay_surface_blocked(): return
	var settled := Lodging.settled(game.story_state)
	var words := "The spare blanket lies folded on the bed by the window. Flour dust clings to the sill."
	if settled:
		words = "A finger’s width of light falls across the flour on the sill. The spare blanket lies folded below."
	var house := game.zone_root.get_node_or_null(Shutter.HOUSE) as Node3D
	var fitting := house.get_node_or_null(Shutter.DISPLAY) as Shutter if house != null else null
	var room: Node3D
	var expected := Shutter.FINGER_GAP if settled else Shutter.OPEN_GAP
	if fitting != null and is_instance_valid(fitting.sash) and is_equal_approx(fitting.sash.position.x, expected):
		room = Loft.fit(house, fitting)
	var caption := Text.localize(words)
	if room != null and is_instance_valid(game.camera_rig) and is_instance_valid(game.camera_rig.camera) and game.get_viewport().get_camera_3d() == game.camera_rig.camera:
		var shot := {"subject":"part:BedAndSill", "interior_eye":NodePath("InteriorEye"),
			"framing":"insert", "target_height":0.0, "seconds":4.0, "caption":caption, "include_player":false}
		var layer := owner.get_node("NovelScenes")
		if Director.play_landmark_sequence(layer, game, Lodging.SCENE, 1 if settled else 0, room, [shot], Lodging.ROOM):
			var film := layer.get_node("CinematicDirection")
			film.tree_exiting.connect(room.queue_free, CONNECT_ONE_SHOT)
			return
	if room != null: room.queue_free()
	var visit := {"id":Lodging.SCENE, "title":Lodging.ROOM}
	var source := preload("res://scripts/models/novel_visit_history.gd").source(visit, 1 if settled else 0, "line")
	owner._show_rest_choices(Lodging.ROOM, caption, [{"type":"close", "label":"Step back to the cart road", "record_in_history":false}], source)
