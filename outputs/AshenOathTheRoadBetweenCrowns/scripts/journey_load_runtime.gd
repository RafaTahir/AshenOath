extends RefCounted

const PackWait = preload("res://scripts/core/pack_preparation_wait.gd")
const Journal = preload("res://scripts/story_journal.gd")
const Continuity = preload("res://scripts/journey_continuity_coordinator.gd")
var _transition_epoch: int = -1
func pending(game) -> bool:
	return not game.journey_continuity.restore_request().is_empty()
func request(game, prepared: Dictionary) -> void:
	if not bool(prepared.get("ok", false)) or game.resource_shutdown_prepared:
		return
	if pending(game):
		if str(game.journey_continuity.restore_request().get("phase", "")) == "applying":
			return
		cancel(game, "", false)
	var request_id: String = str(prepared.get("request_id", ""))
	if game.zone_transition_pending or game.zone_load_request_pending or game.opening_pack_waiting or game.campaign_pack_waiting:
		game.save_manager.finish_load(game, request_id, false, "Finish the current crossing before opening another journey.")
		return
	var source: Dictionary = prepared.get("source", {})
	var summary: Dictionary = prepared.get("summary", {})
	var reason: String = "replay" if bool(summary.get("replay", false)) else "restore"
	if str(source.get("slot_id", "")) == "checkpoint":
		reason = "checkpoint"
	var origin: Dictionary = {
		"reason": reason, "source_zone": str(game.current_zone_id),
		"source_label": str(source.get("label", summary.get("title", "Saved journey"))),
		"journey_id": str(summary.get("journey_id", "")),
		"replay": bool(summary.get("replay", false)),
		"recovered_backup": bool(source.get("recovered_backup", str(source.get("source", "")) == "backup")),
		"previous_menu": game.hud.preparation_screen_key(),
		"previous_paused": game.get_tree().paused,
		"previous_input_context": game.input_router.get_context()
	}
	var generation: int = game.journey_continuity.stage_restore(prepared, origin)
	var staged: Dictionary = game.journey_continuity.restore_request()
	if staged.is_empty():
		game.save_manager.finish_load(game, request_id, false, "The selected journey could not be prepared.")
		return
	game.new_game_start_pending = false
	game.new_game_requested_while_preparing = false
	if not game.game_started:
		# Invalidate covered Greyfen work before waiting on the selected save.
		game._discard_menu_opening()
	game._begin_gameplay_handoff("prepare_journey")
	game.get_tree().paused = true
	game.audio.set_game_paused(true)
	if is_instance_valid(game.player):
		game.player.set_transition_locked(true)
	game.hud.begin_journey_load(prepared)
	var target: String = str(staged.get("target_zone", "greyfen"))
	_transition_epoch = game.world_transition.request_travel(target, true)
	if _transition_epoch < 0:
		cancel(game, "The session is closing.")
		return
	var encounter_packs: Array[String] = game._zone_encounter_packs(target, prepared.get("data", {}))
	if game.runtime_packs == null:
		cancel(game, "The destination's content is unavailable. Your current session remains in place.")
		return
	var awaiting_packs := false
	if OS.has_feature("web"):
		game.runtime_packs.quality_preset = str(game.settings.settings.get("quality_preset", "balanced"))
		game.runtime_packs.prioritize_zone(target, encounter_packs)
		if not game.game_started:
			game.runtime_packs.retire_unneeded_packs(game.runtime_packs.required_zone_packs(target, encounter_packs))
		if not game.runtime_packs.zone_packs_ready(target, encounter_packs):
			var queued: bool = game.runtime_packs.request_zone_packs(target, encounter_packs, true)
			if not queued:
				cancel(game, "The destination could not be downloaded. Your current session remains in place; select the journey to retry.")
				return
			awaiting_packs = true
		if not game.game_started and target == "greyfen":
			# The selected save confirms the destination. Finish matching
			# links during the downloads, without accessing any save in JS.
			JavaScriptBridge.eval("window.__ashenOpeningPrograms?.restoreGreyfen();", false)
	if not _is_current(game, generation):
		return
	if awaiting_packs:
		game.hud.update_journey_load_progress(target, game.runtime_packs.zone_pack_progress(target, encounter_packs))
	else:
		game.hud.update_journey_load_progress(target, -1.0, "Preparing the recorded journey...")
	await game.get_tree().process_frame
	if not _is_current(game, generation):
		return
	# Service scripts and the HUD belong to the root pack. Configure the
	# world and accept the save only after its dependencies have mounted.
	var services_ready: bool = await game.runtime_services.prepare_gameplay_services(func(): return _is_current(game, generation))
	if not _is_current(game, generation):
		return
	if not services_ready:
		var detail: String = game.runtime_services.preparation_error
		cancel(game, (detail if detail != "" else "Journey services could not be prepared.") + " Select the saved journey to retry.")
		return
	if awaiting_packs:
		var wait := PackWait.new(PackWait.clock_msec(), game.runtime_packs, game.runtime_packs.required_zone_packs(target, encounter_packs))
		while true:
			await game.get_tree().process_frame
			if not _is_current(game, generation):
				return
			if game.runtime_packs.zone_packs_ready(target, encounter_packs):
				break
			game.hud.update_journey_load_progress(target, game.runtime_packs.zone_pack_progress(target, encounter_packs))
			if not game.runtime_packs.zone_pack_failures(target, encounter_packs).is_empty():
				cancel(game, "The destination download stopped. Your current session remains in place; select the journey to retry.")
				return
			if wait.stalled(PackWait.clock_msec()): break
		if not game.runtime_packs.zone_packs_ready(target, encounter_packs):
			cancel(game, "The destination took too long to prepare. Your current session remains in place; select the journey to retry.")
			return
	if not _is_current(game, generation):
		return
	for pack: String in game.runtime_packs.required_zone_packs(target, encounter_packs): game.world_transition.pack_mounted(pack, _transition_epoch)
	game._ensure_gameplay_runtime()
	if not game.gameplay_runtime_ready:
		var detail: String = game.runtime_services.preparation_error
		cancel(game, (detail if detail != "" else "Journey services could not be prepared.") + " Select the saved journey to retry.")
		return
	var campaign_revision := preload("res://scripts/campaign_revision.gd").from_save(prepared.get("data", {}))
	var story_overlay = preload("res://scripts/campaign_story_overlay.gd")
	var recorded: Dictionary = prepared.get("data",{})
	if story_overlay.required_for(target,recorded.get("story_state",{}).get("flags",{}),recorded.get("quests",{}).get("completed",{})) and not story_overlay.ready():
		cancel(game,"The recorded community story could not be prepared. Your current session is unchanged.")
		return
	if not game.quests.can_load_campaign_revision(campaign_revision):
		cancel(game, "This journey needs campaign chapters that are not present in this release. Your current session is unchanged.")
		return
	var required_packs: Array[String] = game.runtime_packs.required_zone_packs(target, encounter_packs)
	game.hud.update_journey_load_progress(target, -1.0, "Preparing Kael and the destination...")
	game.asset_helper.begin_resource_attempt()
	var resource_status: Error = game.asset_helper.request_environment_resources(required_packs)
	if resource_status == OK:
		resource_status = game.asset_helper.request_role_resources(["player_kael"])
	while _is_current(game, generation):
		if resource_status in [OK, ERR_BUSY]:
			resource_status = game.asset_helper.poll_role_resources(30000)
		if resource_status == OK:
			break
		if resource_status != ERR_BUSY:
			cancel(game, "The destination's resources could not be prepared. %s Select the saved journey to retry." % game.asset_helper.resource_prewarm_error)
			return
		await game.get_tree().process_frame
	if not _is_current(game, generation):
		return
	if not bool(source.get("direct_data", false)):
		var accepted: Dictionary = game.save_manager.accept_prepared_load(request_id)
		if not bool(accepted.get("ok", false)):
			cancel(game, str(accepted.get("reason", accepted.get("message", "The journey could not be opened."))))
			return
	var claimed: Dictionary = game.journey_continuity.claim_restore(generation)
	if claimed.is_empty():
		return
	game.hud.set_journey_load_applying()
	game.hud.clear_journey_transients(true)
	game._systems["save"]._apply_loaded_journey(claimed.get("data", {}))
	try_finish(game)
