extends SceneTree

## Mount the shipped director, camera, router and HUD together. No player save
## is opened. Router tests inject platform events through the real viewport.
const Direction = preload("res://scripts/views/novel/cinematic_direction.gd")
const Router = preload("res://scripts/input_router.gd")
const Rig = preload("res://scripts/camera_controller.gd")
const Hud = preload("res://scripts/hud.gd")
const Story = preload("res://scripts/story_state.gd")
const Scenes = preload("res://scripts/views/novel/novel_scenes.gd")
const Area = preload("res://scripts/interactable.gd")
const Settings = preload("res://scripts/settings_manager.gd")
const Crow = preload("res://scripts/views/novel/painted_crow.gd")

class Player extends CharacterBody3D:
	var can_control := true
	var transition_locked := false
	var health_component := {"dead": false}
	var animation_driver: Node
	var visual_root := Node3D.new()

class Audio extends Node:
	var is_paused := false
	func set_game_paused(value: bool) -> void: is_paused = value
	var heard: Array[Vector3] = []
	func play_spatial_event(_cue: String, origin: Vector3, _listener: Vector3, _distance: float, _cooldown: float, _pitch: float) -> void: heard.append(origin)

class Host extends Node:
	var player := Player.new()
	var hud := Hud.new()
	var input_router := Router.new()
	var camera_rig := Rig.new()
	var story_state := Story.new()
	var audio := Audio.new()
	var zone_root := Node3D.new()
	var current_zone_id := "old_mill"
	var quests := preload("res://scripts/quest_manager.gd").new()
	var story_save_pending := false
	var writes := 0
	func _resume_game() -> void:
		get_tree().paused = false
		get_viewport().disable_3d = false
		audio.set_game_paused(false)
		input_router.set_gameplay_context()
	func _persist_story_action() -> void:
		if story_save_pending: writes += 1
		story_save_pending = false
	var zone_transition_pending := false
	var zone_load_request_pending := false
	var pending_player_restore := {}
	var danger := false
	var loading := false
	func _story_has_active_combat() -> bool: return danger
	func _journey_load_pending() -> bool: return loading

class Layer extends Node:
	var game: Host

class StationLayer extends Scenes:
	# The sector builder is outside this fixture. Its source data, validator,
	# interaction, timers, receipts and handoff are all the shipped methods.
	func refresh() -> void: turns.clear()

