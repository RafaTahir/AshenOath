extends Node3D

## Presentation lives under the published sector. Movement, choices and durable
## receipts stay with the original interaction. No timeline state goes to disk.
const PACE_SETTING := "advance_cinematic_captions_manually"
const SourceText = preload("res://scripts/source_text.gd")
const Catalog = preload("res://scripts/core/novel/cinematic_catalog.gd")
const Composition = preload("res://scripts/views/novel/cinematic_shot.gd")
const StillFrame = preload("res://scripts/views/novel/cinematic_still_frame.gd")
const Controls = preload("res://scripts/views/novel/cinematic_controls.gd")

var scene_id := ""
var _history_title := ""
var beat_index := -1
var phase := ""
var shot_index := -1
var elapsed := 0.0
var paused := false
var camera: Camera3D
var _layer: Node
var _game: Node
var _zone: Node3D
var _site: WeakRef
var _station_transform := Transform3D.IDENTITY
var _shots: Array
var _source: GDScript
var _stage: Node3D
var _composition: Composition
var _still: StillFrame
var _controls: Controls
var _continuation: Callable
var _reduced := false
var _player_paced := false
var _awaiting_advance := false
var _reading_time_left := 0.0
var _closed := false
var _hud_input := false
var _hud_unhandled := false
var _hud_visible := false

static func _on_first_road(game: Node) -> bool:
	return is_instance_valid(game) and game.current_zone_id in ["greyfen", "wychwood"] \
		and is_instance_valid(game.quests) and game.quests.is_active("main_road_of_crows")

static func play(layer: Node, id: String, index: int, when: String, site: Node3D, continue_action: Callable = Callable(), history_title: String = "") -> bool:
	if not is_instance_valid(layer) or not layer.is_inside_tree() or layer.get_node_or_null("CinematicDirection") != null: return false
	var game: Node = layer.game
	if not is_instance_valid(game) or not is_instance_valid(game.story_state): return false
	# The first road keeps its work, responses and normal result text. The
	# caller continues immediately when there is no automatic shot to play.
	if _on_first_road(game): return false
	var entry := Catalog.resolve(id, index, when, game.story_state)
	return _play_entry(layer, game, id, index, when, site, entry, continue_action, history_title)

## A completed world interaction can offer a single arrangement at its actual
## site. It shares the ordinary direction, caption controls and camera handback.
static func play_arrangement(layer: Node, game: Node, id: String, site: Node3D, shot: Dictionary, history_title: String) -> bool:
	if shot.get("site_arrangement") == null or (id == "rook_north_road_loaf" and _on_first_road(game)): return false
	return _play_entry(layer, game, id, 0, "after", site, {"shots":[shot]}, Callable(), history_title)

## The landmark already exists in the world. The stage supplies only its camera origin.
static func look_at_landmark(layer: Node, game: Node, id: String, landmark: Node3D, shot: Dictionary, title: String) -> bool:
	return play_landmark_sequence(layer, game, id, 0, landmark, [shot], title)

static func play_landmark_sequence(layer: Node, game: Node, id: String, part: int, landmark: Node3D, shots: Array, title: String, continue_action := Callable()) -> bool:
	return _play_entry(layer, game, id, part, "inspect", landmark, {"shots": shots}, continue_action, title)

static func _play_entry(layer: Node, game: Node, id: String, index: int, when: String, site: Node3D, entry: Dictionary, continue_action: Callable, history_title: String) -> bool:
	if not is_instance_valid(layer) or not layer.is_inside_tree() or layer.get_node_or_null("CinematicDirection") != null: return false
	if not is_instance_valid(game) or not is_instance_valid(game.story_state) or not is_instance_valid(site) or not site.is_inside_tree(): return false
	var shots: Array = entry.get("shots", [])
	if shots.is_empty() or game.get_tree().paused or not is_instance_valid(game.zone_root): return false
	if not game.zone_root.is_ancestor_of(site) or not game.zone_root.is_ancestor_of(layer) or site.is_queued_for_deletion(): return false
	if not _safe(game) or not game.input_router.is_gameplay_context(): return false
	if not is_instance_valid(game.camera_rig) or not is_instance_valid(game.camera_rig.camera) or not is_instance_valid(game.hud): return false
	if entry.get("speaker_reaction", false) and not Composition.prepare_speaker_reaction(game.zone_root, site, shots[0]): return false
	var arrangement = shots[0].get("site_arrangement")
	if arrangement != null:
		if not arrangement.bind_site(game, site, shots[0]): return false
		if arrangement.has_method("followup_shots"):
			shots = shots + arrangement.followup_shots()
	var direction := new()
	direction.name = "CinematicDirection"
	direction.process_mode = Node.PROCESS_MODE_ALWAYS
	direction._game = game
	direction._layer = layer
	direction._zone = game.zone_root
	direction._site = weakref(site)
	direction._station_transform = site.global_transform
	direction._continuation = continue_action
	direction._shots = shots
	if id in Catalog.SIGNATURE or id in Catalog.SHORT:
		direction._source = Catalog.provider(id)
	direction.scene_id = id
	direction._history_title = history_title
	direction.beat_index = index
	direction.phase = when
	direction.camera = game.camera_rig.camera
	layer.add_child(direction)
	direction._begin()
	return true

