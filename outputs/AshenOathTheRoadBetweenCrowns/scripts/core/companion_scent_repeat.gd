extends RefCounted

## The saved scent ID alone cannot identify a physical spot on this visit.
## Keep the actual mark Bracken indicated and discard it with his actor.
var _mark: WeakRef
var _id := ""
var _journey_flags: Dictionary
var _visible := false
var _sample_in := 0.0
var _offered := false
var _requested := false

func remember(body, area: Node3D) -> void:
	_mark = weakref(area)
	_id = str(area.interaction_id)
	_journey_flags = body.game.story_state.flags
	cancel_request()
	_sample_in = 0.0
	physics_tick(body, 0.0)

func offer(body) -> bool:
	_offered = _visible and _candidate(body) != null
	return _offered

func request(body) -> bool:
	_requested = _offered and _visible and _candidate(body) != null
	_offered = false
	return _requested

func cancel_request() -> void:
	# A paused command menu still owns its offer. Only interrupt a queued sniff.
	_requested = false

func physics_tick(body, delta: float) -> void:
	if _mark == null:
		return
	_offered = false
	_sample_in -= delta
	if _sample_in > 0.0 and not _requested:
		return
	_sample_in = 0.15
	var same_journey := is_same(_journey_flags, body.game.story_state.flags)
	if _mark.get_ref() == null or not same_journey:
		if _requested and same_journey:
			body.game.hud.toast("Bracken can’t pick up that scent here now.")
		_mark = null
		_journey_flags = {}
		_visible = false
		_requested = false
		return
	var area := _candidate(body)
	_visible = area != null and body._scent_in_sight(area)
	if _visible:
		var eyes: Vector3 = body.game.player.global_position + Vector3.UP * 1.1
		_visible = body._scent_line_clear(eyes, body.global_position + Vector3.UP * 0.6)
	if _requested:
		_requested = false
		if _visible:
			body._indicate_scent(area)
		else:
			body.game.hud.toast("Bracken can’t pick up that scent here now.")

func _candidate(body) -> Node3D:
	if _mark == null or body.is_queued_for_deletion() or not body.is_visible_in_tree():
		return null
	var game: Node = body.game
	if not game.game_started or body.get_parent() != game.zone_root or body.zone_id != game.current_zone_id or game.zone_transition_pending or game.zone_load_request_pending or game._journey_load_pending() or not game.pending_player_restore.is_empty():
		return null
	if not body.adopted or body.command != "follow" or body.placement_pending or body.sheltering or body.care_kind != "" or body.trial_direction.is_finite() or not body.threats.is_empty():
		return null
	var player: Node3D = game.player
	if not is_instance_valid(player) or not player.can_control or player.transition_locked or player.health_component.dead or player.velocity.length() > 4.2 or game.story_action_in_progress or game.pending_ending != "":
		return null
	var area := _mark.get_ref() as Node3D
	if not is_instance_valid(area) or not area.is_visible_in_tree() or str(area.interaction_id) != _id:
		return null
	if body._flat_distance(player.global_position, body.global_position) > 6.0 or not body._scent_in_reach(area):
		return null
	if game.spatial_service.bank_for(body.global_position) != game.spatial_service.bank_for(player.global_position):
		return null
	var seen: Variant = game.story_state.get_flag("bracken_scent_seen", {})
	if not is_same(_journey_flags, game.story_state.flags) or not seen is Dictionary or seen.get(_id, false) != true:
		return null
	if not body._scent_available(area) or game._story_has_active_combat():
		return null
	return area
