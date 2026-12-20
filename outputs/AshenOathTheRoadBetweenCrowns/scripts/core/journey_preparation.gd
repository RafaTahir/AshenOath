extends RefCounted

const PackWait = preload("res://scripts/core/pack_preparation_wait.gd")

# Only queue the destination and initialize the shared root services here.
# The owner rechecks the generation before it publishes anything to the world.
static func prepare(game: Node, target: String, encounter_packs: Array[String], generation: int, epoch: int) -> String:
	var awaiting_packs := false
	if OS.has_feature("web"):
		game.runtime_packs.quality_preset = str(game.settings.settings.get("quality_preset", "balanced"))
		game.runtime_packs.prioritize_zone(target, encounter_packs)
		if not game.game_started:
			game.runtime_packs.retire_unneeded_packs(game.runtime_packs.required_zone_packs(target, encounter_packs))
		if not game.runtime_packs.zone_packs_ready(target, encounter_packs):
			var queued: bool = game.runtime_packs.request_zone_packs(target, encounter_packs, true)
			if not queued:
				return "The destination could not be downloaded. Your current session remains in place; select the journey to retry."
			awaiting_packs = true
		if not game.game_started and target == "greyfen":
			# The selected save confirms the destination. Finish matching
			# links during the downloads, without accessing any save in JS.
			JavaScriptBridge.eval("window.__ashenOpeningPrograms?.restoreGreyfen();", false)
	if not is_current(game, generation, epoch):
		return ""
	if awaiting_packs:
		game.hud.update_journey_load_progress(target, game.runtime_packs.zone_pack_progress(target, encounter_packs))
	else:
		game.hud.update_journey_load_progress(target, -1.0, "Preparing the recorded journey...")
	await game.get_tree().process_frame
	if not is_current(game, generation, epoch):
		return ""
	# Service scripts and the HUD belong to the root pack. Configure the
	# world and accept the save only after its dependencies have mounted.
	var services_ready: bool = await game.runtime_services.prepare_gameplay_services(is_current.bind(game, generation, epoch))
	if not is_current(game, generation, epoch):
		return ""
	if not services_ready:
		var detail: String = game.runtime_services.preparation_error
		return (detail if detail != "" else "Journey services could not be prepared.") + " Select the saved journey to retry."
	if awaiting_packs:
		var wait := PackWait.new(PackWait.clock_msec(), game.runtime_packs, game.runtime_packs.required_zone_packs(target, encounter_packs))
		while true:
			await game.get_tree().process_frame
			if not is_current(game, generation, epoch):
				return ""
			if game.runtime_packs.zone_packs_ready(target, encounter_packs):
				break
			game.hud.update_journey_load_progress(target, game.runtime_packs.zone_pack_progress(target, encounter_packs))
			if not game.runtime_packs.zone_pack_failures(target, encounter_packs).is_empty():
				return "The destination download stopped. Your current session remains in place; select the journey to retry."
			if wait.stalled(PackWait.clock_msec()):
				break
		if not game.runtime_packs.zone_packs_ready(target, encounter_packs):
			return "The destination took too long to prepare. Your current session remains in place; select the journey to retry."
	return ""

static func is_current(game: Node, generation: int, epoch: int) -> bool:
	if not is_instance_valid(game) or not game.world_transition.accepts(epoch) or game.resource_shutdown_prepared:
		return false
	var request: Dictionary = game.journey_continuity.restore_request()
	return int(request.get("generation", -1)) == generation and str(request.get("phase", "")) == "preparing"
