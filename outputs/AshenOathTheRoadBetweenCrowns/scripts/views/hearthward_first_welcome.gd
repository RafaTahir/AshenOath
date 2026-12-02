extends RefCounted

const Rules = preload("res://scripts/community_campaign.gd")
const Room = preload("res://scripts/builders/hearthward_welcome_room.gd")
const Ending = preload("res://scripts/community_ending.gd")
const Director = preload("res://scripts/views/novel/cinematic_direction.gd")
const Cast = preload("res://scripts/story_cast_profile.gd")
const Presence = preload("res://scripts/character_presence.gd")
const Text = preload("res://scripts/source_text.gd")
const STATION := "community_aftermath_main_house_many_names"
const PARTS := {"bed":0, "anwen":1, "mira":2, "distributed":3, "protected":4, "return_bed":5}

static func is_welcome(action: Dictionary) -> bool:
	return action.get("operation") == "aftermath" and action.get("quest") == Room.QUEST

static func present(owner: Node, station: Node3D, revisit := false) -> bool:
	if not is_instance_valid(owner) or not is_instance_valid(station) or station.is_queued_for_deletion(): return false
	var host: Node = owner.host
	var game: Node = host.coordinator if host is ZoneConstructionApi else host
	if not is_instance_valid(game) or not is_instance_valid(game.zone_root) or not is_instance_valid(game.player) or not is_instance_valid(game.hud): return false
	if str(game.current_zone_id) != "hearthward" or owner.get_parent() != game.zone_root or game.zone_root.get_node_or_null(STATION) != station: return false
	if station.get("interaction_id") != "community:aftermath:" + Room.QUEST or not is_welcome(station.get_meta("community_action", {})): return false
	if not Room.welcomed(game.story_state) or Ending.journey_open(game.story_state) or station.global_position.distance_squared_to(game.player.global_position) > 9.0: return false
	if owner.get_node_or_null("CinematicDirection") != null or game.hud._gameplay_surface_blocked(): return false
	var open_bed := Room.bedding_subject(game.zone_root, game.story_state, Room.OPEN_BED)
	var bunks := Room.bedding_subject(game.zone_root, game.story_state, Room.BUNKS)
	if open_bed == null and bunks == null: return false
	var bed := open_bed if open_bed != null else bunks
	var view := {"key":"return_bed" if revisit else "bed", "at":bed.global_position + Vector3.UP * 0.10,
		"axis":Vector3(0.56, 0, 1).normalized(), "distance":2.0}
	if revisit:
		var page := Room.public_subject(game.zone_root, game.story_state)
		if page != null and bunks != null:
			var to_table := (page.global_position - bunks.global_position).slide(Vector3.UP)
			if to_table.length_squared() > 0.04 and to_table.length_squared() <= 17.64:
				view = {"key":Room.custody(game.story_state), "at":page.global_position.lerp(bunks.global_position, 0.22),
					"axis":to_table.normalized(), "distance":2.35}
	else:
		# Both local hosts keep their own schedules and current work. Look only
		# when one is genuinely beside the bedding with a clear profile.
		for id: String in ["anwen", "mira"]:
			var nearby_bed := bunks if id == "anwen" else open_bed
			if nearby_bed == null: continue
			var keeper := _local_host(game, id, nearby_bed)
			if keeper == null: continue
			var pair := _host_frame(keeper, nearby_bed, game.player, id)
			if not pair.is_empty():
				view = pair
				break
	var words: Dictionary = Rules.data().get("first_refuge_welcome", {})
	var line: Dictionary = words.get(view.key, {})
	if line.is_empty(): return false
	var frame := Marker3D.new()
	frame.name = "HearthwardWelcomeView"
	game.zone_root.add_child(frame)
	frame.global_position = view.at
	var caption := Text.localize(str(line.text))
	var shot := {"subject":"site", "framing":"pair", "include_player":false, "target_height":0.0,
		"axis":view.axis, "distance":view.distance, "seconds":Text.reading_seconds(caption) + 0.45, "caption":caption}
	if Director.play_landmark_sequence(owner, game, "hearthward_first_welcome", PARTS[view.key], frame, [shot], Text.localize(str(words.title))):
		var film := owner.get_node_or_null("CinematicDirection")
		if film != null:
			film.tree_exited.connect(frame.queue_free, CONNECT_ONE_SHOT)
			return true
	frame.queue_free()
	return false

static func _local_host(game: Node, id: String, bedding: MeshInstance3D) -> Node3D:
	var clock: Node = game.get("day_night")
	var minutes := float(clock.get_time()) if is_instance_valid(clock) else 600.0
	if not Rules.actor_present(id, "hearthward", minutes, game.story_state, game.quests): return null
	var identity := str(Rules.ACTORS[id])
	var actor := Cast.registered_actor(game.zone_root, identity)
	if actor == null or actor.get_meta("community_actor_id", "") != id:
		actor = game.zone_root.get_node_or_null(NodePath(identity)) as Node3D
	if actor == null or actor.get_meta("community_actor_id", "") != id or actor.get("interaction_id") != identity: return null
	if not actor.is_visible_in_tree() or actor.is_queued_for_deletion() or actor.process_mode == Node.PROCESS_MODE_DISABLED: return null
	if Presence.has_protected_owner(actor) or actor.has_meta("cast_social_owner"): return null
	var driver := actor.find_child("CharacterAnimationDriver", true, false)
	if driver == null or not driver.is_valid() or driver.dead or driver.distance_suspended or driver.current_speed_mps > 0.08: return null
	if driver.story_dialogue_active or driver.has_active_action() or not driver.character_root.is_visible_in_tree(): return null
	var separation := (actor.global_position - bedding.global_position).slide(Vector3.UP)
	if separation.length_squared() < 0.36 or separation.length_squared() > 12.96: return null
	return actor

static func _host_frame(keeper: Node3D, bedding: MeshInstance3D, player: Node3D, id: String) -> Dictionary:
	if not Engine.is_in_physics_frame(): return {}
	var eyes := keeper.global_position + Vector3.UP * Presence.eye_height(keeper)
	var linen := bedding.global_position
	var center := linen.lerp(eyes, 0.47)
	var across := (eyes - linen).slide(Vector3.UP)
	var axis := Vector3(across.z, 0, -across.x).normalized()
	if axis.z < 0: axis = -axis
	axis = (axis - across.normalized() * 0.16).normalized()
	var distance := 2.35 + across.length() * 0.57
	var camera_at := center + axis * distance + Vector3.UP * 0.7
	# Two short rays only at the handoff. Never turn the keeper or interrupt a
	# bedside activity to arrange the picture.
	var excluded: Array[RID] = []
	for actor: Node3D in [keeper, player]:
		if actor is CollisionObject3D: excluded.append(actor.get_rid())
	for target: Vector3 in [eyes, linen + Vector3.UP * 0.03]:
		var query := PhysicsRayQueryParameters3D.create(camera_at, target, 1, excluded)
		query.collide_with_areas = false
		if not keeper.get_world_3d().direct_space_state.intersect_ray(query).is_empty(): return {}
	return {"key":id, "at":center, "axis":axis, "distance":distance}