var game := Host.new()
var layer := Layer.new()
var site := Marker3D.new()
var settings := Settings.new()
var failures: Array[String] = []
var checks := 0
var callbacks := 0
var coat := MeshInstance3D.new()
var hidden_bow := MeshInstance3D.new()
var resident := MeshInstance3D.new()

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.add_child(game)
	for node: Node in [game.player, game.audio, game.story_state, game.input_router, game.hud, game.camera_rig, game.zone_root, game.quests]:
		game.add_child(node)
	game.player.add_child(game.player.visual_root)
	coat.mesh = BoxMesh.new()
	coat.layers = 5
	game.player.visual_root.add_child(coat)
	hidden_bow.layers = 12
	hidden_bow.hide()
	coat.add_child(hidden_bow)
	resident.layers = 9
	game.zone_root.add_child(resident)
	var collision := CollisionShape3D.new()
	collision.shape = CapsuleShape3D.new()
	game.player.add_child(collision)
	game.input_router.settings_manager = settings
	game.camera_rig.setup(game.player, game.input_router)
	game.camera_rig.set_process(false)
	game.camera_rig.set_physics_process(false)
	game.hud.set_input_source(game.input_router)
	game.hud.prepare_gameplay_ui()
	game.hud.hide_menus()
	game.input_router.set_gameplay_context()
	layer.game = game
	game.zone_root.add_child(layer)
	game.zone_root.add_child(site)
	site.position = Vector3(0.8, 0.0, -0.7)
	site.rotate_y(0.49)
	_check(not _start(), "Older editions keep immediate player control")
	game.story_state.set_flag("novel_edition", 1)
	game.danger = true
	_check(not _start(), "An active threat suppresses the prelude")
	game.danger = false
	var state_before := game.story_state.save_state().duplicate(true)
	var previous_orbit := [game.camera_rig.yaw, game.camera_rig.pitch, game.camera_rig.distance]
	var hud_input := game.hud.is_processing_input()
	var hud_unhandled := game.hud.is_processing_unhandled_input()
	var hud_visible := game.hud.hud_root.visible
	_check(_start(), "A validated in-world scene opens")
	var film := _active()
	if film == null:
		_complete()
		return
	_check(not _start(), "Repeated interaction cannot stack scenes")
	_check(film.camera == game.camera_rig.camera and root.get_camera_3d() == film.camera, "The existing camera stays current")
	_check(not paused and game.input_router.get_context() == "cinematic", "Direction captures controls while the world runs")
	_check(coat.layers == 0 and hidden_bow.layers == 0 and game.player.is_visible_in_tree() and coat.visible and not hidden_bow.visible and not collision.disabled, "Only avatar rendering is masked; collision and existing visibility are preserved")
	_check(resident.layers == 9, "Nearby cast and companion geometry keep their original render layers")
	var arrow := MeshInstance3D.new()
	arrow.layers = 7
	coat.add_child(arrow)
	_check(arrow.layers == 0, "Equipment attached during an insert inherits the foreground mask")
	_check(film._stage.global_transform.is_equal_approx(site.global_transform), "The stage inherits the actual station transform")
	_check(root.gui_get_focus_owner().name == "CinematicPause", "Pause receives default focus")
	_check(film._composition.subject == film._stage.find_child("MillFloor", true, false), "The lens resolves the staged marker")
	_check(game.audio.heard.size() == 1 and game.audio.heard.front().is_equal_approx(film._composition.focus), "The first sound comes from the framed contact")
	_key(KEY_ESCAPE)
	_check(paused and film.paused and game.audio.is_paused, "Escape pauses the world, shot and audio")
	var clock := film.elapsed
	film._process(2.2)
	_check(is_equal_approx(clock, film.elapsed), "Paused presentation holds its clock")
	_joy(JOY_BUTTON_A)
	_check(not paused and not game.audio.is_paused, "Controller Confirm resumes focused Pause")
	film.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(paused and film.paused, "Focus loss honors the pause preference")
	_key(KEY_ESCAPE)
	_key(KEY_RIGHT)
	_check(root.gui_get_focus_owner().name == "CinematicSkip", "Directional input reaches Skip")
	_joy(JOY_BUTTON_A)
	film.skip()
	await process_frame
	_check(_active() == null and callbacks == 1, "Repeated Skip releases exactly one action")
	_check(coat.layers == 5 and hidden_bow.layers == 12 and arrow.layers == 7 and not hidden_bow.visible, "Skip restores the authored layers for the body and every attachment")
	_check(game.input_router.is_gameplay_context() and previous_orbit == [game.camera_rig.yaw,game.camera_rig.pitch,game.camera_rig.distance], "Skip restores input and the original orbit")
	_check(hud_visible == game.hud.hud_root.visible and hud_input == game.hud.is_processing_input() and hud_unhandled == game.hud.is_processing_unhandled_input(), "Skip restores prior HUD visibility and processing")
	_check(_start(), "Scene can reopen after a completed handoff")
	film = _active()
	film._process(6.0)
	_check(film.shot_index == 1 and film._composition.subject.name == "LoadedHand", "The clock moves to the live contact mark")
	film._process(6.0)
	await process_frame
	_check(callbacks == 2 and _active() == null, "Natural completion releases one action")
	_check(game.story_state.save_state() == state_before, "Looking and skipping preserve every durable fact")
	game.story_state.set_flag("novel_step_willow_frame", 2)
	_check(Direction.play(layer, "willow_frame", 2, "before", site), "The shared work of carrying Oren opens")
	film = _active()
	_check(coat.layers == 5 and film._shots[0].include_player, "Kael stays visible when he is an authored bearer")
	film._process(6.0)
	_check(coat.layers == 0, "The following detail can exclude Kael without changing his actor")
	film.skip()
	_check(coat.layers == 5 and Direction.Composition.includes_player({"subject":"player"}), "Player targets and returns keep the actual avatar")
	await process_frame
	await _touch_and_safety()
	await _station_handoff()
	await _painted_crow()
	game.free()
	settings.free()
	await process_frame
	_complete()

