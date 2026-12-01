extends CanvasLayer

## Sella's memory is presented at the scale of her hands. Its cursor and
## keepsake never write evidence to Kael's journal.
const SCENERY := "res://assets/narrative_props/prologue/"
const CROW := "res://assets/narrative_props/crow/"
const Layout = preload("res://scripts/hud_layout_policy.gd")
const Style = preload("res://scripts/hud_visual_style.gd")
const SHOTS := [
	{"setting": "yard", "form": "OrenPaintedCrow", "light": Color("#f1dfc5"), "energy": 0.88},
	{"setting": "basin", "form": "OrenPaintedCrow", "light": Color("#d9e4ef"), "energy": 0.62},
	{"setting": "shrine", "form": "OrenShrineCrow", "light": Color("#efe2cb"), "energy": 0.75},
	{"setting": "gate", "form": "OrenWrappedCrow", "light": Color("#c7d5e2"), "energy": 0.68},
]
const CAPTIONS := [
	["Beneath Bram’s wagon", "Sella finds her good black paint in the dust. Oren has left a pinprick of bare brass for the crow’s eye."],
	["At the washbasin", "The water darkens. Oren shows his mother the four letters he scratched clear beneath the bird. AVEL."],
	["At the shrine", "Sella gave Oren the larger piece of onion pastry. Now Anwen winds grey thread over Sella’s knot. “You can still see the crow,” he says."],
	["At the gate", "Oren’s damp coat stays by the shrine fire. In its place he has Anwen’s shawl. At the wagon, Sella checks the knot once more."]
]
const VERBS := ["Turn the crow to the light","Tie Sella’s red cord","Wrap the crow for the road","Lift the latch"]

var game
var view: SubViewport
var stage: Node3D
var token: Node3D
var setting: Node3D
var daylight: DirectionalLight3D
var title: Label
var subtitle: Label
var next: Button
var skip: Button
var image: SubViewportContainer
var reader: ScrollContainer
var words: VBoxContainer
var backdrop := StyleBoxFlat.new()
var display_revision := -1
var window_size := Vector2i.ZERO
var previous_mouse: int
var cursor := 0
var done := false

static func present(host: Node) -> bool:
	if host.story_state.get_flag("novel_edition",0) != 1 or host.story_state.get_flag("novel_prologue_closed", false): return false
	if host.get_node_or_null("PaintedCrowMemory") != null: return true
	var memory = load("res://scripts/views/novel/painted_crow.gd").new()
	memory.name = "PaintedCrowMemory"
	memory.game = host
	memory.process_mode = Node.PROCESS_MODE_ALWAYS
	memory.layer = 105
	host.add_child(memory)
	memory.begin()
	return true

