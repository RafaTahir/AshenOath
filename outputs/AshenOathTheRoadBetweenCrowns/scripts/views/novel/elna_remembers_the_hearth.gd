extends TextureRect
## The room belongs to Elna's recollection. Its own World3D leaves the
## speaking actor, the village camera and the ordinary dialogue controls live.

const SCENE := "res://assets/narrative_props/greyfen/harl_warms_elnas_shoes.tscn"
const MEMORY := "harl_warmed_her_shoes"
const FRAMES := 30.
const SET_DOWN := 2.8
const WorldMaterials = preload("res://scripts/world_material_library.gd")

var panel: Control
var host: Node
var viewport_3d: SubViewport
var subject: Node3D
var lens: Camera3D
var head: Node3D
var hand: Node3D
var heel: Node3D
var other_shoe: Node3D
var seconds := 0.
var next_sample := 0.
var reduced := false
var finished := false

static func show_greeting(game: Node, actor: Node3D, page: Dictionary) -> void:
	if page.get("domestic_memory") != MEMORY or page.get("scene_id") != "widow_elna" or game.current_zone_id != "greyfen": return
	if not is_instance_valid(actor) or actor.get("interaction_id") != "widow_elna" or not actor.is_visible_in_tree(): return
	if not game.zone_root.is_ancestor_of(actor) or not ResourceLoader.exists(SCENE, "PackedScene"): return
	var lower: Control = game.hud.dialogue_layer
	if lower == null or not lower.is_visible_in_tree(): return
	var packed := load(SCENE) as PackedScene
	if packed == null: return
	var figure := packed.instantiate() as Node3D
	if figure == null: return
	var view := new()
	view.name = "ElnaRemembersTheHearth"
	view.panel = lower
	view.host = game
	view.subject = figure
	view.process_mode = Node.PROCESS_MODE_ALWAYS
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.focus_mode = Control.FOCUS_NONE
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_SCALE
	# Same canvas as the speech panel, underneath its controls and text.
	var canvas := lower.get_parent()
	canvas.add_child(view)
	canvas.move_child(view, lower.get_index())
	if not view._make_room():
		view.retire()
		return
	actor.tree_exiting.connect(view.retire, CONNECT_ONE_SHOT)
	game.hud.dialogue_speech_interrupted.connect(view.retire, CONNECT_ONE_SHOT)
	game.hud.dialogue_closed.connect(view.retire, CONNECT_ONE_SHOT)
	lower.visibility_changed.connect(view._panel_changed)
	lower.item_rect_changed.connect(view._layout)
	view.get_viewport().size_changed.connect(view._layout)
	view._layout()
	view._sample()

func _make_room() -> bool:
	viewport_3d = SubViewport.new()
	viewport_3d.own_world_3d = true
	viewport_3d.disable_3d = false
	viewport_3d.gui_disable_input = true
	viewport_3d.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport_3d)
	viewport_3d.add_child(subject)
	head = subject.get_node_or_null("HarlFace") as Node3D
	hand = subject.get_node_or_null("HarlFingers") as Node3D
	heel = subject.get_node_or_null("LeftHeel") as Node3D
	other_shoe = subject.get_node_or_null("RightShoe") as Node3D
	if head == null or hand == null or heel == null or other_shoe == null: return false
	var surroundings := WorldEnvironment.new()
	var dusk := Environment.new()
	dusk.background_mode = Environment.BG_COLOR
	dusk.background_color = Color("#241f1c")
	dusk.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	dusk.ambient_light_color = Color("#bbb7b2")
	dusk.ambient_light_energy = .70
	surroundings.environment = dusk
	viewport_3d.add_child(surroundings)
	var fire := OmniLight3D.new()
	fire.position = Vector3(-.53,.30,.91)
	fire.omni_range = 3.4
	fire.light_color = Color("#ffba80")
	fire.light_energy = 2.35
	fire.shadow_enabled = true
	viewport_3d.add_child(fire)
	var daylight := DirectionalLight3D.new()
	daylight.rotation_degrees = Vector3(-51,-35,0)
	daylight.light_color = Color("#d1d6d7")
	daylight.light_energy = .62
	viewport_3d.add_child(daylight)
	_room_surface(Vector3(4.8,.12,4.2),Vector3(0,-.067,0),"cobblestone",Color("#776f63"))
	_room_surface(Vector3(4.8,2.65,.13),Vector3(0,1.28,-1.05),"plaster",Color("#988c78"))
	_room_surface(Vector3(.14,2.65,.17),Vector3(-1.05,1.28,-.96),"timber",Color("#77685a"))
	_room_surface(Vector3(4.8,.14,.15),Vector3(0,.10,-.94),"timber",Color("#77685a"))
	lens = Camera3D.new()
	lens.fov = 36.
	lens.near = .025
	viewport_3d.add_child(lens)
	lens.make_current()
	texture = viewport_3d.get_texture()
	reduced = is_instance_valid(host.settings) and bool(host.settings.settings.get("reduced_motion",false))
	return true