func _touch_and_safety() -> void:
	settings.settings["reduced_motion"] = true
	settings.settings["pause_on_focus_loss"] = false
	_check(_start(), "Reduced-motion scene opens")
	var film := _active()
	var fixed := film.camera.global_transform
	await process_frame
	await process_frame
	var cap: Rect2 = film._controls.caption_panel.get_global_rect()
	var canvas := root.get_visible_rect()
	_check(cap.size.y < canvas.size.y * 0.25 and cap.position.y > canvas.size.y * 0.65 and canvas.encloses(cap), "A one-line caption stays in its safe lower third")
	var desktop: Dictionary = game.hud.state._display_metrics
	var short_caption: String = film._controls.caption.text
	settings.settings["subtitle_scale"] = 1.5
	game.hud.state._display_metrics = {"width":360, "height":640, "revision":9, "coarse_pointer":true}
	film._controls.set_caption("The crowd leaves the open stool for the reader. The older copy stays on the far side of the table.")
	var wrapped: Rect2 = film._controls.caption_panel.get_global_rect()
	_check(canvas.encloses(wrapped) and wrapped.size.y > cap.size.y and wrapped.position.y > film._controls.bar.get_global_rect().end.y, "Large wrapped subtitles fit the mobile safe area below the controls")
	settings.settings["subtitle_scale"] = 1.0
	game.hud.state._display_metrics = desktop
	film._controls.set_caption(short_caption)
	await process_frame
	_mouse_click(film._controls.pause_button)
	_check(paused and film.paused, "Clicking Pause holds the same timeline")
	_mouse_click(film._controls.pause_button)
	_check(not paused and not film.paused, "Clicking Resume continues without advancing the cut")
	var first_caption: String = film._controls.caption.text
	film._process(5.0)
	_check(film.shot_index == 1 and film._controls.caption.text != first_caption and film.camera.global_transform.is_equal_approx(fixed), "Reduced motion changes captions without moving to the insert")
	film.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(not film.paused and film._reduced and fixed.is_equal_approx(film.camera.global_transform), "Reduced motion holds camera steady and focus-loss setting is respected")
	await process_frame
	await _touch(film.find_child("CinematicSkip", true, false), true)
	_check(_active() == film, "A touch drag cancels its pending skip")
	await _touch(film.find_child("CinematicPause", true, false), false)
	_check(paused and film.paused, "Touch Pause holds the timeline")
	await _touch(film.find_child("CinematicSkip", true, false), false)
	await process_frame
	_check(callbacks == 3 and not paused and game.input_router.is_gameplay_context(), "Touch Skip from Pause releases exactly one action")
	for interruption: String in ["danger", "death", "travel", "restore", "new_menu", "superseded_camera"]:
		_check(_start(), "Start interruptible film for " + interruption)
		film = _active()
		match interruption:
			"danger": game.danger = true
			"death": game.player.health_component.dead = true
			"travel": game.zone_transition_pending = true
			"restore": game.loading = true
			"new_menu", "superseded_camera":
				game.input_router.begin_context("pause")
				paused = true
				game.hud.show_pause_menu()
				if interruption == "superseded_camera":
					game.camera_rig._dialogue_frame_key = "two_shot"
		if interruption in ["travel", "restore"]: film.skip()
		else: film._process(0.016)
		await process_frame
		_check(_active() == null and callbacks == 3, "Interrupted action cannot proceed: " + interruption)
		_check(coat.layers == 5 and hidden_bow.layers == 12, "Interrupted visuals release Kael: " + interruption)
		if interruption in ["new_menu", "superseded_camera"]:
			_check(paused and game.input_router.get_context() == "pause", "External pause retains its ownership")
			_check(game.hud.menu_layer.visible and not game.hud.hud_root.visible, "The real pause surface keeps gameplay chrome hidden when the director retires")
			if interruption == "superseded_camera":
				_check(game.camera_rig._dialogue_frame_key == "two_shot", "New camera owner survives stale director retirement")
				game.camera_rig.release_dialogue_frame()
			paused = false
			game.hud.hide_menus()
			game.input_router.set_gameplay_context()
			_check(game.hud.hud_root.visible, "Closing the new modal restores ordinary gameplay chrome")
		game.danger = false
		game.player.health_component.dead = false
		game.zone_transition_pending = false
		game.loading = false
	_check(_start(), "A paused shot can yield to travel")
	film = _active()
	film.set_paused(true)
	game.input_router.begin_context("transition")
	film._process(0.016)
	await process_frame
	_check(not paused and not game.audio.is_paused and callbacks == 3 and game.input_router.get_context() == "transition", "Travel retains input and releases the outgoing director's pause")
	game.input_router.set_gameplay_context()
	_check(_start(), "A working sector starts its final shot")
	layer.queue_free()
	await process_frame
	await process_frame
	_check(callbacks == 3 and game.input_router.is_gameplay_context() and game.camera_rig._dialogue_return.is_empty(), "Retiring a sector releases views and discards its pending action")
	_check(coat.layers == 5 and hidden_bow.layers == 12, "Sector retirement restores player geometry to its original render layers")

