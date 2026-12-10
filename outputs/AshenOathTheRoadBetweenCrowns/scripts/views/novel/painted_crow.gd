extends CanvasLayer

## Sella's memory is presented at the scale of her hands. Its cursor and
## keepsake never write evidence to Kael's journal.
const SCENERY := "res://assets/narrative_props/prologue/"
const CROW := "res://assets/narrative_props/crow/"
const Layout = preload("res://scripts/hud_layout_policy.gd")
const Style = preload("res://scripts/hud_visual_style.gd")
const Paintboard = preload("res://scripts/views/novel/oren_under_the_wagon.gd")
const Washbasin = preload("res://scripts/views/novel/oren_shows_sella_the_name.gd")
const Breakfast = preload("res://scripts/views/novel/bram_breakfast.gd")
const Departure = preload("res://scripts/views/novel/oren_waves_goodbye.gd")
const Porch = preload("res://scripts/views/novel/oren_on_the_porch.gd")
const SellaAtShrine = preload("res://scripts/views/novel/sella_at_the_shrine.gd")
const GateKnot = preload("res://scripts/views/novel/sella_tests_the_gate_knot.gd")
const OldStones = preload("res://scripts/views/novel/mare_at_the_old_stones.gd")
const FamilyRide = preload("res://scripts/views/novel/sella_and_oren_on_the_road.gd")
const CoveredHand = preload("res://scripts/views/novel/sella_covers_orens_hand.gd")
enum RoadShot { MARE, FAMILY, HAND }
const SHOTS := [
	{"setting": "yard", "form": "OrenPaintedCrow", "light": Color("#f1dfc5"), "energy": 0.88},
	{"setting": "basin", "form": "OrenPaintedCrow", "light": Color("#d9e4ef"), "energy": 0.62},
	{"setting": "shrine", "form": "OrenShrineCrow", "light": Color("#efe2cb"), "energy": 0.75},
	{"setting": "gate", "form": "OrenWrappedCrow", "light": Color("#c7d5e2"), "energy": 0.68},
	{"setting": "old_stones", "light": Color("#cecbb9"), "energy": 0.82},
]
const CAPTIONS := [
	["Beneath Bram’s wagon", "Sella finds her good black paint in the dust. Oren has left a pinprick of bare brass for the crow’s eye."],
	["At the washbasin", "The water darkens. Oren shows his mother the four letters he scratched clear beneath the bird. AVEL."],
	["At the shrine", "Sella gave Oren the larger piece of onion pastry. Now Anwen winds grey thread over Sella’s knot. “You can still see the crow,” he says."],
	["At the gate", "Oren’s damp coat stays by the shrine fire. In its place he has Anwen’s shawl. At the wagon, Sella checks the knot once more."],
	["A mile into Wychwood", "The mare stops. Bram clicks his tongue. Her ears flatten."]
]
const BRAM_CAPTION := "“Bram’s eating,” says Oren. Across the yard, Bram raises the heel of his loaf. There are crumbs in his beard."
const VERBS := ["Turn the crow to the light","Tie Sella’s red cord","Wrap the crow for the road","Lift the latch","Keep the crow covered"]

var game
var view: SubViewport
var stage: Node3D
var token: Node3D
var setting: Node3D
var daylight: DirectionalLight3D
var card_header: HBoxContainer
var title: Label
var earlier: Button
var closer: Button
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
# A negative index displays the journey’s furthest reached card.
var reread_card := -1
var looking_across_yard := false
var hold_crow := false
var looking_at_knot := false
var shrine_detail := SellaAtShrine.KNOT
var wash_hand: Washbasin
var gate_knot: GateKnot
var on_porch := false
var leaving_yard := false
var looking_at_cuff := false
var road_shot := RoadShot.MARE
var finish_after_hand := false
var done := false
var _assets_ready := false
var _assets_pending := false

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
	cursor = clampi(int(game.story_state.get_flag("novel_prologue_cursor",0)),0,CAPTIONS.size()-1)
	_build_cards()

