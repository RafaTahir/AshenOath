extends Node3D

## A stationary leisure action, owned and interrupted by StoryActivities.
const Presence = preload("res://scripts/character_presence.gd")
const BankAudio = preload("res://scripts/views/fishing_bank_audio.gd")
var bank_audio: BankAudio
var host
var owner_service
var station: Node3D
var rig: Node3D
var rod: Node3D
var line: MeshInstance3D
var bobber: MeshInstance3D
var overlay: CanvasLayer
var status: Label
var action: Button
var tension_meter: ProgressBar
var catch_meter: ProgressBar
var gauges: HBoxContainer
var leave: Button
var caught_fish: Node3D
var easy_line := true
var tap_to_reel := false
var stage := "ready"
var elapsed := 0.0
var tension := 0.0
var landed := 0.0
var reeling := false
var start_position := Vector3.ZERO
var water := Vector3.ZERO
var catch_id := "river_dace"
var closed := false
var line_mesh := ImmediateMesh.new()

func begin(service, area: Node3D, endpoint: Vector3) -> bool:
	host = service.host
	owner_service = service
	station = area
	if not service.safe_station(area) or host.inventory.fresh_fish_count() >= service.FRESH_FISH_LIMIT: return false
	if not Presence.claim(host.player,"work",get_instance_id()): return false
	host.player.set_meta("cast_work_cancel",finish)
	tap_to_reel = bool(host.hud._current_settings().get("tap_to_reel_when_fishing", false))
	start_position = host.player.global_position
	water = endpoint
	host.player._request_equipment(host.player.weapon_mode,host.player.get_selected_blade_id(),false)
	host.input_router.set_ui_context("minigame")
	rig = Node3D.new()
	add_child(rig)
	rod = (load("res://assets/everyday/fishing_rod.glb") as PackedScene).instantiate()
	rig.add_child(rod)
	line = MeshInstance3D.new()
	line.mesh = line_mesh
	line.material_override = host._mat(Color(0.57,0.5,0.33))
	rig.add_child(line)
	bobber = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.045
	sphere.height = 0.09
	bobber.mesh = sphere
	bobber.material_override = host._mat(Color(0.88,0.65,0.28))
	rig.add_child(bobber)
	bobber.global_position = water
	bank_audio = BankAudio.new()
	add_child(bank_audio)
	_ui()
	return true

func _ui() -> void:
	overlay = CanvasLayer.new()
	overlay.layer = 65
	add_child(overlay)
	var dock := VBoxContainer.new()
	dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock.alignment = BoxContainer.ALIGNMENT_END
	overlay.add_child(dock)
	dock.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	dock.add_child(panel)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.055, 0.065, 0.06, 0.93)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	panel.add_child(column)
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.text = "Cast and watch for the float to dip.  " + _pack_status()
	column.add_child(status)
	gauges = HBoxContainer.new()
	column.add_child(gauges)
	tension_meter = _make_gauge("Line tension")
	catch_meter = _make_gauge("Fish brought in")
	gauges.hide()
	var row := HBoxContainer.new()
	column.add_child(row)
	action = Button.new()
	action.text = "Cast"
	action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(action)
	action.button_down.connect(_press)
	action.button_up.connect(_release_reel)
	leave = Button.new()
	leave.text = "Return the rod"
	row.add_child(leave)
	leave.pressed.connect(finish)
	_fit_ui(dock)
	get_viewport().size_changed.connect(_fit_ui.bind(dock))
	action.grab_focus()

func _fit_ui(dock: Control) -> void:
	var size_on_screen := get_viewport().get_visible_rect().size
	var metrics: Dictionary = host.hud.state._display_metrics
	var layout := preload("res://scripts/hud_layout_policy.gd").resolve(size_on_screen, metrics, host.hud.story_text_scale, host.hud.input_device)
	var safe: Rect2 = layout.safe_rect
	var margin: float = layout.margin
	dock.offset_left = safe.position.x + margin
	dock.offset_right = safe.end.x - size_on_screen.x - margin
	dock.offset_top = safe.position.y + margin
	dock.offset_bottom = safe.end.y - size_on_screen.y - margin
	status.add_theme_font_size_override("font_size", int(layout.fonts.body))
	for button: Button in [action, leave]:
		button.custom_minimum_size.y = float(layout.button_min_height)
		button.add_theme_font_size_override("font_size", int(layout.fonts.button))
	for column: Node in gauges.get_children():
		for control: Control in column.get_children():
			control.add_theme_font_size_override("font_size", int(layout.fonts.caption))