func _station_handoff() -> void:
	var director := Node.new()
	director.name = "StoryActivities"
	game.zone_root.add_child(director)
	var story := StationLayer.new()
	story.name = Scenes.LAYER
	story.game = game
	story.owner_director = director
	director.add_child(story)
	var station := Area.new()
	game.zone_root.add_child(station)
	game.quests.load_quests("res://data/quests.json")
	game.quests.configure_campaign_revision(2, true)
	for id: String in ["tor_wrist", "two_doors"]:
		var scene: Dictionary = {}
		for act in range(1, 5):
			for row: Dictionary in Scenes._book(act):
				if str(row.id) == id: scene = row
		var index := 0 if id == "tor_wrist" else 1
		var beat: Dictionary = scene.beats[index]
		var quest: String = Scenes.Edition.owning_quest(id)
		game.quests.unlocked[quest] = true
		game.quests.start_quest(quest)
		for receipt: Array in scene.when.get("objectives", []):
			game.quests.complete_objective(receipt[0], receipt[1])
		game.current_zone_id = beat.zone
		story.zone = beat.zone
		story.turns[id] = {"index":index, "beat":beat, "scene":scene}
		station.setup("novel_%s_%d" % [id, index], "novel", beat.prompt)
		story.stations[station.interaction_id] = station
		game.story_state.set_flag("novel_step_" + id, index)
		Scenes.use_station(game, station)
		var film := story.get_node_or_null("CinematicDirection") as Direction
		if id == "tor_wrist":
			_check(film != null and story.pending.is_empty() and game.writes == 0, "Use at the mill opens performance before any work or receipt")
			if film == null: return
			film.skip()
			game.player.position = Vector3(9, 0, 0)
			await process_frame
			_check(story.pending.is_empty() and game.story_state.get_flag("novel_step_" + id) == index, "Moving beyond reach during the handoff invalidates the original request")
			game.player.position = Vector3.ZERO
			Scenes.use_station(game, station)
			film = story.get_node_or_null("CinematicDirection") as Direction
			if film == null:
				_check(false, "Returning to the same station should restore its validated prelude")
				return
			film.skip()
			await process_frame
		_check(not story.pending.is_empty() and game.story_state.get_flag("novel_step_" + id) == index, "The station hands control to the player at " + id)
		story._physics_process(5.0)
		var work = story.manual_work
		_check(work != null and game.story_state.get_flag("novel_step_" + id) == index, "Waiting at a station cannot advance its receipt")
		if work == null: return
		if id == "tor_wrist":
			await process_frame
			await process_frame
			var choose_right: Button = work.controls.buttons.right
			await _touch(choose_right, true)
			_check(work.model.contact == 0, "Dragging away and lifting over the rescue button leaves the grip unchanged")
			var before_cancel: int = work.model.contact
			await _touch(work.controls.buttons.left, false, true)
			_check(work.model.contact == before_cancel, "A canceled platform touch cannot choose a grip")
			await _touch(choose_right, false)
			_check(work.model.contact == 1 and work.model.step == 0, "A fresh tap after an interrupted touch chooses one grip")
		for grip: Dictionary in beat.work_steps:
			var left_support := int(grip.support) < 0
			work._command("right" if left_support else "left")
			work._command("use")
			_check(game.story_state.get_flag("novel_step_" + id) == index, "A slipping grip can be recovered before committing")
			work._command("left" if left_support else "right")
			work._command("use")
		_check(game.story_state.get_flag("novel_step_" + id) == index + 1 and game.story_save_pending, "Only the completed player action queues its receipt for " + id)
		if id == "two_doors":
			film = story.get_node_or_null("CinematicDirection") as Direction
			_check(film != null and film.phase == "after", "The burial doors appear only after the real receipt")
			if film != null: film.skip()
		await process_frame
	_check(game.writes == 2, "Exactly the two completed actions requested a durable save")