func _present_first_frame() -> void:
	if _assets_pending or done:
		return
	_assets_pending = true
	next.disabled = true
	earlier.disabled = true
	if OS.has_feature("web"):
		if name == &"PaintedCrowMemory":
			JavaScriptBridge.eval("window.dispatchEvent(new CustomEvent('ashen-oath-opening-reader-ready'));", false)
		_show_art_download_status()
	await get_tree().process_frame
	if done or not is_inside_tree():
		return
	var packs: Node = game.runtime_packs
	var ready := true
	if packs != null and packs.needs_story_pack("novel_prologue"):
		ready = await packs.ensure_story_pack("novel_prologue", func() -> bool: return not done and is_inside_tree())
	if done or not is_inside_tree():
		return
	_assets_pending = false
	_assets_ready = ready
	next.disabled = false
	if not ready:
		subtitle.text = "The prologue artwork could not download. Retry or continue to Greyfen."
		next.text = "Retry"
		_reflow()
		return
	earlier.disabled = false
	_show_frame()
	if skip.has_focus(): next.grab_focus()
	if name == &"PaintedCrowMemory":
		_record_current_card()
		if OS.has_feature("web"):
			JavaScriptBridge.eval("window.dispatchEvent(new CustomEvent('ashen-oath-opening-reader-ready'));", false)

func _show_art_download_status() -> void:
	subtitle.text = "Downloading prologue artwork. You can continue to Greyfen now."
	next.text = "Loading"
	_reflow()

func _build_cards() -> void:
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
	reader.follow_focus = true
	reader.add_theme_stylebox_override("panel", backdrop)
	shade.add_child(reader)
	words = VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reader.add_child(words)
	card_header = HBoxContainer.new()
	words.add_child(card_header)
	title = Label.new()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card_header.add_child(title)
	subtitle = Label.new()
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.add_child(subtitle)
	earlier = Button.new()
	earlier.text = "Earlier"
	earlier.accessibility_name = "Read the previous card"
	earlier.tooltip_text = earlier.accessibility_name
	earlier.pressed.connect(_previous_or_yard)
	closer = Button.new()
	closer.visible = false
	closer.pressed.connect(_look_closer)
	closer.button_down.connect(_hold_paintboard)
	next = Button.new()
	next.pressed.connect(_next_view_or_card)
	skip = Button.new()
	skip.text = "Skip to Greyfen" if preload("res://scripts/campaign_revision.gd").current_cut(game.story_state) and cursor + 1 < CAPTIONS.size() else "Continue to Greyfen"
	skip.pressed.connect(_secondary_action)
	for button: Button in [earlier, closer, next, skip]:
		button.button_down.connect(_hold_final_shot)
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
		if button == earlier:
			card_header.add_child(button)
		elif button == closer:
			words.add_child(button)
		else:
			shade.add_child(button)
	# Put the reader and its exit on screen before building the first 3D shot.
	_set_card_actions(cursor)
	title.text = CAPTIONS[cursor][0]
	subtitle.text = CAPTIONS[cursor][1]
	_reflow()
	next.disabled = true
	skip.grab_focus()
	call_deferred("_present_first_frame")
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
	if setting is Paintboard:
		(setting as Paintboard).prefer_still(bool(settings.get("reduced_motion",false)))
		if bool(settings.get("advance_cinematic_captions_manually",false)): (setting as Paintboard).hold_view()
	elif setting is FamilyRide:
		(setting as FamilyRide).prefer_still(bool(settings.get("reduced_motion",false)))
		if bool(settings.get("advance_cinematic_captions_manually",false)): (setting as FamilyRide).hold_view()
	elif setting is CoveredHand:
		var still := bool(settings.get("reduced_motion",false))
		if still or bool(settings.get("advance_cinematic_captions_manually",false)): finish_after_hand = false
		(setting as CoveredHand).prefer_still(still)
	if on_porch:
		var keeper := Porch.basin(setting)
		if keeper != null: keeper.prefer_still(bool(settings.get("reduced_motion",false)),bool(settings.get("advance_cinematic_captions_manually",false)))
	if is_instance_valid(wash_hand): wash_hand.prefer_still(bool(settings.get("reduced_motion", false)))
	if is_instance_valid(gate_knot): gate_knot.prefer_still(bool(settings.get("reduced_motion", false)))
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
	card_header.add_theme_constant_override("separation", roundi(gap))
	for button: Button in [earlier, closer, next, skip]:
		var label: Label = button.get_node("Verb")
		label.text = button.text
		label.add_theme_font_size_override("font_size", int(metrics.fonts.button))
		button.add_theme_font_size_override("font_size", int(metrics.fonts.button))
	if earlier.visible:
		var label: Label = earlier.get_node("Verb")
		var width := ceilf(label.get_theme_font("font").get_string_size(earlier.text, HORIZONTAL_ALIGNMENT_CENTER, -1, int(metrics.fonts.button)).x + label.offset_left - label.offset_right)
		var column := safe.size.x * (0.65 if metrics.short_display else 1.0)
		width = minf(width, column*.43)
		width = maxf(width, float(metrics.button_min_height))
		earlier.custom_minimum_size = Vector2(width, _button_height(earlier, width, metrics))
	image.position = safe.position
	var usable: Vector2 = metrics.display_usable_size
	if metrics.short_display and usable.x >= 460.0 and usable.y >= 245.0:
		# Beside the keepsake there is room for a full-height page on short
		# landscape screens. Stack the actions under the art in the other column.
		var art_width := floorf(safe.size.x / 3.0)
		if closer.visible:
			closer.custom_minimum_size.y = _button_height(closer, maxf(1.0, safe.size.x - art_width - 3.0 * gap), metrics)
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
	if closer.visible:
		closer.custom_minimum_size.y = _button_height(closer, text_width, metrics)
		text_height += closer.custom_minimum_size.y + gap
	for label: Label in [title, subtitle]:
		var font := label.get_theme_font("font")
		var line_width := text_width
		if label == title and earlier.visible:
			line_width = maxf(1.0, text_width - earlier.custom_minimum_size.x - gap)
		var height := ceilf(font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_CENTER, line_width, label.get_theme_font_size("font_size")).y)
		if label == title and earlier.visible:
			height = maxf(height, earlier.custom_minimum_size.y)
		text_height += height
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
	for verb: String in _forward_labels():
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

