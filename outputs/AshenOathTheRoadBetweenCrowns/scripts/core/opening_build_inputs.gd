extends RefCounted

const ZoneSceneCatalog = preload("res://scripts/zone_scene_catalog.gd")
const ZoneCompositionRouter = preload("res://scripts/zone_composition_router.gd")
const OPENING_WELL_MESH := "res://assets_external/environment/village/GreyfenWell_Authored.res"

static func scene_paths() -> Array[String]:
	var scene_paths := ZoneSceneCatalog.resource_paths("greyfen", ["gameplay"])
	scene_paths.append_array(ZoneCompositionRouter.resource_paths("greyfen"))
	scene_paths.append_array([
		OPENING_WELL_MESH,
		"res://assets_external/environment/village/GreyfenShrine_Authored.res",
		"res://assets_external/environment/village/GreyfenForge_Authored.res",
	])
	return scene_paths

static func actor_roles(game: Node) -> Array[String]:
	var named_roles: Array[String] = ["player_kael", "sister_anwen"]
	# The kitchen is installed during publication. On touch the first draw
	# can still occupy the GPU when that scene first uploads its textures.
	# Queue the existing C11 scene here. Story ownership stays with the kitchen.
	if OS.has_feature("web") and bool(JavaScriptBridge.eval("window.__ashenOathTouchBrowser === true", true)):
		named_roles.append("saga_nessa")
	for actor_id in game.OPENING_NAMED_ACTOR_IDS:
		named_roles.append(game._role_for_interactable(actor_id))
	return named_roles

static func request_environment(helper: Node) -> String:
	helper.begin_resource_attempt()
	helper.set_zone_scope("greyfen")
	if helper.request_resource_paths(scene_paths()) != OK:
		return "Greyfen's authored scene could not be prepared. %s Select Retry to try again." % helper.resource_prewarm_error
	if helper.request_environment_resources(["opening"]) != OK:
		return "Greyfen's environment could not be prepared. %s Select Retry to try again." % helper.resource_prewarm_error
	return ""

# Use idle download frames for already mounted actors. is_ready only
# follows a successful mount, including the actor's shared dependencies.
# A late owner stays in the list for the normal full-readiness pass.
static func request_mounted_actor(helper: Node, packs: Node, remaining: Array[String]) -> Error:
	if packs == null or remaining.is_empty():
		return OK
	for index in remaining.size():
		var role := remaining[index]
		if not packs.is_ready(packs.actor_pack(role)):
			continue
		var result: Error = helper.request_role_resources([role])
		if result == OK:
			remaining.remove_at(index)
		return result
	return OK

static func request_characters(helper: Node, prop_paths: Array, remaining: Array[String]) -> String:
	if helper.request_resource_paths(prop_paths) != OK:
		return "Greyfen's opening props could not be prepared. Select New Game to retry."
	if not remaining.is_empty() and helper.request_role_resources(remaining) != OK:
		return "Greyfen's opening characters could not be prepared. Select New Game to retry."
	return ""