func _painted_crow() -> void:
	var desktop := {"width":1280, "height":720, "revision":20}
	var short_screen := {"width":568, "height":320, "inset_left":18, "inset_right":12, "inset_bottom":8, "coarse_pointer":true, "revision":21}
	game.hud.state._display_metrics = desktop
	_check(Crow.present(game), "The prologue opens from a new novel journey")
	var card := game.get_node("PaintedCrowMemory") as Crow
	await process_frame
	var usual := card.subtitle.get_theme_font_size("font_size")
	settings.settings["subtitle_background_opacity"] = 0.25
	settings.changed.emit(settings.settings)
	_check(is_equal_approx(card.backdrop.bg_color.a, 0.25), "The opening uses the chosen subtitle backdrop")
	settings.settings["subtitle_scale"] = 1.5
	settings.settings["high_contrast"] = true
	settings.changed.emit(settings.settings)
	await process_frame
	_check(card.subtitle.get_theme_font_size("font_size") == roundi(usual * 1.5) and card.backdrop.bg_color.a > 0.95, "The opening honors large captions and high contrast immediately")
	await _crow_still("desktop")
	game.hud.state._display_metrics = short_screen
	if not OS.get_environment("ASHEN_CROW_CAPTURE_DIR").is_empty():
		root.size = Vector2i(568, 320)
	for index in Crow.CAPTIONS.size():
		await process_frame
		await process_frame
		var metrics := Crow.Layout.resolve(root.get_visible_rect().size, short_screen, 1.5, "touch")
		var safe: Rect2 = metrics.safe_rect
		_check(card.cursor == index and card.subtitle.text == Crow.CAPTIONS[index][1] and card.next.text == Crow.VERBS[index], "The authored caption and action stay together on card %d" % index)
		_check(card.subtitle.get_theme_font_size("font_size") == metrics.fonts.body and card.next.get_theme_font_size("font_size") == metrics.fonts.button, "Card %d keeps the chosen short-screen font sizes" % index)
		_check(safe.encloses(card.reader.get_global_rect()) and safe.encloses(card.next.get_global_rect()) and safe.encloses(card.skip.get_global_rect()) and not card.reader.get_global_rect().intersects(card.next.get_global_rect()), "Card %d keeps its caption and actions inside the inset screen" % index)
		_check(card.image.size.y >= safe.size.y * 0.2 and not card.image.get_global_rect().intersects(card.reader.get_global_rect()), "Card %d leaves the crow visible beside its text" % index)
		_check(not card.reader.get_v_scroll_bar().visible and card.reader.get_global_rect().encloses(card.subtitle.get_global_rect()), "Card %d displays its complete large caption in short landscape" % index)
		if index == 2:
			await _crow_still("short")
			var portrait := {"width":320, "height":568, "coarse_pointer":true, "revision":22}
			game.hud.state._display_metrics = portrait
			if not OS.get_environment("ASHEN_CROW_CAPTURE_DIR").is_empty():
				root.size = Vector2i(320, 568)
			await process_frame
			await process_frame
			_check(card.reader.get_v_scroll_bar().visible, "Rotation exposes a scrollable reader for the longest card")
			var rotated_safe: Rect2 = Crow.Layout.resolve(root.get_visible_rect().size, portrait, 1.5, "touch").safe_rect
			_check(rotated_safe.encloses(card.next.get_global_rect()) and rotated_safe.encloses(card.skip.get_global_rect()) and rotated_safe.encloses(card.reader.get_global_rect()), "The caption and both actions stay reachable after a live rotation")
			_joy(JOY_BUTTON_DPAD_DOWN)
			_check(card.reader.scroll_vertical > 0, "The D-pad reads further into the caption without advancing the story")
			for line in 12: _key(KEY_DOWN)
			await process_frame
			_check(card.reader.scroll_vertical > 0 and card.subtitle.get_global_rect().end.y <= card.reader.get_global_rect().end.y + 1, "Directional input reveals the final line at the same reading size")
			_check(root.gui_get_focus_owner() == card.next and card.cursor == index, "Reading the remaining lines keeps Advance focused on this card")
			game.hud.state._display_metrics = short_screen
			if not OS.get_environment("ASHEN_CROW_CAPTURE_DIR").is_empty():
				root.size = Vector2i(568, 320)
			await process_frame
			await process_frame
		if index % 2 == 0: _key(KEY_ENTER)
		else: _joy(JOY_BUTTON_A)
	await process_frame
	_check(game.story_state.get_flag("novel_prologue_presentation") == "witnessed" and not paused and game.input_router.is_gameplay_context(), "Keyboard and controller can finish the entire memory and return to Greyfen")
	game.story_state.set_flag("novel_prologue_closed", false)
	game.story_state.set_flag("novel_prologue_cursor", 0)
	Crow.present(game)
	card = game.get_node("PaintedCrowMemory") as Crow
	await process_frame
	_key(KEY_RIGHT)
	_check(root.gui_get_focus_owner() == card.skip, "The second action stays reachable after reflow")
	_key(KEY_ENTER)
	await process_frame
	_check(game.story_state.get_flag("novel_prologue_presentation") == "skipped" and not paused, "Continue to Greyfen preserves the skip receipt")