func _forward_labels() -> Array:
	return VERBS+[Porch.TO_KNOT, Departure.ROAD, FamilyRide.FOLLOW, "Continue to Greyfen"]

func _button_height(button: Button, width: float, metrics: Dictionary) -> float:
	var label: Label = button.get_node("Verb")
	var text_width := maxf(1.0, width - label.offset_left + label.offset_right)
	var text_size := label.get_theme_font("font").get_multiline_string_size(button.text, HORIZONTAL_ALIGNMENT_CENTER, text_width, int(metrics.fonts.button))
	return maxf(float(metrics.button_min_height), ceilf(text_size.y + 4.0 * float(metrics.unit_scale)))

func _input(event: InputEvent) -> void:
	if done or not is_instance_valid(reader) or game.input_router.get_context() != "dialogue": return
	if not event.is_echo() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if game.input_router.accept_event(event, &"ui_cancel", "dialogue"): _close(true)
		return
	if event is InputEventJoypadButton and event.is_action_pressed("ui_accept"):
		var focused := get_viewport().gui_get_focus_owner() as Button
		if focused in _available_actions():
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
	if setting is Paintboard:
		(setting as Paintboard).reframe()
	elif is_instance_valid(wash_hand):
		wash_hand.reframe()
	elif is_instance_valid(gate_knot):
		gate_knot.reframe()
	elif leaving_yard and is_instance_valid(setting):
		(setting as Departure).reframe()
	elif setting is FamilyRide:
		(setting as FamilyRide).frame()
	elif setting is CoveredHand:
		(setting as CoveredHand).frame()
	elif shrine_detail != SellaAtShrine.KNOT and is_instance_valid(setting):
		SellaAtShrine.frame(setting, shrine_detail)
	elif looking_across_yard and is_instance_valid(setting):
		Breakfast.frame(setting)
	elif on_porch and is_instance_valid(setting):
		Porch.frame(setting)
	elif is_instance_valid(setting) and setting.name=="TheOldStones":
		OldStones.frame(setting)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE

