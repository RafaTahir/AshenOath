extends RefCounted

const QUEST := "saga_roa_q05"
const STEP := "make_handover"
const LEG := QUEST + ":escort_leg"
const STARTED := QUEST + ":escort_started"
const SUPPLY := ^"Supply/TrayApproach"
const LANE := ^"Lane/LaneApproach"

static func is_handover(id: String, step: Array) -> bool:
	return id == QUEST and not step.is_empty() and step[0] == STEP

static func _current(owner: Node3D) -> bool:
	var game = owner.host
	return owner.zone == "bandit_road" and str(game.current_zone_id) == owner.zone \
		and is_instance_valid(game.zone_root) and game.zone_root.is_ancestor_of(owner) \
		and game.quests.is_active(QUEST) and game.quests.is_objective_done(QUEST, "open_lane") \
		and not game.quests.is_objective_done(QUEST, STEP)

static func begin(owner: Node3D, step: Array, area: Node3D, restoring: bool = false) -> void:
	if not owner._work.is_empty() or not _current(owner): return
	var leg := 1 if int(owner.host.story_state.get_flag(LEG, 0)) >= 1 else 0
	owner._work = {"id":QUEST, "step":step, "escort":true, "road_handover":true,
		"area":weakref(area), "leg":leg, "tray_wait":0.0}
	owner._escort_hint = ""
	if not _route_to_station(owner):
		wait_for_clear_path(owner, not restoring)
		return
	var story = owner.host.story_state
	if not owner._flag(STARTED):
		var foot: Vector3 = owner.host.zone_root.to_local(owner._escort.global_position)
		story.flags[QUEST + ":escort_position"] = [foot.x, foot.y, foot.z]
		story.set_flag(STARTED, true)
		owner._persist()
	place_prompt(owner, area)
	if not restoring: owner.host.hud.toast(str(area.prompt))

static func _route_to_station(owner: Node3D) -> bool:
	var assembly := owner._assemblies.get(QUEST) as Node3D
	var game = owner.host
	if not is_instance_valid(assembly) or assembly.is_queued_for_deletion() or not owner.is_ancestor_of(assembly) or game.spatial_service == null: return false
	var marker := assembly.get_node_or_null(SUPPLY if owner._work.leg == 0 else LANE) as Node3D
	if not is_instance_valid(marker): return false
	if owner._work.leg == 0 and not assembly.has_node(^"Supply/MaintenanceLedger"): return false
	var foot: Vector3 = game.zone_root.to_local(owner._escort.global_position)
	var destination: Vector3 = game.zone_root.to_local(marker.global_position)
	var path: Array[Vector3] = game.spatial_service.build_route(foot, destination, 0.65)
	# A recovery anchor chosen for a blocked destination is not this landmark.
	if path.is_empty() or path.back().distance_to(destination) > 0.25: return false
	owner._work["station"] = weakref(marker)
	owner._escort_path = path
	owner._escort_index = 0
	return true

static func place_prompt(owner: Node3D, area: Node3D) -> void:
	if not is_instance_valid(area) or not is_instance_valid(owner._escort): return
	var prop := area.get_node_or_null("WorkProp") as Node3D
	if prop != null: prop.hide()
	area.global_position = owner._escort.global_position
	var tray_set := int(owner.host.story_state.get_flag(LEG, 0)) >= 1
	area.prompt = "Walk with Toma through the open lane." if tray_set else "Walk with Toma to the supply tray."
	area.display_name = area.prompt

static func move_prompt(owner: Node3D) -> void:
	var area := owner._work.area.get_ref() as Node3D
	if is_instance_valid(area): area.global_position = owner._escort.global_position

static func reached_station(owner: Node3D, delta: float) -> bool:
	var game = owner.host
	var marker := owner._work.station.get_ref() as Node3D
	if not _current(owner) or not is_instance_valid(marker) or marker.is_queued_for_deletion() or not game.zone_root.is_ancestor_of(marker):
		owner._cancel_work()
		return false
	if marker.global_position.distance_to(owner._escort.global_position) > 0.4:
		wait_for_clear_path(owner)
		return false
	for driver: Node in owner._escort_drivers:
		if is_instance_valid(driver): driver.set_locomotion_motion(Vector3.ZERO, true)
	var at_tray: bool = owner._work.leg == 0
	if game.player.global_position.distance_to(marker.global_position) > 2.6:
		owner._work.tray_wait = 0.0
		var hint := "Join Toma beside the supply tray." if at_tray else "Join Toma on the far side of the open lane."
		if owner._escort_hint != hint:
			owner._escort_hint = hint
			game.hud.toast(hint)
		return false
	if not at_tray:
		# The existing completion transaction owns the account, rewards and save.
		game.story_state.flags[LEG] = 2
		return true
	owner._work.tray_wait += delta
	if float(owner._work.tray_wait) < 1.2: return false
	owner._work.leg = 1
	game.story_state.set_flag(LEG, 1)
	owner.WorkPresentation.sync_progress(owner._assemblies.get(QUEST), game, QUEST)
	owner._persist()
	var area := owner._work.area.get_ref() as Node3D
	place_prompt(owner, area)
	if not _route_to_station(owner):
		wait_for_clear_path(owner)
		return false
	owner._escort_hint = ""
	game.hud.toast("The supply tray is set. Walk with Toma through the open lane.")
	return false

static func wait_for_clear_path(owner: Node3D, tell_player: bool = true) -> void:
	owner._cancel_work()
	if tell_player:
		owner.host.hud.toast("Toma waits here. When the way is clear, walk with him again.")