func _make_gauge(title: String) -> ProgressBar:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gauges.add_child(column)
	var label := Label.new()
	label.text = title
	column.add_child(label)
	var bar := ProgressBar.new()
	bar.show_percentage = true
	bar.step = 1.0
	column.add_child(bar)
	return bar

func _release_reel() -> void:
	if not tap_to_reel:
		reeling = false

func _unhandled_input(event: InputEvent) -> void:
	if not closed and is_instance_valid(overlay) and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		finish()

func _pack_status() -> String:
	return "Fish in pack %d/%d." % [host.inventory.fresh_fish_count(), owner_service.FRESH_FISH_LIMIT]

func _press() -> void:
	if closed: return
	if stage in ["ready", "caught"]:
		if host.inventory.fresh_fish_count() >= owner_service.FRESH_FISH_LIMIT:
			status.text = "Your pack is full. Cook a meal or see whether Nessa is buying."
			action.disabled = true
			leave.grab_focus()
			return
		if is_instance_valid(caught_fish):
			caught_fish.queue_free()
			caught_fish = null
		stage = "waiting"
		bank_audio.sound(BankAudio.Cue.CAST, host.audio)
		status.text = "Watch the float. Strike when it dips."
		gauges.hide()
		elapsed = 0.0
		var catches := int(host.story_state.get_flag("everyday_fish_catches",0))
		catch_id = "copper_perch" if catches % 4 == 3 else "river_dace"
		action.text = "Wait for the dip"
	elif stage == "bite":
		stage = "reeling"
		bank_audio.stop()
		tension = 0.35
		landed = 0.0
		elapsed = 0.0
		easy_line = true
		gauges.show()
		tension_meter.value = tension * 100.0
		catch_meter.value = 0.0
		reeling = true
		action.text = "Ease the line" if tap_to_reel else "Hold to reel"
	elif stage == "reeling":
		if tap_to_reel:
			reeling = not reeling
			action.text = "Ease the line" if reeling else "Reel in"
		else:
			reeling = true
	elif stage == "waiting":
		bank_audio.stop()
		stage = "ready"
		action.text = "Cast again"
		status.text = "Too early. The fish keeps its distance."