func _show_frame(keep_angle: bool = false) -> void:
	var card := cursor if reread_card < 0 else reread_card
	if not keep_angle:
		hold_crow = false
		looking_across_yard = false
		leaving_yard = false
		looking_at_cuff = false
		looking_at_knot = false
		shrine_detail = SellaAtShrine.KNOT
		road_shot = RoadShot.FAMILY if card == 4 and FamilyRide.available() else RoadShot.MARE
		finish_after_hand = false
	wash_hand = null
	gate_knot = null
	var same_wagon := leaving_yard and is_instance_valid(setting) and setting is Departure
	if is_instance_valid(setting) and not same_wagon:
		stage.remove_child(setting)
		setting.queue_free()
		setting = null
	token = null
	var shot: Dictionary = SHOTS[0 if leaving_yard else card]
	on_porch = card==2 and not looking_at_knot and Porch.available()
	var scene_path: String = SCENERY + shot.setting + ".tscn"
	if road_shot == RoadShot.HAND: scene_path = CoveredHand.SCENE
	elif road_shot == RoadShot.FAMILY: scene_path = FamilyRide.SCENE
	elif leaving_yard: scene_path = Departure.SCENE
	elif shrine_detail != SellaAtShrine.KNOT: scene_path = SellaAtShrine.scene_path(shrine_detail)
	elif on_porch: scene_path=Porch.SCENE
	elif looking_across_yard: scene_path=Breakfast.SCENE
	elif card == 0 and Paintboard.available(): scene_path = Paintboard.SCENE
	var scene := load(scene_path) as PackedScene if not same_wagon else null
	if same_wagon:
		(setting as Departure).show_sleeve(looking_at_cuff)
	elif scene != null:
		setting = scene.instantiate() as Node3D
		stage.add_child(setting)
		var camera := setting.get_node_or_null("Shot") as Camera3D
		if camera == null and shrine_detail != SellaAtShrine.KNOT:
			camera = Camera3D.new()
			camera.name = "Shot"
			setting.add_child(camera)
		if camera == null:
			# Leave the text and continuation available if a shot is incomplete.
			setting.queue_free()
			setting = null
			_reflow()
			return
		camera.make_current()
		daylight.light_color = shot.light
		daylight.light_energy = shot.energy
		if setting is CoveredHand:
			var preferences: Node = game.input_router.settings_manager
			var still: bool = preferences != null and bool(preferences.settings.get("reduced_motion",false))
			if still or (preferences != null and bool(preferences.settings.get("advance_cinematic_captions_manually",false))):
				finish_after_hand = false
			var hand := setting as CoveredHand
			daylight.directional_shadow_max_distance = 1.5
			hand.covered.connect(_hand_settled.bind(hand),CONNECT_ONE_SHOT|CONNECT_DEFERRED)
			hand.begin(view,still)
		elif setting is FamilyRide:
			var preferences: Node = game.input_router.settings_manager
			var still: bool = preferences != null and preferences.settings.get("reduced_motion",false)
			var manual: bool = preferences != null and preferences.settings.get("advance_cinematic_captions_manually",false)
			var automatic: bool = not keep_angle and not manual and reread_card < 0 and game.input_router.get_context() == "dialogue"
			var ride := setting as FamilyRide
			daylight.directional_shadow_max_distance = 5.
			ride.reached_the_stones.connect(_follow_the_mare.bind(ride),CONNECT_ONE_SHOT|CONNECT_DEFERRED)
			ride.begin(view,still,automatic)
		elif leaving_yard:
			var preferences: Node = game.input_router.settings_manager
			var reduced: bool = preferences != null and preferences.settings.get("reduced_motion", false)
			daylight.directional_shadow_max_distance = 8.
			(setting as Departure).begin(view, reduced, game.audio)
		elif shrine_detail != SellaAtShrine.KNOT:
			var preferences: Node = game.input_router.settings_manager
			var reduced: bool = preferences != null and preferences.settings.get("reduced_motion", false)
			daylight.directional_shadow_max_distance = 1.8
			SellaAtShrine.begin(setting, view, shrine_detail, reduced)
		elif shot.setting=="old_stones":
			var preferences: Node = game.input_router.settings_manager
			var reduced: bool=preferences!=null and preferences.settings.get("reduced_motion",false)
			daylight.directional_shadow_max_distance=8.
			OldStones.begin(setting,view,reduced,game.audio)
			OldStones.frame(setting)
		elif looking_across_yard or on_porch:
			var preferences: Node = game.input_router.settings_manager
			var reduced: bool=preferences!=null and preferences.settings.get("reduced_motion",false)
			daylight.directional_shadow_max_distance=5.5
			if on_porch:
				Porch.frame(setting)
				Porch.greet(setting,view,reduced,preferences != null and bool(preferences.settings.get("advance_cinematic_captions_manually",false)))
			else:
				Breakfast.frame(setting)
				Breakfast.greet(setting,view,reduced)
		else:
			var seat: Marker3D = setting.get_node("TokenSeat")
			daylight.directional_shadow_max_distance = maxf(0.55, 2.5 * camera.global_position.distance_to(seat.global_position))
			_place_token(seat, shot.form, card)
			if setting is Paintboard and is_instance_valid(token):
				var preferences: Node = game.input_router.settings_manager
				var reduced: bool = preferences != null and preferences.settings.get("reduced_motion",false)
				var manual: bool = preferences != null and preferences.settings.get("advance_cinematic_captions_manually",false)
				var automatic: bool = not manual and reread_card < 0 and game.input_router.get_context() == "dialogue"
				var board := setting as Paintboard
				board.begin(view,token,daylight,reduced,hold_crow,automatic)
				board.subject_changed.connect(_paintboard_changed)
			elif card == 1 and is_instance_valid(token):
				var preferences: Node = game.input_router.settings_manager
				var still: bool = preferences != null and bool(preferences.settings.get("reduced_motion",false))
				wash_hand = Washbasin.install(setting, token, view, still)
			elif card == 3 and is_instance_valid(token):
				var preferences: Node = game.input_router.settings_manager
				var still: bool = preferences != null and bool(preferences.settings.get("reduced_motion",false))
				gate_knot = GateKnot.install(setting, token, view, still)
			elif card == 0 and is_instance_valid(token):
				preload("res://scripts/views/novel/crow_eye_composition.gd").frame(camera, token.global_transform)
	else:
		push_error("Missing prologue setting: " + shot.setting)
	title.text = "%d/%d · %s" % [card + 1, CAPTIONS.size(), CAPTIONS[card][0]]
	title.accessibility_name = "Card %d of %d. %s" % [card + 1, CAPTIONS.size(), CAPTIONS[card][0]]
	subtitle.text = CAPTIONS[card][1]
	if road_shot == RoadShot.HAND:
		title.text = "5/%d · Keep it covered" % CAPTIONS.size()
		title.accessibility_name = "Card 5 of %d. Keep it covered." % CAPTIONS.size()
		subtitle.text = CoveredHand.CAPTION
	elif road_shot == RoadShot.FAMILY:
		title.text = "5/%d · The Wychwood road" % CAPTIONS.size()
		title.accessibility_name = "Card 5 of %d. The Wychwood road." % CAPTIONS.size()
		subtitle.text = FamilyRide.CAPTION
	elif leaving_yard:
		var heading := "Oren’s cuff" if looking_at_cuff else "Leaving the yard"
		title.text = "2/%d · %s" % [CAPTIONS.size(), heading]
		title.accessibility_name = "Card 2 of %d. %s." % [CAPTIONS.size(), heading]
		subtitle.text = Departure.CUFF_CAPTION if looking_at_cuff else Departure.CAPTION
	elif shrine_detail != SellaAtShrine.KNOT:
		subtitle.text = SellaAtShrine.caption(shrine_detail)
	elif on_porch:
		subtitle.text=Porch.CAPTION
	elif looking_across_yard:
		title.text = "1/%d · Across the yard" % CAPTIONS.size()
		title.accessibility_name = "Card 1 of %d. Across the yard." % CAPTIONS.size()
		subtitle.text = BRAM_CAPTION
	var previous_held_focus := earlier.has_focus()
	var next_held_focus := next.has_focus()
	var detail_held_focus := closer.has_focus()
	_set_card_actions(card)
	closer.visible = card == 2 and looking_at_knot and SellaAtShrine.available(SellaAtShrine.HAND)
	if card == 4 and road_shot == RoadShot.MARE and FamilyRide.available():
		closer.visible = true
		closer.text = "Look back at Sella and Oren"
		closer.accessibility_name = closer.text
		closer.tooltip_text = closer.text
	elif setting is Paintboard:
		closer.visible = true
		_paintboard_copy()
	elif on_porch and Porch.basin(setting) != null and Porch.basin(setting).ready_to_show:
		closer.visible = true
		_basin_copy()
	elif is_instance_valid(wash_hand):
		closer.visible = true
		_washbasin_copy()
	elif is_instance_valid(gate_knot):
		closer.visible = true
		_gate_copy()
	elif leaving_yard:
		closer.visible = not looking_at_cuff
		closer.text = "Look at his sleeve"
		closer.accessibility_name = "Look at Sella’s hand on Oren’s sleeve"
	elif closer.visible:
		closer.text = SellaAtShrine.offered_label(shrine_detail)
		closer.accessibility_name = closer.text
	if road_shot == RoadShot.HAND:
		earlier.text = "Back to the mare"
		earlier.accessibility_name = earlier.text
		earlier.tooltip_text = earlier.text
		next.disabled = false
		next.text = skip.text
		next.accessibility_name = skip.accessibility_name
		skip.text = "Watch again"
		skip.accessibility_name = "Watch Sella cover Oren’s hand again"
		skip.tooltip_text = skip.accessibility_name
	elif road_shot == RoadShot.FAMILY:
		next.disabled = false
		next.text = FamilyRide.FOLLOW
		next.accessibility_name = next.text
	elif card == 4 and CoveredHand.available():
		next.disabled = false
		next.text = VERBS[4]
		next.accessibility_name = next.text
	elif leaving_yard:
		earlier.text = "Back to the window" if looking_at_cuff else "Back to the washbasin"
		earlier.accessibility_name = earlier.text
		earlier.tooltip_text = earlier.text
		next.text = Departure.ROAD
		next.accessibility_name = next.text
	elif on_porch:
		next.text=Porch.TO_KNOT
		next.accessibility_name=next.text
	elif shrine_detail != SellaAtShrine.KNOT:
		earlier.text = "Back to the knot"
		earlier.accessibility_name = "Return to Anwen tying Oren’s cord"
		earlier.tooltip_text = earlier.accessibility_name
	elif card==2 and looking_at_knot:
		earlier.text="Back to Oren"
		earlier.accessibility_name="Look back at Oren and Sella on the porch"
		earlier.tooltip_text=earlier.accessibility_name
	if card == 0 and Breakfast.available():
		earlier.visible = true
		earlier.disabled = false
		earlier.text = "Look at the crow" if looking_across_yard else "Look across the yard"
		earlier.accessibility_name = "Return to Oren’s painted crow" if looking_across_yard else "Look across the yard at Bram Kett"
		earlier.tooltip_text = earlier.accessibility_name
	var actions := _available_actions()
	for i in actions.size():
		var button := actions[i]
		var left := button.get_path_to(actions[posmod(i - 1, actions.size())])
		var right := button.get_path_to(actions[(i + 1) % actions.size()])
		button.focus_neighbor_left = left
		button.focus_previous = left
		button.focus_neighbor_right = right
		button.focus_next = right
	if previous_held_focus and earlier.disabled: next.grab_focus()
	if next_held_focus and next.disabled: skip.grab_focus()
	if detail_held_focus and not closer.visible:
		if looking_at_cuff: earlier.grab_focus()
		else: next.grab_focus()
	reader.scroll_vertical = 0
	_reflow()
	_redraw()

