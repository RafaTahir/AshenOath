extends CanvasLayer

const Stage = preload("res://scripts/views/novel/broken_cart_stage.gd")
const Shawl = preload("res://scripts/views/novel/sellas_shawl_inspection.gd")
const Layout = preload("res://scripts/hud_layout_policy.gd")
const Style = preload("res://scripts/hud_visual_style.gd")
const RoadAccount = preload("res://scripts/core/novel/road_account.gd")
const NODE_NAME := "BrokenCartInspection"
const SHOTS := {
	"corpse": ["Bram’s ledger", [
		["Check Bram’s neck", "Bram lies on his side under the wagon. One hand still holds the leather rein wound around the brake."],
		["Lift the page", "Kael rests two fingers against Bram’s neck and waits. The wet ledger lies where he set it down."],
		["", "Lamp oil, barley, a borrowed mallet. Bram kept a ledger of ordinary things. [Wet paper separates.]"],
	]],
	"black_feathers": ["Red-thread feathers", [
		["Part the feathers", "A feather shaft catches in the red cord."],
		["", "A grey burial thread crosses the red knot. The two ties were made separately. [Feathers brush against cloth.]"],
	]],
	"sella_shawl": ["Sella in the bracken", [
		["Follow the yellow edge", "Beyond the drag marks, Sella lies half hidden by bracken. The brown shawl covers her face."],
		["", "One hand is still closed around the yellow edge of the shawl Anwen lent Oren."],
	]],
	"claw_marks": ["Blackened wire", [
		["Tilt it to the light", "The wire is flattened where it bends."],
		["", "Two flat turns, bent with a tool. The wire gives no name. [Iron scrapes against wood.]"],
	]],
	"tracks": ["At the washout", [
		["Follow the grooves", "Two grooves begin beside the cart’s tailboard."],
		["", "They split around a stone and meet again beyond it. [Water runs in the ditch.]"],
	]],
	"oren_token": ["Brass on a thorn", [
		["Free the cord", "Red cord caught on a thorn. Cut the wood and spare the cord."],
		["Turn the brass", "A bird in black cart paint. A pinprick of bare brass for its eye. [The cord rasps against the brass.]"],
		["", "Beneath the painted crow, four letters have been scratched clear. AVEL."],
	]],
}
const CLASSIC_NOTES := {
	"corpse": "Bram's ledger. A page of debts, all crossed out. His hand still grips the cart brake.",
	"black_feathers": "Sella's red thread. The knot is Anwen's. The feathers were tied here, not scattered by a bird.",
	"claw_marks": "Vargan binding wire. Someone fastened a name to these creatures, then tried to burn it off.",
	"oren_token": "Oren's wooden crow. The wings are worn smooth; only his name has been scraped away.",
}
const CUES := {
	"corpse": ["", "", "record_page"],
	"black_feathers": ["", "cloth_wind"],
	"sella_shawl": ["",""],
	"claw_marks": ["", "light_hit"],
	"tracks": ["", "river_current"],
	"oren_token": ["", "cloth_wind", ""],
}

var _game: Node
var _hud: CanvasLayer
var _router: Node
var _return_focus: Control
var _clue: String
var _beyond_feathers := false
var _step := 0
var _closed := false
var _shade: ColorRect
var _layout: VBoxContainer
var _title: Label
var _caption_panel: PanelContainer
var _caption: Label
var _advance_button: Button
var _return_button: Button
var _shot_container: SubViewportContainer
var _viewport: SubViewport
var _stage: Stage
var _layout_metrics := {}
var _display_revision := -1
var _input_device := ""
var _hud_input_enabled: bool
var _hud_unhandled_enabled: bool
var _finger := -1
var _touch_origin := Vector2.ZERO
var _touch_target: Button


static func show_field_clue(game: Node, clue: String) -> void:
	var novel: bool = game.story_state.get_flag("novel_edition", 0) == 1
	var return_tracks: bool = clue == "tracks" and game.quests.is_objective_done("main_road_of_crows", "fight_ghoulkin")
	if novel:
		if not present(game, clue):
			game.hud.toast(RoadAccount.FIRST_READ[clue], 5.5)
	elif return_tracks:
		game.hud.toast("The tracks change after the Ghoulkin falls: boots beside claws, both leading back toward Greyfen.")
		game.audio.play_event("tracks_found", 0.02)
		game.audio.play_voice("voice_player_return_report_01")
	elif clue == "tracks":
		game.hud.toast("The tracks pass untouched food and lead toward the tokens. These things are following names, not hunger.", 5.5)
		game.audio.play_voice("voice_player_clue_observation_01")
		game.audio.play_event("reveal", 0.02)
	else:
		game.hud.toast(CLASSIC_NOTES[clue], 5.5)
	if return_tracks:
		game._show_current_objective_guidance(5.5)
		game.audio.set_music_state("return_report")