func _physics_process(delta: float) -> void:
	if closed:
		return
	if not is_instance_valid(host) or not is_instance_valid(station):
		finish()
		return
	if not owner_service.safe_station(station) or host.player.global_position.distance_to(start_position)>0.4 or host.player.hurt_react_time>0.0 or str(host.input_router.input_context) != "minigame":
		finish()
		return
	if host.player.equipment_loadout.is_transitioning(): return
	host.player.animation_driver.set_life_activity("fishing")
	var direction: Vector3 = (water-host.player.global_position).normalized()
	var hand: Vector3 = host.player.global_position+Vector3.UP*1.05+direction*0.35
	host.player.face_target(water)
	var skeleton: Skeleton3D = host.player.animation_driver.skeleton
	if is_instance_valid(skeleton):
		for alias: String in ["hand_r","Hand_R","RightHand"]:
			var bone := skeleton.find_bone(alias)
			if bone >= 0:
				hand = skeleton.to_global(skeleton.get_bone_global_pose(bone).origin)
				break
	rod.global_position = hand
	rod.look_at(hand+direction+Vector3.UP*0.25)
	rod.rotate_object_local(Vector3.RIGHT,-PI*0.5)
	elapsed += delta
	if stage == "waiting":
		if elapsed >= 3.0+float(int(host.story_state.get_flag("everyday_fish_catches",0))%3):
			stage = "bite"
			elapsed = 0.0
			action.text = "Strike"
			status.text = "The float dips."
			bank_audio.sound(BankAudio.Cue.BITE, host.audio)
	elif stage == "bite" and elapsed > 1.6:
		stage = "ready"
		action.text = "Cast again"
		status.text = "The bite has passed."
	elif stage == "reeling":
		tension = clampf(tension+delta*((0.22 if catch_id=="copper_perch" else 0.17) if reeling else -0.3),0.0,1.0)
		landed = clampf(landed + delta * (0.2 if reeling else -0.035), 0.0, 1.0)
		tension_meter.value = tension * 100.0
		catch_meter.value = landed * 100.0
		if tension >= 0.72:
			easy_line = false
		elif tension <= 0.48:
			easy_line = true
		if easy_line:
			status.text = "The fish is coming closer." if reeling else ("Tap to reel in." if tap_to_reel else "Hold to bring the fish closer.")
		elif reeling:
			status.text = "Tap to ease the pull." if tap_to_reel else "Release to ease the pull."
		else:
			status.text = "The line is easing."
		if tension>=1.0:
			stage="ready"
			reeling=false
			action.text="Cast again"
			status.text="The fish slips the hook. Release sooner on the next cast."
			gauges.hide()
		elif landed>=1.0: _land()
	var in_water := stage in ["waiting", "bite", "reeling"]
	line.visible = in_water
	bobber.visible = in_water
	if not in_water:
		if is_instance_valid(caught_fish):
			var grip := hand
			if is_instance_valid(skeleton):
				for hand_name: String in ["hand_l", "Hand_L", "LeftHand"]:
					var left_hand := skeleton.find_bone(hand_name)
					if left_hand >= 0:
						grip = skeleton.to_global(skeleton.get_bone_global_pose(left_hand).origin)
						break
			caught_fish.global_position = grip + Vector3.DOWN * 0.1
		return
	var tip := rod.to_global(Vector3(0, 1.8, 0))
	var float_at := water + Vector3.UP * sin(elapsed * 3.0) * 0.025
	if stage == "waiting" and elapsed < 0.45:
		var cast := elapsed / 0.45
		float_at = tip.lerp(float_at, cast) + Vector3.UP * sin(PI * cast) * 0.45
	elif stage == "bite":
		float_at.y -= 0.14
	elif stage == "reeling":
		var near_bank := Vector3(hand.x, water.y, hand.z) + Vector3(direction.x, 0, direction.z) * 0.5
		float_at = float_at.lerp(near_bank, landed)
	bobber.global_position = float_at
	line_mesh.clear_surfaces()
	line_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	line_mesh.surface_add_vertex(line.to_local(tip))
	line_mesh.surface_add_vertex(line.to_local(bobber.global_position))
	line_mesh.surface_end()

func _land() -> void:
	stage = "caught"
	reeling = false
	gauges.hide()
	if host.inventory.fresh_fish_count() < owner_service.FRESH_FISH_LIMIT:
		host.story_state.set_flag("everyday_fish_catches", int(host.story_state.get_flag("everyday_fish_catches", 0)) + 1)
		host.inventory.add_item(catch_id, 1)
		bank_audio.sound(BankAudio.Cue.LAND, host.audio)
		owner_service.persist()
		caught_fish = (load("res://assets/everyday/" + catch_id + ".glb") as PackedScene).instantiate()
		rig.add_child(caught_fish)
		caught_fish.global_position = host.player.global_position + Vector3.UP * 1.1
		status.text = "Caught %s.  %s" % [host.inventory.get_item_name(catch_id), _pack_status()]
	else:
		status.text = "Your pack is full. The fish goes back into the water."
	action.text = "Cast again"
	if host.inventory.fresh_fish_count() >= owner_service.FRESH_FISH_LIMIT:
		action.text = "Pack full"
		action.disabled = true
		leave.grab_focus()

func finish() -> void:
	if closed:return
	closed=true
	if is_instance_valid(bank_audio): bank_audio.stop()
	if is_instance_valid(host) and is_instance_valid(host.player) and host.player.get_meta("cast_work_owner", 0) == get_instance_id():
		host.player.animation_driver.clear_life_activity()
		Presence.release(host.player, "work", get_instance_id())
		if not get_tree().paused and str(host.input_router.input_context)=="minigame":
			host.input_router.set_gameplay_context()
	queue_free()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT] and is_instance_valid(host):
		finish()

func _exit_tree() -> void:
	if not closed: finish()