func begin() -> void:
	# The opaque memory owns its own 3D viewport. Leave Greyfen resident while it is covered.
	game.get_viewport().disable_3d = true
	previous_mouse = Input.mouse_mode
	game.input_router.begin_context("dialogue")
	game.get_tree().paused = true
	game.audio.set_game_paused(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var shade := ColorRect.new()
	shade.color = Color("#181a19")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	image = SubViewportContainer.new()
	image.stretch = true
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.add_child(image)
	view = SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = false
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	image.add_child(view)
	_make_stage()
	reader = ScrollContainer.new()
	reader.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	reader.add_theme_stylebox_override("panel", backdrop)
	shade.add_child(reader)
	words = VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reader.add_child(words)
	title = Label.new()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(title)
	subtitle = Label.new()
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.add_child(subtitle)
	next = Button.new()
	next.pressed.connect(_advance)
	skip = Button.new()
	skip.text = "Continue to Greyfen"
	skip.pressed.connect(_close.bind(true))
	for button: Button in [next, skip]:
		# Keep the native accessible name while allowing the visible verb to wrap
		# independently of the previous card's width and minimum button height.
		button.clip_text = true
		var label := Label.new()
		label.name = "Verb"
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(label)
		label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		label.offset_left = 14
		label.offset_right = -14
		label.add_theme_constant_override("line_spacing", 0)
		Style.dialogue_choice(button, true)
		game.hud._hide_native_button_text(button)
		shade.add_child(button)
	next.focus_neighbor_right = next.get_path_to(skip)
	skip.focus_neighbor_left = skip.get_path_to(next)
	next.focus_next = next.get_path_to(skip)
	skip.focus_next = skip.get_path_to(next)
	cursor = clampi(int(game.story_state.get_flag("novel_prologue_cursor",0)),0,CAPTIONS.size()-1)
	_show_frame()
	next.grab_focus()
	image.resized.connect(_redraw)
	get_viewport().size_changed.connect(_reflow)
	game.input_router.device_changed.connect(_reflow.unbind(1))
	if game.input_router.settings_manager != null:
		game.input_router.settings_manager.changed.connect(_reflow.unbind(1))

func _process(_delta: float) -> void:
	if is_instance_valid(reader) and (display_revision != int(game.hud.state._display_metrics.get("revision", 0)) or window_size != get_window().size):
		_reflow()

func _reflow() -> void:
	if not is_instance_valid(skip) or done: return
	var settings: Dictionary = game.input_router.settings_manager.settings if game.input_router.settings_manager != null else {}
	var display: Dictionary = game.hud.state._display_metrics
	display_revision = int(display.get("revision", 0))
	window_size = get_window().size
	if display.is_empty():
		display = {"width":window_size.x, "height":window_size.y}
	var metrics := Layout.resolve(get_viewport().get_visible_rect().size, display, float(settings.get("subtitle_scale", 1.0)), game.input_router.active_device)
	if not metrics.valid: return
	var safe: Rect2 = metrics.safe_rect.grow(-float(metrics.margin))
	var unit := float(metrics.unit_scale)
	var gap := roundf(4.0 * unit)
	var contrast := bool(settings.get("high_contrast", false))
	Style.label_color(title, Color("#e1c68e"), contrast)
	Style.label_color(subtitle, Color("#fff5df"), contrast)
	backdrop.bg_color = Color(0.025, 0.029, 0.032, 0.98 if contrast else float(settings.get("subtitle_background_opacity", 0.55)))
	backdrop.set_corner_radius_all(roundi(4.0 * unit))
	for side: Side in [SIDE_TOP, SIDE_BOTTOM, SIDE_LEFT, SIDE_RIGHT]:
		backdrop.set_content_margin(side, gap)
	words.add_theme_constant_override("separation", roundi(gap))
	title.add_theme_font_size_override("font_size", int(metrics.fonts.caption))
	subtitle.add_theme_font_size_override("font_size", int(metrics.fonts.body))
	for label: Label in [title, subtitle]:
		label.add_theme_constant_override("line_spacing", 0)
	for button: Button in [next, skip]:
		var label: Label = button.get_node("Verb")
		label.text = button.text
		label.add_theme_font_size_override("font_size", int(metrics.fonts.button))
		button.add_theme_font_size_override("font_size", int(metrics.fonts.button))
	image.position = safe.position
	var usable: Vector2 = metrics.display_usable_size
	if metrics.short_display and usable.x >= 460.0 and usable.y >= 245.0:
		# Beside the keepsake there is room for a full-height page on short
		# landscape screens. Stack the actions under the art in the other column.
		var art_width := floorf(safe.size.x / 3.0)
		var bottom := safe.end.y
		for button: Button in [skip, next]:
			var height := _button_height(button, art_width, metrics)
			button.size = Vector2(art_width, height)
			bottom -= height
			button.position = Vector2(safe.position.x, bottom)
			bottom -= gap
		image.size = Vector2(art_width, maxf(1.0, bottom - safe.position.y))
		reader.position = Vector2(safe.position.x + art_width + gap, safe.position.y)
		reader.size = Vector2(safe.end.x - reader.position.x, safe.size.y)
		return
	var button_top := _place_buttons(safe, metrics)
	var reader_width := minf(safe.size.x, 900.0 * unit)
	var text_width := maxf(1.0, reader_width - 2.0 * gap)
	var text_height := gap * 3.0
	for label: Label in [title, subtitle]:
		var font := label.get_theme_font("font")
		text_height += ceilf(font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_CENTER, text_width, label.get_theme_font_size("font_size")).y)
	# Keep the crow in frame and both actions reachable on letterboxed phones.
	# Text that needs more room scrolls at the player's chosen size.
	var reader_height := minf(text_height, maxf(1.0, button_top - safe.position.y - safe.size.y * 0.23 - 2.0 * gap))
	reader.position = Vector2(safe.get_center().x - reader_width * 0.5, button_top - gap - reader_height)
	reader.size = Vector2(reader_width, reader_height)
	image.size = Vector2(safe.size.x, maxf(1.0, reader.position.y - gap - safe.position.y))