static func present(game: Node, clue: String) -> bool:
	if not SHOTS.has(clue) or game.get_tree().paused or not is_instance_valid(game.player):
		return false
	if game.current_zone_id != "wychwood" or game.zone_transition_pending or not game.player.can_control or game.player.transition_locked:
		return false
	if game._story_has_active_combat() or not game.input_router.is_gameplay_context():
		return false
	var inspection := _mount(game.hud, clue, clue=="black_feathers" and Shawl.available(game.quests))
	if inspection == null:
		return false
	inspection._game = game
	game.input_router.begin_context("dialogue")
	inspection._return_button.text = "Put it away"
	inspection._return_button.grab_focus()
	if inspection._advance_button.visible:
		inspection._advance_button.grab_focus()
	return true


static func replay(hud: CanvasLayer, clue: String, return_focus: Control, beyond_feathers: bool = false) -> void:
	var inspection := _mount(hud, clue, beyond_feathers)
	if inspection != null:
		inspection._return_focus = return_focus


static func _mount(hud: CanvasLayer, clue: String, beyond_feathers: bool) -> CanvasLayer:
	if not SHOTS.has(clue) or hud.get_node_or_null(NODE_NAME) != null:
		return null
	var inspection := new()
	inspection.name = NODE_NAME
	inspection.layer = 85
	inspection.process_mode = Node.PROCESS_MODE_ALWAYS
	inspection._hud = hud
	inspection._router = hud.state.input_source
	inspection._clue = clue
	inspection._beyond_feathers = beyond_feathers
	hud.add_child(inspection)
	inspection._open()
	return inspection


func _open() -> void:
	_hud_input_enabled = _hud.is_processing_input()
	_hud_unhandled_enabled = _hud.is_processing_unhandled_input()
	_hud.set_process_input(false)
	_hud.set_process_unhandled_input(false)
	_shade = ColorRect.new()
	_shade.color = Color("#101714")
	add_child(_shade)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layout = VBoxContainer.new()
	_shade.add_child(_layout)
	_title = _make_label()
	_layout.add_child(_title)
	_shot_container = SubViewportContainer.new()
	_shot_container.stretch = true
	_shot_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shot_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_layout.add_child(_shot_container)
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_shot_container.add_child(_viewport)
	_build_stage()

	_caption_panel = PanelContainer.new()
	_layout.add_child(_caption_panel)
	_caption = _make_label()
	_caption_panel.add_child(_caption)
	var controls := HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	_layout.add_child(controls)
	_advance_button = _make_button("InspectionAdvance", controls, _advance)
	_return_button = _make_button("InspectionReturn", controls, _close)
	_return_button.text = "Put it away"
	_reflow()
	_show_step()
	get_viewport().size_changed.connect(_reflow)
	_shot_container.resized.connect(_redraw)


func _make_label() -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _make_button(id: String, parent: Control, action: Callable) -> Button:
	var button := Button.new()
	button.name = id
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _setting(key: String, fallback: Variant) -> Variant:
	if _router == null or _router.settings_manager == null:
		return fallback
	return _router.settings_manager.settings.get(key, fallback)


func _reflow() -> void:
	var size := get_viewport().get_visible_rect().size
	var display: Dictionary = _hud.state._display_metrics
	var device: String = _router.active_device if _router != null else "keyboard"
	_display_revision = int(display.get("revision", 0))
	_input_device = device
	var metrics := Layout.resolve(size, display, _setting("subtitle_scale", 1.0), device)
	if metrics == _layout_metrics:
		return
	_layout_metrics = metrics
	var safe: Rect2 = metrics.safe_rect
	var gap: float = metrics.gap
	_layout.position = safe.position + Vector2.ONE * gap
	_layout.size = safe.size - Vector2.ONE * gap * 2.0
	_layout.add_theme_constant_override("separation", roundi(gap))
	_shot_container.stretch_shrink = maxi(1, ceili(size.x / 1280.0))
	_title.add_theme_font_size_override("font_size", int(metrics.fonts.heading))
	_caption.add_theme_font_size_override("font_size", int(metrics.fonts.body))
	var contrast: bool = _setting("high_contrast", false)
	Style.label_color(_title, Color("#e6c894"), contrast)
	_caption_panel.add_theme_stylebox_override("panel", Style.dialogue_panel(contrast, _setting("subtitle_background_opacity", 0.55)))
	for button in [_advance_button, _return_button]:
		Style.dialogue_choice(button, contrast)
		button.add_theme_font_size_override("font_size", int(metrics.fonts.button))
		button.custom_minimum_size.y = float(metrics.button_min_height)


