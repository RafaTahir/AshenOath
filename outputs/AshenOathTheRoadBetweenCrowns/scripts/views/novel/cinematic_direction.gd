extends Node3D

## Presentation lives under the published sector. Movement, choices and durable
## receipts stay with the original interaction. No timeline state goes to disk.
const Catalog = preload("res://scripts/core/novel/cinematic_catalog.gd")
const Composition = preload("res://scripts/views/novel/cinematic_shot.gd")
const Controls = preload("res://scripts/views/novel/cinematic_controls.gd")

var scene_id := ""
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
var _controls: Controls
var _continuation: Callable
var _reduced := false
var _closed := false
var _hud_input := false
var _hud_unhandled := false
var _hud_visible := false

static func play(layer: Node, id: String, index: int, when: String, site: Node3D, continue_action: Callable = Callable()) -> bool:
	if not is_instance_valid(layer) or not layer.is_inside_tree() or layer.get_node_or_null("CinematicDirection") != null: return false
	var game: Node = layer.game
	if not is_instance_valid(game) or not is_instance_valid(game.story_state) or not is_instance_valid(site) or not site.is_inside_tree(): return false
	var entry := Catalog.resolve(id, index, when, game.story_state)
	var shots: Array = entry.get("shots", [])
	if shots.is_empty() or game.get_tree().paused or not is_instance_valid(game.zone_root): return false
	if not game.zone_root.is_ancestor_of(site) or not game.zone_root.is_ancestor_of(layer) or site.is_queued_for_deletion(): return false
	if not _safe(game) or not game.input_router.is_gameplay_context(): return false
	if not is_instance_valid(game.camera_rig) or not is_instance_valid(game.camera_rig.camera) or not is_instance_valid(game.hud): return false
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
	direction._source = Catalog.provider(id)
	direction.scene_id = id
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
	_reduced = bool(router.settings_manager.settings.get("reduced_motion", false)) if router.settings_manager != null else false
	router.begin_context("cinematic")
	_game.camera_rig.begin_story_frame("cinematic")
	_controls = Controls.new()
	add_child(_controls)
	_controls.build(hud, router)
	_controls.toggle_requested.connect(_toggle_pause)
	_controls.skip_requested.connect(skip)
	_next_shot()

func _next_shot() -> void:
	_clear_shot()
	shot_index += 1
	elapsed = 0.0
	if shot_index >= _shots.size():
		_finish(true)
		return
	_stage = Node3D.new()
	_stage.name = "CinematicStage"
	_stage.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_stage)
	_stage.global_transform = _station_transform
	_source.apply(_layer, scene_id, beat_index, phase, shot_index, _stage)
	var shot: Dictionary = _shots[shot_index]
	_progress(0.0)
	_composition = Composition.new()
	_composition.mask_foreground_player(_game.player, shot)
	if not _reduced:
		_composition.compose(_game, _site.get_ref(), _stage, shot, false)
	elif shot_index == 0:
		# Hold one establishing frame across the entire passage. Captions and
		# stationary prop poses still move to the next authored beat.
		_composition.compose(_game, _site.get_ref(), _stage, {"subject":"site", "framing":"wide"}, true)
	_controls.set_caption(str(shot.get("caption", "")))
	var cue := str(shot.get("cue", ""))
	if not cue.is_empty():
		var source := _composition.focus if is_instance_valid(_composition.subject) else _stage.global_position
		_game.audio.play_spatial_event(cue, source, _game.player.global_position, 18.0, 0.0, 0.02)

func _progress(amount: float) -> void:
	if scene_id in Catalog.SIGNATURE:
		_source.set_progress(_stage, 0.75 if _reduced else amount)

func _clear_shot() -> void:
	if _composition != null:
		_composition.release()
		_composition = null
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
	if paused: return
	elapsed += delta
	var duration := maxf(0.1, float(_shots[shot_index].get("seconds", 3.0)))
	_progress(clampf(elapsed / duration, 0.0, 1.0))
	if elapsed >= duration: _next_shot()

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