func try_finish(game) -> void:
	var staged: Dictionary = game.journey_continuity.restore_request()
	if str(staged.get("phase", "")) != "applying":
		return
	if not game.game_started or not is_instance_valid(game.player) or not is_instance_valid(game.zone_root):
		return
	if game.zone_transition_pending or game.zone_load_request_pending or game.opening_pack_waiting or game.campaign_pack_waiting or not game.pending_player_restore.is_empty():
		return
	if str(game.current_zone_id) != str(staged.get("target_zone", "")):
		return
	var generation: int = int(staged.get("generation", -1))
	var completed: Dictionary = game.journey_continuity.finish_restore(generation)
	if completed.is_empty():
		return
	var source: Dictionary = completed.get("source", {})
	if not bool(source.get("direct_data", false)):
		game.save_manager.finish_load(game, str(completed.get("request_id", "")), true)
	game.journey_arrival_generation = int(completed.get("arrival_generation", 0))
	game.hud.end_journey_load(true)
	game._refresh_tracker()
	game._refresh_equipment_readout()
	game._refresh_journey_models()
	game.call_deferred("_schedule_background_runtime_packs")
	game.call_deferred("_publish_journey_arrival")

func cancel(game, reason: String = "Journey loading cancelled.", present: bool = true, shutdown: bool = false) -> void:
	var staged: Dictionary = game.journey_continuity.restore_request()
	if staged.is_empty() or (str(staged.get("phase", "")) == "applying" and not shutdown):
		return
	var cancelled: Dictionary = game.journey_continuity.cancel_restore(int(staged.get("generation", -1)), reason)
	if cancelled.is_empty():
		return
	if not shutdown:
		print("JOURNEY: load_cancelled destination=%s phase=%s reason=%s" % [str(staged.get("target_zone", "")), str(staged.get("phase", "")), reason])
	game.world_transition.cancel(_transition_epoch)
	game.zone_pack_request_serial += 1
	var source: Dictionary = cancelled.get("source", {})
	if not bool(source.get("direct_data", false)):
		game.save_manager.finish_load(game, str(cancelled.get("request_id", "")), false, "")
	if shutdown:
		return
	game.hud.end_journey_load(false, reason if present else "")
	var paused: bool = bool(cancelled.get("previous_paused", true))
	game.get_tree().paused = paused
	game.audio.set_game_paused(paused)
	if is_instance_valid(game.player):
		game.player.set_transition_locked(false)
	game.input_router.begin_context(str(cancelled.get("previous_input_context", "pause" if paused else "gameplay")))
	game._invalidate_interaction_prompt()
	game._refresh_journey_models()
	game.call_deferred("_persist_story_action")
	if not game.game_started and str(game.opening_startup_metrics.get("phase", "")) != "idle":
		game.call_deferred("_on_launch_accepted")