func _crow_still(id: String) -> void:
	var directory := OS.get_environment("ASHEN_CROW_CAPTURE_DIR")
	if directory.is_empty(): return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.resize(root.size.x, root.size.y, Image.INTERPOLATE_LANCZOS)
	_check(image.save_png(directory.path_join(id + ".png")) == OK, "Capture " + id)

func _active() -> Direction:
	return layer.get_node_or_null("CinematicDirection") as Direction

func _start() -> bool:
	return Direction.play(layer, "tor_wrist", 0, "before", site, _continue)

func _continue() -> void:
	callbacks += 1

func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event, true)

func _joy(code: JoyButton) -> void:
	for down: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = code
		event.pressed = down
		root.push_input(event, true)

func _mouse_click(button: Button) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = button.get_global_rect().get_center()
		event.global_position = event.position
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)

func _touch(button: Button, drag: bool, canceled: bool = false) -> void:
	var position := root.get_final_transform() * button.get_global_rect().get_center()
	for down: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = position
		event.pressed = down
		event.canceled = canceled and not down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame
		if down and drag:
			var move := InputEventScreenDrag.new()
			move.position = position + Vector2.UP * 82.0
			Input.parse_input_event(move)
			Input.flush_buffered_events()
			await process_frame

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error(label)

func _complete() -> void:
	print("CINEMATIC DIRECTION: ", checks, " checks, ", failures.size(), " failures")
	quit(0 if failures.is_empty() else 1)