func _room_surface(dimensions: Vector3, point: Vector3, surface: String, color: Color) -> void:
	var board := MeshInstance3D.new()
	board.position = point
	board.mesh = WorldMaterials.make_tiled_box(dimensions,point)
	if is_instance_valid(host.world_materials):
		var quality := str(host.settings.settings.get("quality_preset","balanced")) if is_instance_valid(host.settings) else "balanced"
		board.material_override = host.world_materials.get_material(surface, quality, color, 0., false)
	viewport_3d.add_child(board)

func _layout() -> void:
	if finished or not is_instance_valid(lens): return
	var display := get_viewport().get_visible_rect()
	var edge := clampf(panel.get_global_rect().position.y,0.,display.size.y)
	visible = edge >= 68. and display.size.x >= 96.
	if not visible: return
	position = display.position
	size = Vector2(display.size.x,edge)
	# Limit the framebuffer independently of browser pixel density.
	var scale_factor := minf(1., 1440./maxf(size.x,size.y))
	viewport_3d.size = Vector2i((size*scale_factor).round())
	_sample()

func _process(delta: float) -> void:
	if finished or reduced or not is_visible_in_tree() or seconds >= SET_DOWN+.72: return
	seconds += delta
	next_sample -= delta
	if next_sample > 0.: return
	next_sample = 1./FRAMES
	_sample()

func _sample() -> void:
	if finished or not is_visible_in_tree() or not is_instance_valid(lens): return
	var progress := .76 if reduced else clampf(seconds/SET_DOWN,0.,1.)
	subject.set_progress(progress,reduced)
	var face := head.global_position
	var fingertips := hand.global_position
	var left := heel.global_position
	var right := other_shoe.global_position
	var shoes := left.lerp(right,.29)
	var angle := Vector3(.56,.24,1.).normalized()
	var focus := shoes.lerp(face,.51)
	var points := PackedVector3Array([left,right,fingertips,face])
	# We see whose hands they are first. The heel then takes up the frame
	# on the word about burning it, with the other shoe still beside it.
	var closer := .0 if reduced else smoothstep(1.5,SET_DOWN+.60,seconds)
	var detail := shoes.lerp(fingertips,.24)
	focus = focus.lerp(detail,closer)
	points[3] = face.lerp(detail,closer)
	var right_axis := Vector3.UP.cross(angle).normalized()
	var up := angle.cross(right_axis)
	var aspect := float(viewport_3d.size.x)/maxf(1.,float(viewport_3d.size.y))
	var tangent := tan(deg_to_rad(lens.fov*.5))
	var distance := lerpf(.95,.45,closer)
	for point: Vector3 in points:
		var offset := point-focus
		var depth := offset.dot(angle)
		distance = maxf(distance,depth+maxf((absf(offset.dot(up))+.082)/tangent,(absf(offset.dot(right_axis))+.096)/(aspect*tangent)))
	lens.position = focus+angle*distance
	lens.look_at(focus,Vector3.UP)
	viewport_3d.render_target_update_mode = SubViewport.UPDATE_ONCE

func _panel_changed() -> void:
	if not panel.is_visible_in_tree(): retire()

func retire() -> void:
	if finished: return
	finished = true
	hide()
	queue_free()