func _build_stage() -> void:
	if is_instance_valid(_stage):
		_viewport.remove_child(_stage)
		_stage.queue_free()
	_stage = Stage.new()
	_viewport.add_child(_stage)
	_stage.frame_changed.connect(_redraw)
	_stage.crow_revealed.connect(_show_freed_crow)
	_stage.build(_clue,_setting("reduced_motion",false),_setting("advance_cinematic_captions_manually",false))

func _advance() -> void:
	if _closed or not _advance_button.visible: return
	if _stage.showing_cut():
		_stage.reveal_crow()
		return
	if _clue=="black_feathers" and _step==1 and _beyond_feathers:
		_clue="sella_shawl"
		_step=0
		_build_stage()
	else:
		_step += 1
		if _clue=="corpse" and _step==1 and not _stage.can_check_bram(): _step=2
	_show_step()


func _show_step() -> void:
	var shot: Array = SHOTS[_clue]
	var beat: Array = shot[1][_step]
	_title.text = "Painted crow" if _clue == "oren_token" and _step > 0 else shot[0]
	if _clue=="corpse" and _step==1: _title.text="Bram Kett"
	_caption.text = beat[1]
	_advance_button.text = beat[0]
	if _clue=="corpse" and _step==0 and not _stage.can_check_bram():
		_advance_button.text="Lift the page"
	if _clue=="black_feathers" and _step==1 and _beyond_feathers:
		_advance_button.text="Look beyond the feathers"
	_advance_button.visible = not _advance_button.text.is_empty()
	_return_button.text = "Put it away" if is_instance_valid(_game) else "Back to the journal"
	if _advance_button.visible:
		_advance_button.grab_focus()
	else:
		_return_button.grab_focus()
	_stage.compose(_step)
	if _stage.showing_cut():
		_title.text = "Brass on a thorn"
		_caption.text = "Kael cuts the thorn. The red loop stays whole."
		_advance_button.text = "Look at the painted crow"
	var cue: String = CUES[_clue][_step]
	if is_instance_valid(_game) and not cue.is_empty():
		_game.audio.play_event(cue, 0.02)
	_redraw()


func _show_freed_crow() -> void:
	if _closed or _clue != "oren_token" or _step != 1: return
	_title.text = "Painted crow"
	_caption.text = SHOTS.oren_token[1][1][1]
	_advance_button.text = SHOTS.oren_token[1][1][0]


func _redraw() -> void:
	if is_instance_valid(_viewport):
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _process(_delta: float) -> void:
	if not _closed and is_instance_valid(_game):
		# The world keeps running behind the shot. An approaching enemy wins
		# back the screen before reaching the player.
		if _game.get_tree().paused or _game.zone_transition_pending or _game.current_zone_id != "wychwood":
			_close()
		elif _game._story_has_active_combat():
			_game.hud.toast(SHOTS[_clue][1][_step][1] if _clue=="sella_shawl" else RoadAccount.FIRST_READ[_clue], 5.5)
			_close()
	if _display_revision != int(_hud.state._display_metrics.get("revision", 0)) or (_router != null and _input_device != _router.active_device):
		_reflow()


func _input(event: InputEvent) -> void:
	if _closed:
		return
	if event is InputEventScreenTouch:
		_handle_touch(event)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		if event.index == _finger and event.position.distance_to(_touch_origin) > 14.0 * float(_layout_metrics.get("unit_scale", 1.0)):
			_touch_target = null
		get_viewport().set_input_as_handled()
	elif event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		if not event.is_echo():
			_close()
	elif event.is_action_pressed("ui_accept"):
		var focused := get_viewport().gui_get_focus_owner() as Button
		if focused not in [_advance_button, _return_button]:
			return
		get_viewport().set_input_as_handled()
		if not event.is_echo() and (_router == null or _router.accept_event(event, &"ui_accept", _router.get_context())):
			focused.pressed.emit()


func _handle_touch(event: InputEventScreenTouch) -> void:
	if event.pressed and _finger == -1:
		if _router != null:
			_router.activate_touch()
		for button: Button in [_advance_button, _return_button]:
			if button.visible and button.get_global_rect().has_point(event.position):
				_finger = event.index
				_touch_origin = event.position
				_touch_target = button
				button.grab_focus()
				return
	elif not event.pressed and event.index == _finger:
		var confirmed := _touch_target
		_finger = -1
		_touch_target = null
		if not event.canceled and is_instance_valid(confirmed) and confirmed.visible and confirmed.get_global_rect().has_point(event.position):
			confirmed.pressed.emit()


func _close() -> void:
	if _closed:
		return
	_closed = true
	_shade.hide()
	_hud.set_process_input(_hud_input_enabled)
	_hud.set_process_unhandled_input(_hud_unhandled_enabled)
	if is_instance_valid(_game) and not get_tree().paused and _router.get_context() == "dialogue":
		_router.set_gameplay_context()
	elif is_instance_valid(_return_focus):
		_return_focus.grab_focus()
	queue_free()