static func _safe(game: Node) -> bool:
	if not is_instance_valid(game.player) or not is_instance_valid(game.input_router): return false
	if not game.player.can_control or game.player.transition_locked or game.player.health_component.dead: return false
	if game.zone_transition_pending or game.zone_load_request_pending or not game.pending_player_restore.is_empty() or game._journey_load_pending(): return false
	return not game._story_has_active_combat()

func _begin() -> void:
	var hud: CanvasLayer = _game.hud
	_hud_input = hud.is_processing_input()
	_hud_unhandled = hud.is_processing_unhandled_input()
	_hud_visible = is_instance_valid(hud.hud_root) and hud.hud_root.visible
	hud.set_process_input(false)
	hud.set_process_unhandled_input(false)
	if is_instance_valid(hud.hud_root): hud.hud_root.hide()
	var router: Node = _game.input_router
	if router.settings_manager != null:
		var settings: Dictionary = router.settings_manager.settings
		_reduced = bool(settings.get("reduced_motion", false))
		_player_paced = bool(settings.get(PACE_SETTING, false))
	if _reduced: _still = StillFrame.new(scene_id, beat_index, _shots)
	router.begin_context("cinematic")
	_game.camera_rig.begin_story_frame("cinematic")
	_controls = Controls.new()
	add_child(_controls)
	_controls.build(hud, router)
	_controls.toggle_requested.connect(_toggle_pause)
	_controls.skip_requested.connect(skip)
	_controls.advance_requested.connect(_advance_caption)
	_controls.pace_requested.connect(_toggle_caption_pace)
	_controls.set_pacing(_player_paced)
	_next_shot()

func _next_shot() -> void:
	_reading_time_left = 0.0
	_awaiting_advance = false
	_controls.offer_advance(false)
	if not _reduced:
		_clear_shot()
	elif _still.stage_index < 0:
		_clear_stage()
	shot_index += 1
	elapsed = 0.0
	if shot_index >= _shots.size():
		_finish(true)
		return
	var site := _site.get_ref() as Node3D
	if not is_instance_valid(_stage):
		_stage = Node3D.new()
		_stage.name = "CinematicStage"
		_stage.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(_stage)
		_stage.global_transform = _station_transform
		var pose_index := _still.stage_index if _reduced and _still.stage_index >= 0 else shot_index
		var arrangement = _shots[pose_index].get("site_arrangement")
		if arrangement != null:
			arrangement.dress(_stage)
		elif _source != null:
			_source.apply(_layer, scene_id, beat_index, phase, pose_index, _stage)
	else:
		_stage.process_mode = Node.PROCESS_MODE_PAUSABLE
	var shot: Dictionary = _shots[shot_index]
	_progress(0.0)
	if _composition == null:
		_composition = Composition.new()
		var view := _still.compose(_game, site, _stage, _composition) if _reduced else shot
		_composition.mask_foreground_player(_game.player, view)
		_composition.compose(_game, site, _stage, view, _reduced)
	var caption := str(shot.get("caption", ""))
	_controls.set_caption(caption)
	if not caption.is_empty() and not _history_title.is_empty() and _game.hud.has_method("record_scene_caption"):
		var source_id := "scene:%s:%d:%s:%d" % [scene_id, beat_index, phase, int(shot.get("history_index", shot_index))]
		_game.hud.record_scene_caption(_history_title, caption, source_id)
	var cue := str(shot.get("cue", ""))
	if not cue.is_empty():
		var source := _composition.focus if is_instance_valid(_composition.subject) else _stage.global_position
		if _reduced:
			var subject := _composition.find_subject(_game, site, _stage, str(shot.get("subject", "site")))
			source = StillFrame.point(shot, subject) if is_instance_valid(subject) else _composition.focus
		_game.audio.play_cinematic_detail(_stage, cue, source)

func _progress(amount: float) -> void:
	if scene_id in Catalog.SIGNATURE:
		_source.set_progress(_stage, 0.75 if _reduced else amount)

func _clear_shot() -> void:
	if _composition != null:
		_composition.release()
		_composition = null
	_clear_stage()

func _clear_stage() -> void:
	if is_instance_valid(_stage):
		_stage.hide()
		remove_child(_stage)
		_stage.queue_free()
		_stage = null