func _hold_paintboard() -> void:
	if setting is Paintboard: (setting as Paintboard).hold_view()

func _paintboard_copy() -> void:
	var board := setting as Paintboard
	subtitle.text = Paintboard.CAPTION if board.portrait else str(CAPTIONS[0][1])
	closer.text = "Look at the crow" if board.portrait else "Look at Oren"
	closer.accessibility_name = closer.text
	closer.tooltip_text = closer.text

func _basin_copy() -> void:
	var keeper := Porch.basin(setting)
	closer.text = keeper.action_label()
	closer.accessibility_name = closer.text
	closer.tooltip_text = closer.text

func _washbasin_copy() -> void:
	closer.text = "Back to the washbasin" if wash_hand.close_view else "Look at Oren’s thumbnail"
	closer.accessibility_name = closer.text
	closer.tooltip_text = closer.text
	subtitle.text = Washbasin.CAPTION if wash_hand.close_view else str(CAPTIONS[1][1])

func _gate_copy() -> void:
	closer.text = "Back to Sella" if gate_knot.close else "Look at the two threads"
	closer.accessibility_name = closer.text
	closer.tooltip_text = closer.text
	subtitle.text = GateKnot.CAPTION if gate_knot.close else str(CAPTIONS[3][1])

func _paintboard_changed() -> void:
	if done or not setting is Paintboard: return
	_paintboard_copy()
	# Reframing the same live card keeps its buttons and current focus intact.
	_reflow()
	_redraw()
	if reread_card < 0 and game.input_router.get_context() == "dialogue": _record_current_card()

