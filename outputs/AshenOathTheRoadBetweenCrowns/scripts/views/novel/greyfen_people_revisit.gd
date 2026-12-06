extends "res://scripts/views/novel/broken_cart_inspection.gd"

## Journal inspections already handle touch, controller focus and the paused HUD.
## These pages reuse the performed world scenes and the same actor poses.
const Release = preload("res://scripts/views/novel/tor_lets_go_of_the_chain.gd")
const Smith = preload("res://scripts/views/novel/tor_feeds_the_chain.gd")
const Breakfast = preload("res://scripts/views/novel/bera_breakfast_revisit.gd")
const Passenger = preload("res://scripts/views/novel/passenger_keeps_his_pot.gd")
const Ground = preload("res://scripts/world_material_library.gd")
const MOMENTS := {
	"boots_and_supper":{"title":"Bera at the soup pot", "button":"Revisit Bera at the soup pot", "source":Breakfast, "next":["Watch her take the bread and broom", "Remember Bera’s reply"]},
	"chain_wedge":{"title":"Tor at the yew", "button":"Revisit Tor at the yew", "source":Smith, "next":["Watch his hands", "After the last stroke"]},
	"blanket_count":{"title":"The man with the pot", "button":"Revisit the man with the pot", "source":Passenger, "next":["Look at his hands", "Look up at him"]}
}
const READER := "GreyfenPeopleRevisit"
var host: Node
var shots: Array
var scene: Node3D
var lens: Camera3D
var draw_remaining := 0.
var is_still := false

static func earned(state: Node, id: String) -> bool:
	if id == Breakfast.ID: return Breakfast.earned(state)
	if not is_instance_valid(state) or state.get_flag("novel_edition",0) != 1 or not MOMENTS.has(id): return false
	return int(state.get_flag("novel_step_"+id,0)) >= 1 or bool(state.get_flag("novel_done_"+id,false))

static func from_journal(game: Node, button: Button, id: String) -> void:
	if not is_instance_valid(game) or not is_instance_valid(button) or not button.is_visible_in_tree(): return
	if not game.get_tree().paused or game.input_router.get_context() != "journal" or not earned(game.story_state,id): return
	if game.hud.has_node(READER): return
	var pack := str({"chain_wedge": "novel_greyfen_tor", "boots_and_supper": "novel_greyfen_bera", "blanket_count": "novel_greyfen_passenger"}.get(id, ""))
	var packs: Node = game.runtime_packs
	if packs != null and packs.needs_story_pack(pack):
		button.disabled = true
		var title := button.text
		button.text = "Downloading scene…"
		var ready: bool = await packs.ensure_story_pack(pack, func() -> bool:
			return is_instance_valid(button) and button.is_visible_in_tree() and game.input_router.get_context() == "journal"
		)
		if not is_instance_valid(button):
			return
		button.disabled = false
		button.text = title if ready else "Retry scene download"
		if not ready or not button.is_visible_in_tree() or game.input_router.get_context() != "journal" or game.hud.has_node(READER):
			return
	var source: GDScript = MOMENTS[id].source
	var entry: Dictionary = Breakfast.passage(game.hud.text_history.entries) if id == Breakfast.ID else source.passage()
	if entry.get("shots",[]).is_empty(): return
	var reader := new()
	reader.name = READER
	reader.layer = 105
	reader.process_mode = Node.PROCESS_MODE_ALWAYS
	reader.host = game
	reader._hud = game.hud
	reader._router = game.input_router
	reader._return_focus = button
	reader._clue = id
	reader.shots = entry.shots.duplicate()
	if id == "chain_wedge" and Release.earned(game.story_state):
		reader.shots.append_array(Release.passage().get("shots", []))
	game.hud.add_child(reader)
	reader._open()
	button.tree_exiting.connect(reader._close,CONNECT_ONE_SHOT)
	button.visibility_changed.connect(reader._caller_changed)
	game.input_router.input_context_changed.connect(reader._context_changed)

func _caller_changed() -> void:
	if not is_instance_valid(_return_focus) or not _return_focus.is_visible_in_tree(): _close()

func _context_changed(now: String) -> void:
	if now != "journal": _close()

func _close() -> void:
	if is_instance_valid(_return_focus) and (_return_focus.is_queued_for_deletion() or not _return_focus.is_visible_in_tree() or _router.get_context() != "journal"):
		_return_focus = null
	super._close()