func _still_safe() -> bool:
	if not is_instance_valid(_game) or not is_instance_valid(_zone) or _zone.is_queued_for_deletion() or _game.zone_root != _zone: return false
	if not is_instance_valid(_layer) or _layer.is_queued_for_deletion() or not _zone.is_ancestor_of(_layer): return false
	var site := _site.get_ref() as Node3D
	if not is_instance_valid(site) or site.is_queued_for_deletion() or not _zone.is_ancestor_of(site): return false
	if not _safe(_game) or _game.input_router.get_context() != "cinematic": return false
	return paused == get_tree().paused

func _process(delta: float) -> void:
	if _closed: return
	if not _still_safe():
		_finish(false)
		return
	if paused or _awaiting_advance: return
	var duration := maxf(0.1, float(_shots[shot_index].get("seconds", 3.0)))
	if elapsed >= duration:
		_reading_time_left = maxf(0.0, _reading_time_left - delta)
		if _reading_time_left == 0.0: _next_shot()
		return
	var shown_seconds := elapsed + delta
	elapsed = minf(shown_seconds, duration)
	var progress := elapsed / duration
	_progress(progress)
	if not _reduced:
		_composition.settle_lens(camera, progress)
	if elapsed < duration: return
	var words := _controls.live_caption.strip_edges()
	if words.is_empty():
		_next_shot()
		return
	# Retain the timed remainder in case the player switches pace while paused.
	_reading_time_left = maxf(0.0, SourceText.reading_seconds(words) - shown_seconds)
	_awaiting_advance = _player_paced
	if _awaiting_advance or _reading_time_left > 0.0:
		_stage.process_mode = Node.PROCESS_MODE_DISABLED
		if _awaiting_advance: _controls.offer_advance(true, shot_index == _shots.size() - 1)
	else:
		_next_shot()

func _toggle_caption_pace() -> void:
	if _closed or not paused or not _still_safe(): return
	var manager: Node = _game.input_router.settings_manager
	if not is_instance_valid(manager) or not manager.has_method("set_user_option"): return
	manager.set_user_option(PACE_SETTING, not _player_paced)
	_player_paced = bool(manager.settings.get(PACE_SETTING, false))
	# Reading an earlier caption never changes which shot will resume.
	var duration := maxf(0.1, float(_shots[shot_index].get("seconds", 3.0)))
	_awaiting_advance = _player_paced and elapsed >= duration and not _controls.live_caption.strip_edges().is_empty()
	_controls.set_pacing(_player_paced)

func _advance_caption() -> void:
	if _closed or paused or not _awaiting_advance: return
	if _still_safe(): _next_shot()
	else: _finish(false)

func _toggle_pause() -> void:
	set_paused(not paused)

func set_paused(value: bool) -> void:
	if _closed or value == paused: return
	if not _still_safe():
		_finish(false)
		return
	paused = value
	get_tree().paused = value
	_game.audio.set_game_paused(value)
	_controls.set_paused(value)
	if _awaiting_advance:
		_controls.offer_advance(not value, shot_index == _shots.size() - 1)

func skip() -> void:
	if not _closed: _finish(_still_safe())

func _finish(continue_action: bool) -> void:
	if _closed: return
	_closed = true
	name = "RetiringCinematicDirection"
	var action := _continuation
	_continuation = Callable()
	_restore()
	queue_free()
	if continue_action and action.is_valid(): action.call_deferred()

func _restore() -> void:
	if is_instance_valid(_controls): _controls.hide()
	_clear_shot()
	if not is_instance_valid(_game): return
	var router: Node = _game.input_router
	var owns_input: bool = is_instance_valid(router) and router.get_context() == "cinematic"
	if is_instance_valid(_game.hud):
		_game.hud.set_process_input(_hud_input)
		_game.hud.set_process_unhandled_input(_hud_unhandled)
		if _hud_visible and is_instance_valid(_game.hud.hud_root) and not _game.hud._gameplay_surface_blocked():
			_game.hud.hud_root.show()
	var world_context: bool = is_instance_valid(router) and router.get_context() in ["gameplay", "transition"]
	if paused and (owns_input or world_context) and is_inside_tree():
		get_tree().paused = false
		_game.audio.set_game_paused(false)
	paused = false
	if is_instance_valid(_game.camera_rig) and is_instance_valid(camera) and camera == _game.camera_rig.camera and _game.camera_rig._dialogue_frame_key == "cinematic":
		_game.camera_rig.release_dialogue_frame()
	if owns_input: router.set_gameplay_context()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_inside_tree() and is_instance_valid(_controls):
		var settings: Node = _game.input_router.settings_manager
		if settings == null or bool(settings.settings.get("pause_on_focus_loss", true)): set_paused(true)

func _exit_tree() -> void:
	if not _closed:
		_closed = true
		_continuation = Callable()
		_restore()