func _place_buttons(safe: Rect2, metrics: Dictionary) -> float:
	var gap := float(metrics.gap)
	var size_px := int(metrics.fonts.button)
	var font := next.get_theme_font("font")
	var padding := next.get_theme_stylebox("normal").get_minimum_size()
	var widest := 0.0
	for verb: String in VERBS:
		widest = maxf(widest, font.get_string_size(verb, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x)
	var next_width := ceilf(widest + padding.x + gap)
	var skip_width := ceilf(font.get_string_size(skip.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x + padding.x + gap)
	var fit := minf(1.0, maxf(1.0, safe.size.x - gap) / (next_width + skip_width))
	next_width = floorf(next_width * fit)
	skip_width = floorf(skip_width * fit)
	var left := safe.get_center().x - (next_width + gap + skip_width) * 0.5
	var height := maxf(_button_height(next, next_width, metrics), _button_height(skip, skip_width, metrics))
	for button: Button in [next, skip]:
		var width := next_width if button == next else skip_width
		button.size = Vector2(width, height)
		button.position = Vector2(left, safe.end.y - height)
		left += width + gap
	return safe.end.y - height

func _button_height(button: Button, width: float, metrics: Dictionary) -> float:
	var label: Label = button.get_node("Verb")
	var text_width := maxf(1.0, width - label.offset_left + label.offset_right)
	var text_size := label.get_theme_font("font").get_multiline_string_size(button.text, HORIZONTAL_ALIGNMENT_CENTER, text_width, int(metrics.fonts.button))
	return maxf(float(metrics.button_min_height), ceilf(text_size.y + 4.0 * float(metrics.unit_scale)))

func _input(event: InputEvent) -> void:
	if done or not is_instance_valid(reader) or game.input_router.get_context() != "dialogue": return
	if event is InputEventJoypadButton and event.is_action_pressed("ui_accept"):
		var focused := get_viewport().gui_get_focus_owner() as Button
		if focused in [next, skip]:
			get_viewport().set_input_as_handled()
			if game.input_router.accept_event(event, &"ui_accept", "dialogue"): focused.pressed.emit()
		return
	if not reader.get_v_scroll_bar().visible: return
	var down := event.is_action_pressed("ui_down", true)
	if down or event.is_action_pressed("ui_up", true):
		reader.scroll_vertical += subtitle.get_line_height() * (1 if down else -1)
		get_viewport().set_input_as_handled()

func _make_stage() -> void:
	stage = Node3D.new()
	view.add_child(stage)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("#202925")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("#d1cdc1")
	environment.environment.ambient_light_energy = 0.55
	stage.add_child(environment)
	daylight = DirectionalLight3D.new()
	daylight.rotation_degrees = Vector3(-52, -32, 0)
	daylight.shadow_enabled = true
	daylight.shadow_bias = 0.025
	daylight.shadow_normal_bias = 0.7
	daylight.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	stage.add_child(daylight)

func _redraw() -> void:
	view.render_target_update_mode = SubViewport.UPDATE_ONCE

func _show_frame() -> void:
	if is_instance_valid(setting):
		stage.remove_child(setting)
		setting.queue_free()
	token = null
	var shot: Dictionary = SHOTS[cursor]
	var scene := load(SCENERY + shot.setting + ".tscn") as PackedScene
	if scene != null:
		setting = scene.instantiate() as Node3D
		stage.add_child(setting)
		var camera: Camera3D = setting.get_node("Shot")
		camera.make_current()
		var seat: Marker3D = setting.get_node("TokenSeat")
		daylight.directional_shadow_max_distance = maxf(0.55, 2.5 * camera.global_position.distance_to(seat.global_position))
		daylight.light_color = shot.light
		daylight.light_energy = shot.energy
		_place_token(seat, shot.form)
		if cursor == 0 and is_instance_valid(token):
			preload("res://scripts/views/novel/crow_eye_composition.gd").frame(camera, token.global_transform)
	else:
		push_error("Missing prologue setting: " + shot.setting)
	title.text = CAPTIONS[cursor][0]
	subtitle.text = CAPTIONS[cursor][1]
	next.text = VERBS[cursor]
	reader.scroll_vertical = 0
	_reflow()
	_redraw()

func _place_token(seat: Marker3D, form: String) -> void:
	var path := CROW + form + ".tscn"
	var scene := load(path) as PackedScene
	if scene == null:
		push_error("Missing prologue crow: " + path)
		return
	token = scene.instantiate() as Node3D
	seat.add_child(token)
	# The original mesh faces +Z. Lay its actual back on the authored seat.
	var body: MeshInstance3D = token.get_node("FoldedGreyCloth" if cursor == 3 else "Token")
	token.rotation.x = -PI / 2.0
	token.position.y = -(body.transform * body.get_aabb()).position.z
	if cursor < 2:
		token.get_node("RedCord").hide()

func _advance() -> void:
	if done: return
	if cursor+1 >= CAPTIONS.size():
		_close(false)
		return
	cursor += 1
	game.story_state.set_flag("novel_prologue_cursor",cursor)
	game.story_save_pending = true
	game.call_deferred("_persist_story_action")
	_show_frame()

func _close(skipped: bool) -> void:
	if done: return
	done = true
	game.story_state.set_flag("novel_prologue_closed",true)
	game.story_state.set_flag("novel_prologue_presentation","skipped" if skipped else "witnessed")
	game.story_save_pending = true
	game.call_deferred("_persist_story_action")
	queue_free()
	game._resume_game()
	Input.mouse_mode = previous_mouse
