extends RefCounted

## Start from a fresh root so the defeated player's world, services and pending
## callbacks retire together. SaveManager keeps file-backed journeys on disk.
static func restart_after_defeat(host: Node) -> void:
	var tree := host.get_tree()
	var scene := load(host.scene_file_path) as PackedScene
	if scene == null:
		host.hud.post_notice("The opening could not be prepared. Your recorded journeys are still available.", "error")
		return
	var fresh := scene.instantiate()
	fresh.connect("session_started", Callable(fresh, "_new_game"), CONNECT_DEFERRED | CONNECT_ONE_SHOT)
	host.hud.show_startup_loading("Beginning a new journey…")
	await retire(host)
	tree.change_scene_to_node(fresh)

static func retire(host: Node) -> bool:
	var tree := host.get_tree()
	tree.paused = true
	host.prepare_resource_shutdown()
	# Loading coroutines and retired render hierarchies must finish while the
	# old services and resource anchors are still alive.
	for frame in range(ZoneResidencyService.ZONE_RETIRE_FRAMES + 2):
		await tree.process_frame
	var deadline := Time.get_ticks_msec() + 5000
	while host.pending_zone_retirements > 0 and Time.get_ticks_msec() < deadline:
		await tree.process_frame
	var clean: bool = host.pending_zone_retirements == 0
	if not clean: push_error("Session shutdown: zone retirement did not finish")
	host.finalize_resource_shutdown()
	for frame in range(3):
		await tree.process_frame
	RenderingServer.force_sync()
	return clean