func _set_card_actions(card: int) -> void:
	skip.text = "Skip to Greyfen" if preload("res://scripts/campaign_revision.gd").current_cut(game.story_state) and cursor + 1 < CAPTIONS.size() else "Continue to Greyfen"
	skip.accessibility_name = skip.text
	skip.tooltip_text = skip.text
	earlier.text = "Earlier"
	earlier.accessibility_name = "Read the previous card"
	earlier.tooltip_text = earlier.accessibility_name
	next.text = "Return to card %d" % (cursor + 1) if reread_card >= 0 else VERBS[cursor]
	next.accessibility_name = next.text
	earlier.visible = cursor > 0
	earlier.disabled = card == 0

func _available_actions() -> Array[Button]:
	var available: Array[Button] = []
	for button: Button in [earlier, closer, next, skip]:
		if button.visible and not button.disabled: available.append(button)
	return available

func _record_current_card() -> void:
	if not is_instance_valid(game.hud) or not game.hud.has_method("record_scene_caption"): return
	var caption_title := "Sella’s memory · "+str(CAPTIONS[cursor][0])
	if road_shot == RoadShot.HAND:
		_record_caption("scene:painted_crow:keep_it_covered","Sella’s memory · Keep it covered",CoveredHand.CAPTION)
		return
	if road_shot == RoadShot.FAMILY:
		_record_caption("scene:painted_crow:under_anwens_shawl","Sella’s memory · The Wychwood road",FamilyRide.CAPTION)
		return
	if cursor == 0 and setting is Paintboard and (setting as Paintboard).portrait:
		_record_caption("scene:painted_crow:oren_beneath_the_wagon",caption_title,Paintboard.CAPTION)
		return
	if looking_across_yard:
		_record_caption("scene:painted_crow:brams_breakfast","Sella’s memory · Across the yard",BRAM_CAPTION)
		return
	if on_porch:
		_record_caption("scene:painted_crow:porch",caption_title,Porch.CAPTION)
		return
	_record_caption("scene:painted_crow:%d" % cursor,caption_title,str(CAPTIONS[cursor][1]))

