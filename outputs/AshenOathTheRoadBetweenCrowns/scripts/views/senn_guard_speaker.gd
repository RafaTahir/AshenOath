extends RefCounted

const DialoguePage = preload("res://scripts/views/dialogue_page_performance.gd")
const SCENE := "soldiers_stand_down"
const PLACE := "The roadside checkpoint"

static func local_speaker(game) -> Node3D:
	if str(game.current_zone_id) != "bandit_road" or not is_instance_valid(game.zone_root) or not is_instance_valid(game.player):
		return null
	var nearest: Node3D
	var nearest_squared := INF
	for guard in game.active_enemies:
		if not is_instance_valid(guard) or guard.get_meta("senn_guard", false) != true:
			continue
		if guard.dead or not guard.resolved_nonlethal or not game.zone_root.is_ancestor_of(guard):
			continue
		var supplied := {"speaker_actor_id": guard.get_instance_id()}
		if DialoguePage.resolve_actor(game.zone_root, game.player, supplied, "soldier", {}) != guard:
			continue
		var distance_squared: float = guard.global_position.distance_squared_to(game.player.global_position)
		if distance_squared < nearest_squared and _has_visible_body(guard):
			nearest = guard
			nearest_squared = distance_squared
	return nearest

static func _has_visible_body(guard) -> bool:
	var driver = guard.animation_driver
	if not is_instance_valid(driver) or not driver.is_valid() or not driver.character_root.is_visible_in_tree():
		return false
	for mesh: MeshInstance3D in driver.character_root.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh != null and mesh.is_visible_in_tree() and mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			return true
	return false

static func project(content: Dictionary, soldier: Node3D, basis: String) -> Dictionary:
	var result := content.duplicate(true)
	if not is_instance_valid(soldier):
		var observation := "The way to Senn’s command table is open."
		match basis:
			"muster": observation = "Kael brought the muster roll to the checkpoint. " + observation
			"deliveries": observation = "Kael brought word of the two household deliveries in Greyfen. " + observation
		result.name = PLACE
		result.greeting = observation
		result.fallback_text = observation
		result.lines = []
		result.pages = [{"scene_id": SCENE, "speaker": PLACE, "speaker_id": "narrator", "text": observation,
			"beat": "greeting", "line_id": "senn_checkpoint_unattended_" + basis, "voice_take": ""}]
		return result
	for page: Dictionary in result.get("pages", []):
		var performance: Dictionary = page.get("performance", {})
		match str(page.get("speaker_id", "")):
			"soldier":
				page.speaker_actor_id = soldier.get_instance_id()
				performance.framing = "authored_close"
			"player", "kael":
				performance.framing = "authored_two_shot"
			"the_soldiers_at_the_road", "narrator":
				page.speaker = PLACE
				page.speaker_id = "narrator"
				performance.framing = "authored_two_shot"
		page.performance = performance
	return result
