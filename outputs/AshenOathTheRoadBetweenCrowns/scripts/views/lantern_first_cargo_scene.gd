extends RefCounted

const Passage = preload("res://scripts/models/lantern_first_load.gd")
const Cargo = preload("res://scripts/builders/lantern_first_cargo.gd")
const Rules = preload("res://scripts/community_campaign.gd")
const Ending = preload("res://scripts/community_ending.gd")
const Director = preload("res://scripts/views/novel/cinematic_direction.gd")
const Text = preload("res://scripts/source_text.gd")

static func is_delivery(action: Dictionary) -> bool:
	return action.get("operation") == "delivery" and action.get("quest") == Passage.QUEST

static func present_delivery(owner: Node, station: Node3D) -> bool:
	if not is_instance_valid(owner) or not is_instance_valid(station) or station.is_queued_for_deletion(): return false
	var host: Node = owner.host
	var game: Node = host.coordinator if host is ZoneConstructionApi else host
	if not is_instance_valid(game) or not is_instance_valid(game.zone_root) or not is_instance_valid(game.player) or not is_instance_valid(game.hud): return false
	if game.current_zone_id != Passage.ZONE or game.zone_root != owner.get_parent() or game.zone_root.get_node_or_null(Cargo.DELIVERY) != station: return false
	if station.get("interaction_id") != Passage.DELIVERY or not is_delivery(station.get_meta("community_action", {})): return false
	if Ending.journey_open(game.story_state) or game.hud._gameplay_surface_blocked() or station.global_position.distance_squared_to(game.player.global_position) > 9.0: return false
	var cargo := Cargo.delivered_subject(game.zone_root, game.story_state)
	if cargo == null: return false
	var support := Cargo.route_subject(game.zone_root, game.story_state)
	var route := Passage.route(game.story_state)
	var passage: Dictionary = Rules.data().get("first_public_load", {})
	var line: Dictionary = passage.get(route if support != null else "bank", {})
	if line.is_empty(): return false
	var axis := Vector3(1, 0, 0.33)
	if support != null:
		var behind := (cargo.global_position - support.global_position).slide(Vector3.UP)
		if not behind.is_zero_approx():
			axis = (behind.normalized() + Vector3(0, 0, 0.36)).normalized()
	var caption := Text.localize(str(line.text))
	var shot := {"subject":"site", "framing":"reaction", "include_player":false, "target_height":0.09,
		"distance":2.35 if support != null else 1.65, "axis":axis, "seconds":Text.reading_seconds(caption) + 0.55, "caption":caption}
	return Director.look_at_landmark(owner, game, "lantern_first_load_" + route, cargo, shot, Text.localize(str(passage.title)))