func _record_caption(source_id: String, caption_title: String, caption: String) -> void:
	# Continue can reopen the same card after other text was recorded.
	var history = game.hud.get("text_history")
	if history != null:
		for entry: Dictionary in history.entries:
			if entry.get("kind") == "scene" and entry.get("source_id") == source_id: return
	game.hud.record_scene_caption(caption_title,caption,source_id)

func _read_earlier() -> void:
	if done: return
	var card := cursor if reread_card < 0 else reread_card
	if card == 0: return
	reread_card = card - 1
	_show_frame()

func _previous_or_yard() -> void:
	if done or not _assets_ready: return
	var card := cursor if reread_card < 0 else reread_card
	if road_shot == RoadShot.HAND:
		road_shot = RoadShot.MARE
		finish_after_hand = false
		_show_frame(true)
		return
	if leaving_yard:
		if looking_at_cuff: looking_at_cuff = false
		else: leaving_yard = false
		_show_frame(true)
		return
	if card==2 and looking_at_knot:
		if shrine_detail != SellaAtShrine.KNOT:
			shrine_detail = SellaAtShrine.KNOT
		else:
			looking_at_knot=false
		_show_frame(true)
		return
	if card == 0 and Breakfast.available():
		looking_across_yard = not looking_across_yard
		if not looking_across_yard: hold_crow = true
		_show_frame(true)
		if game.input_router.get_context() == "dialogue":
			if looking_across_yard:
				_record_caption("scene:painted_crow:brams_breakfast","Sella’s memory · Across the yard",BRAM_CAPTION)
			elif reread_card < 0: _record_current_card()
		return
	_read_earlier()

func _look_closer() -> void:
	if not done and on_porch:
		var keeper := Porch.basin(setting)
		if keeper != null and keeper.ready_to_show:
			keeper.toggle()
			_basin_copy()
			_reflow()
			_redraw()
		return
	if not done and is_instance_valid(gate_knot):
		gate_knot.turn()
		_gate_copy()
		_reflow()
		_redraw()
		if gate_knot.close and reread_card < 0 and game.input_router.get_context() == "dialogue":
			_record_caption("scene:painted_crow:gate_threads","Sella’s memory · The two threads",GateKnot.CAPTION)
		return
	if not done and is_instance_valid(wash_hand):
		wash_hand.turn()
		_washbasin_copy()
		_reflow()
		_redraw()
		if wash_hand.close_view and reread_card < 0 and game.input_router.get_context() == "dialogue":
			_record_caption("scene:painted_crow:orens_thumbnail", "Sella’s memory · At the washbasin", Washbasin.CAPTION)
		return
	if not done and setting is Paintboard:
		var board := setting as Paintboard
		hold_crow = board.portrait
		board.set_portrait(not board.portrait)
		return
	var card := cursor if reread_card < 0 else reread_card
	if not done and card == 4 and road_shot == RoadShot.MARE and FamilyRide.available():
		road_shot = RoadShot.FAMILY
		_show_frame(true)
		if game.input_router.get_context() == "dialogue" and reread_card < 0: _record_current_card()
		return
	if not done and leaving_yard and not looking_at_cuff:
		looking_at_cuff = true
		_show_frame(true)
		if game.input_router.get_context() == "dialogue" and reread_card < 0:
			_record_caption("scene:painted_crow:turned_cuff", "Sella’s memory · Oren’s cuff", Departure.CUFF_CAPTION)
		return
	if done or card != 2 or not looking_at_knot: return
	shrine_detail = SellaAtShrine.following(shrine_detail)
	_show_frame(true)
	if game.input_router.get_context() == "dialogue" and reread_card < 0 and shrine_detail != SellaAtShrine.KNOT:
		var entry := "scene:painted_crow:shrine_" + str(shrine_detail)
		_record_caption(entry, "Sella’s memory · At the shrine", SellaAtShrine.caption(shrine_detail))

