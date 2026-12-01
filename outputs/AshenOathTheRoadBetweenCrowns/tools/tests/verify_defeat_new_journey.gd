extends "res://tools/verify_community_world_input.gd"

## Run in an empty, explicitly isolated XDG_DATA_HOME. Add -- --via-main to
## cover Return to Main Menu before starting the new journey.
const MANUAL := "user://ashen_oath_manual_1.json"
const OLD_ID := "defeat-menu-manual"
const Save = preload("res://scripts/save_manager.gd")

func _initialize() -> void:
	var data_home := OS.get_environment("XDG_DATA_HOME")
	if data_home.is_empty() or not OS.get_user_data_dir().begins_with(data_home.path_join("godot/")) or not DirAccess.get_files_at("user://").is_empty():
		push_error("This test requires a fresh dedicated XDG_DATA_HOME.")
		quit(2)
		return
	_test.call_deferred()

func _test() -> void:
	var seed := {"game_id":"ashen-oath", "version":Save.CURRENT_VERSION, "journey_id":OLD_ID, "slot_name":"Before Kael falls", "zone":"bandit_road", "player_position":[4.5, 0.8, -2.3], "player_health":{"health":37, "max_health":125}, "story_state":{"flags":{"defeat_test_old_road":true}}}
	var file := FileAccess.open(MANUAL, FileAccess.WRITE)
	file.store_string(JSON.stringify(seed))
	file.close()
	var original := FileAccess.get_sha256(MANUAL)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await _frames(8)
	await _button("Continue")
	await _ready("bandit_road")
	if not failures.is_empty():
		quit(1)
		return
	_check(game.save_manager.journey_id == OLD_ID, "The selected manual journey was loaded")
	game.player.take_damage(1000.0)
	await _frames(2)
	_check(paused and game.player.health_component.dead and game.hud.active_menu == "death", "Lethal damage opens the defeat menu")
	var old_root: int = game.get_instance_id()
	if "--via-main" in OS.get_cmdline_user_args():
		await _button("Return to Main Menu")
		await _button("New Game")
	else:
		await _button("Begin a New Journey")
	var limit := Time.get_ticks_msec() + 360000
	while failures.is_empty() and Time.get_ticks_msec() < limit:
		var active := current_scene
		if is_instance_valid(active) and active.get_instance_id() != old_root and active.game_started and active.current_zone_id == "greyfen" and not active.zone_transition_pending and is_instance_valid(active.player) and active.player.can_control:
			game = active
			break
		await process_frame
	if not is_instance_valid(game) or game.get_instance_id() == old_root:
		_fail("No fresh playable Greyfen session followed the keyboard action")
	else:
		_check(game.player.health_component.health > 0 and not game.player.health_component.dead, "Kael is alive at the new opening")
		_check(game.save_manager.journey_id != OLD_ID and not game.save_manager.journey_id.is_empty(), "The new road has its own journey ID")
		_check(not game.story_state.get_flag("defeat_test_old_road", false) and game.quests.is_active("main_road_of_crows"), "Fresh opening objectives replace the defeated journey's story")
		_check(FileAccess.get_sha256(MANUAL) == original, "The existing manual journey is byte-for-byte intact")
		var manual: Dictionary = game.save_manager.list_slots()[0]
		_check(manual.available and manual.summary.journey_id == OLD_ID, "Saved Journeys can still load the previous manual record")
		await _button("Continue to Greyfen")
		var deadline := Time.get_ticks_msec() + 60000
		while failures.is_empty() and not game.opening_startup_metrics.has("first_control_ms") and Time.get_ticks_msec() < deadline:
			await process_frame
		_check(not paused and game.input_router.is_gameplay_context() and game.opening_startup_metrics.has("first_control_ms"), "The prologue hands back normal gameplay input")
		var before: Vector3 = game.player.global_position
		_key(KEY_W, true)
		for frame in 16: await physics_frame
		_key(KEY_W, false)
		var traveled: Vector3 = game.player.global_position - before
		_check(Vector2(traveled.x, traveled.z).length() > 0.1, "Keyboard movement carries Kael into the new village")
		var capture := OS.get_environment("ASHEN_DEFEAT_CAPTURE")
		if not capture.is_empty() and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			_check(root.get_texture().get_image().save_png(capture) == OK, "Saved the native field view")
		print("DEFEAT RETURN zone=", game.current_zone_id, " health=", game.player.health_component.health, " journey=", game.save_manager.journey_id, " manual=", manual.summary.journey_id, " movement=", traveled, " events=", input_events)
	print("DEFEAT NEW JOURNEY ", "PASS" if failures.is_empty() else str(failures))
	if failures.is_empty(): game._handle_quit_request()
	else: quit(1)