func begin_arrival(game, reason: String, target: String) -> void:
	if pending(game):
		return
	var view: Dictionary = game.quest_presentation.get_navigation_view_model() if game.quest_presentation != null else {}
	game.journey_arrival_generation = game.journey_continuity.begin_arrival(reason, target, {
		"source_zone": str(game.current_zone_id),
		"promise_signature": Continuity.promise_signature(view)
	})
	game.hud.clear_journey_transients(false)

func publish_arrival(game) -> void:
	if game.journey_arrival_generation <= 0 or pending(game) or game.resource_shutdown_prepared:
		return
	if not game.game_started or game.get_tree().paused or not is_instance_valid(game.player) or game.zone_transition_pending or not game.pending_player_restore.is_empty():
		return
	var view: Dictionary = game.quest_presentation.get_navigation_view_model() if game.quest_presentation != null else {}
	var recap: Dictionary = Journal.recap_model(game.quests, game.story_state, str(game.current_zone_id))
	var model: Dictionary = game.journey_continuity.take_arrival(game.journey_arrival_generation, str(game.current_zone_id), view, recap)
	if not model.is_empty():
		game.journey_arrival_generation = 0
		game.hud.present_journey_return(model)

func _is_current(game, generation: int) -> bool:
	if not is_instance_valid(game) or not game.world_transition.accepts(_transition_epoch) or game.resource_shutdown_prepared:
		return false
	var request: Dictionary = game.journey_continuity.restore_request()
	return int(request.get("generation", -1)) == generation and str(request.get("phase", "")) == "preparing"