func _next_view_or_card() -> void:
	if done: return
	if not _assets_ready:
		_present_first_frame()
		return
	if road_shot == RoadShot.HAND:
		_close(false)
	elif setting != null and setting.name == &"TheOldStones" and CoveredHand.available():
		road_shot = RoadShot.HAND
		finish_after_hand = reread_card < 0 and game.input_router.get_context() == "dialogue"
		_show_frame(true)
		if reread_card < 0 and game.input_router.get_context() == "dialogue": _record_current_card()
	elif setting is FamilyRide:
		_follow_the_mare(setting)
	elif cursor == 1 and reread_card < 0 and not leaving_yard and Departure.available():
		leaving_yard = true
		_show_frame(true)
		if game.input_router.get_context() == "dialogue":
			_record_caption("scene:painted_crow:leaving_the_yard", "Sella’s memory · Leaving the yard", Departure.CAPTION)
	elif on_porch:
		looking_at_knot=true
		_show_frame(true)
		if game.input_router.get_context() == "dialogue":
			_record_caption("scene:painted_crow:2","Sella’s memory · "+str(CAPTIONS[2][0]),str(CAPTIONS[2][1]))
	else:
		_advance()

func _follow_the_mare(ride: FamilyRide) -> void:
	if done or not is_instance_valid(ride) or setting != ride: return
	road_shot = RoadShot.MARE
	_show_frame(true)
	if game.input_router.get_context() == "dialogue" and reread_card < 0: _record_current_card()

func _hold_final_shot() -> void:
	if road_shot == RoadShot.HAND: finish_after_hand = false

func _hand_settled(hand: CoveredHand) -> void:
	if not done and finish_after_hand and is_instance_valid(hand) and setting == hand and game.input_router.get_context() == "dialogue":
		_close(false)

func _secondary_action() -> void:
	if done: return
	if road_shot == RoadShot.HAND:
		finish_after_hand = false
		_show_frame(true)
	else:
		_close(true)

func _place_token(seat: Marker3D, form: String, card: int) -> void:
	var path := CROW + form + ".tscn"
	var scene := load(path) as PackedScene
	if scene == null:
		push_error("Missing prologue crow: " + path)
		return
	token = scene.instantiate() as Node3D
	seat.add_child(token)
	# The original mesh faces +Z. Lay its actual back on the authored seat.
	var body: MeshInstance3D = token.get_node("FoldedGreyCloth" if card == 3 else "Token")
	token.rotation.x = -PI / 2.0
	token.position.y = -(body.transform * body.get_aabb()).position.z
	if card < 2:
		token.get_node("RedCord").hide()

func _advance() -> void:
	if done: return
	if reread_card >= 0:
		reread_card = -1
		_show_frame()
		return
	if cursor+1 >= CAPTIONS.size():
		_close(false)
		return
	cursor += 1
	game.story_state.set_flag("novel_prologue_cursor",cursor)
	game.story_save_pending = true
	game.call_deferred("_persist_story_action")
	_show_frame()
	_record_current_card()

func _close(skipped: bool) -> void:
	if done: return
	done = true
	game.story_state.set_flag("novel_prologue_closed",true)
	game.story_state.set_flag("novel_prologue_presentation","skipped" if skipped else "witnessed")
	game.story_save_pending = true
	game.call_deferred("_persist_story_action")
	queue_free()
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.dispatchEvent(new CustomEvent('ashen-oath-journey-starting'));", false)
	game._resume_game()
	Input.mouse_mode = previous_mouse