func _build_stage() -> void:
	var world := WorldEnvironment.new()
	var weather := Environment.new()
	weather.background_mode = Environment.BG_COLOR
	weather.background_color = Color("#414949")
	weather.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	weather.ambient_light_color = Color("#d1d5db")
	weather.ambient_light_energy = .75
	world.environment = weather
	_viewport.add_child(world)
	var daylight := DirectionalLight3D.new()
	daylight.light_color = Color("#fae7c8")
	daylight.light_energy = 1.05
	daylight.shadow_enabled = true
	daylight.rotation_degrees = Vector3(-46.,-32.,0.)
	_viewport.add_child(daylight)
	# Let the chair legs and Tor's knee meet the ground in the journal, too.
	var ground := MeshInstance3D.new()
	ground.position.y = -.052
	ground.mesh = Ground.make_tiled_box(Vector3(20.,.086,20.),ground.position)
	if is_instance_valid(host.world_materials):
		var quality := str(_setting("quality_preset","balanced"))
		ground.material_override = host.world_materials.get_material("cobblestone",quality,Color("#746e60"),0.,false)
	else:
		var earth := StandardMaterial3D.new()
		earth.albedo_color = Color("#746e60")
		earth.roughness = .96
		ground.material_override = earth
	_viewport.add_child(ground)
	lens = Camera3D.new()
	lens.near = .025
	_viewport.add_child(lens)
	lens.make_current()
	_viewport.audio_listener_enable_3d = true
	is_still = bool(_setting("reduced_motion",false))

func _advance() -> void:
	# These independent native scenes do not have the Broken Cart knife stage.
	if _closed or not _advance_button.visible or _step + 1 >= shots.size(): return
	_step += 1
	_show_step()

func _after_stroke() -> bool:
	return _clue == "chain_wedge" and _step == 2

func _show_step() -> void:
	var info: Dictionary = MOMENTS[_clue]
	var shot: Dictionary = shots[_step]
	_title.text = info.title
	_caption.text = shot.caption
	_advance_button.visible = _step < shots.size()-1
	if _advance_button.visible: _advance_button.text = info.next[_step]
	_return_button.text = "Back to the journal"
	(_advance_button if _advance_button.visible else _return_button).grab_focus()
	if _clue == Breakfast.ID:
		_show_breakfast(shot)
		return
	# A still reader keeps the same held pose and framing as captions advance.
	if is_still and is_instance_valid(scene) and not _after_stroke(): return
	if is_instance_valid(scene):
		_viewport.remove_child(scene)
		scene.queue_free()
	var path: String = Smith.SCENE if _clue == "chain_wedge" else Passenger.SCENE
	if _after_stroke(): path = Release.SCENE
	var packed := load(path) as PackedScene
	if packed == null:
		_close()
		return
	scene = packed.instantiate() as Node3D
	_viewport.add_child(scene)
	if _after_stroke(): scene.show_release(is_still)
	elif _clue == "chain_wedge": scene.call("show_action",_step,is_still,host.audio)
	else: scene.call("show_action",_step,is_still)
	_frame()
	draw_remaining = 0. if is_still else float(shot.seconds)+.15
	_redraw()

func _show_breakfast(shot: Dictionary) -> void:
	var breakfast := scene as Breakfast
	if breakfast == null:
		breakfast = Breakfast.new()
		scene = breakfast
		_viewport.add_child(breakfast)
		if not breakfast.mount(host):
			_close()
			return
	breakfast.show_action(_step, is_still)
	draw_remaining = 0. if is_still else float(shot.seconds) + .15
	_redraw()

func _frame() -> void:
	if not is_instance_valid(scene): return
	if scene is Breakfast:
		(scene as Breakfast).frame(lens, _shot_container.size)
		return
	var shot: Dictionary = shots[0 if is_still and not _after_stroke() else _step]
	var focus := scene.find_child(str(shot.subject).trim_prefix("node:"),true,false) as Node3D
	if focus == null: return
	var point := focus.global_position
	var distance := float(shot.distance)
	var framing := str(shot.framing)
	if is_still and _clue == "chain_wedge" and not _after_stroke():
		var chain := scene.get_node_or_null("ChainThroughStone") as Node3D
		if chain != null: point = point.lerp(chain.global_position,.40)
		distance = 1.62
	var size := _shot_container.size
	if size.x > 0. and size.y > size.x: distance *= minf(1.7,size.y/size.x)
	lens.fov = 37. if framing == "insert" else (57. if framing == "wide" else 40.)
	var angle := deg_to_rad(float(shot.get("elevation_degrees",8.)))
	var axis: Vector3 = shot.axis
	lens.position = point + distance*(axis.normalized()*cos(angle)+Vector3.UP*sin(angle))
	lens.look_at(point,Vector3.UP)

func _redraw() -> void:
	_frame()
	if is_instance_valid(_viewport):
		_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if draw_remaining > 0. else SubViewport.UPDATE_ONCE

func _process(delta: float) -> void:
	if _closed: return
	if not get_tree().paused or not is_instance_valid(_return_focus) or _return_focus.is_queued_for_deletion():
		_close()
		return
	super._process(delta)
	if draw_remaining > 0.:
		draw_remaining = maxf(0.,draw_remaining-delta)
		if draw_remaining == 0.: _redraw()
