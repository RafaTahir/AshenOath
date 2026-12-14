extends TextureRect

const TOPIC := "rook_carters_sign"
const PAGE_ID := "greyfen:rook:north_road_rope"
const TAG := "north_road_provisions"
const ART := "res://assets/narrative_props/greyfen/rook_hands_over_the_road_rope.tscn"
const Carry = preload("res://scripts/views/novel/rook_holds_the_road_provisions.gd")
const Cast = preload("res://scripts/story_cast_profile.gd")
const Materials = preload("res://scripts/world_material_library.gd")

var panel: Control
var hud: Node
var talk: Node
var host: Node
var speaker: Node3D
var zone: Node3D
var view: SubViewport
var lens: Camera3D
var coil: MeshInstance3D
var giver: MeshInstance3D
var receiver: MeshInstance3D
var giver_seat := Vector3.ZERO
var receiver_seat := Vector3.ZERO
var start := 0.
var held_at := -1.
var last_sample := -1.
var still := false
var closed := false

static func bind_topic(game: Node, rook: Node3D, topic: Dictionary) -> void:
	var pages: Array = topic.get("pages", [])
	if topic.get("topic_id") != TOPIC or pages.size() < 2 or pages[0].get("speaker_id") != "player" or pages[1].get("beat") != "show": return
	if not _on_departure(game,rook) or not _free_hands(game,rook) or not ResourceLoader.exists(ART,"PackedScene"): return
	for row: Dictionary in game.hud.text_history.entries:
		if row.get("source_id") == PAGE_ID: return
	# Each original voiced page already has its stable source and take ID.
	# The insert has its own narrator page before Rook needs two empty palms.
	pages[0][TAG] = "carry"
	var exchange: Dictionary = pages[0].duplicate(true)
	exchange.merge({"speaker":"At the north turning", "speaker_id":"narrator", "text_id":PAGE_ID,
		"novel_line_kind":"narration", "text":"Rook slips the short coil of rope from under his arm. Kael takes its weight, and Rook lets go.",
		"performance":{"framing":"authored_two_shot","gesture":"","listener_gesture":""}, "beat":"road_rope"}, true)
	exchange[TAG] = "give"
	pages.insert(1, exchange)

static func _on_departure(game: Node, rook: Node3D) -> bool:
	if not is_instance_valid(rook) or not is_instance_valid(game.player) or game.current_zone_id != "greyfen" or not is_instance_valid(game.zone_root): return false
	if not rook.is_visible_in_tree() or not rook.is_interaction_enabled() or Cast.registered_actor(game.zone_root,"rook") != rook: return false
	if not is_instance_valid(game.story_state) or int(game.story_state.get_flag("novel_edition",0)) != 1 or not is_instance_valid(game.quests): return false
	if not game.quests.is_active("main_road_of_crows") or not game.quests.is_objective_done("main_road_of_crows","speak_anwen"): return false
	if game.zone_transition_pending or game.zone_load_request_pending or not game.pending_player_restore.is_empty() or game._journey_load_pending(): return false
	if game.player.health_component.dead or game._story_has_active_combat() or rook.global_position.distance_squared_to(game.player.global_position)>13.: return false
	if (game.progression != null and game.progression.visited_sectors.get("wychwood",false)) or (game.seamless_world != null and game.seamless_world.discovered_sectors.get("wychwood",false)): return false
	for discovery: String in ["bram","sella","oren","vargan_wire","drag_marks","evidence_ready","fight_ghoulkin"]:
		if game.quests.is_objective_done("main_road_of_crows",discovery): return false
	return true

static func _free_hands(game: Node, rook: Node3D) -> bool:
	var player: Node = game.player
	if player.equipment_loadout.is_drawn() or player.equipment_loadout.is_transitioning() or player.bow_drawing or player.field_tool_aiming or player.beam_cast_state != "": return false
	if player.has_node(^"OpeningWaterCup") or player.has_node(^"NovelBurden") or player.has_node(^"StoryWorkBundle") or player.has_meta("cast_work_owner"): return false
	if rook.has_meta("cast_work_owner") or rook.has_meta("cast_social_owner") or rook.has_meta("cast_cinematic_owner"): return false
	var speaking := rook.get_node_or_null("StoryPerformance")
	if not is_instance_valid(speaking) or not speaking.active or speaking.listener != player or rook.get_meta("cast_dialogue_owner",0) != speaking.get_instance_id(): return false
	var p01: Node = player.animation_driver
	var c02: Node = speaking.driver
	if not is_instance_valid(c02) or not is_instance_valid(p01) or c02.dead or c02.distance_suspended or c02.novel_injury == &"novel_rook_ribs": return false
	if is_instance_valid(p01.story_prop) or is_instance_valid(c02.story_prop): return false
	if not is_instance_valid(c02.character_root) or not is_instance_valid(p01.character_root): return false
	var body := c02.character_root.find_child("C02_MotionFittedAssembly",true,false) as MeshInstance3D
	if body == null or body.skin == null or body.layers == 0 or not body.is_visible_in_tree(): return false
	if p01.character_root.find_child("P01_MotionFittedAssembly",true,false) == null: return false
	var source := c02.get_skeleton() as Skeleton3D
	var partner := p01.get_skeleton() as Skeleton3D
	if source == null or partner == null or source.has_node(^"SivsPailInRooksHand"): return false
	var baskets := partner.get_node_or_null(^"GreyfenHouseholdCarrierBelt") as Node3D
	if baskets != null and baskets.is_visible_in_tree(): return false
	if game.zone_root.has_node(^"GreyfenGateHandcart/SivAndTheSecondPail"): return false
	return _sockets_clear(source,[&"hand_l",&"hand_r"]) and _sockets_clear(partner,[&"hand_r"])

static func _sockets_clear(rig: Skeleton3D, bones: Array) -> bool:
	for part: Node in rig.get_children():
		var socket := part as BoneAttachment3D
		if socket == null or socket.bone_name not in bones: continue
		for obj: GeometryInstance3D in socket.find_children("*","GeometryInstance3D",true,false):
			if obj.layers != 0 and obj.is_visible_in_tree(): return false
	return true

static func show_page(game: Node, rook: Node3D, page: Dictionary) -> void:
	if not _on_departure(game,rook) or not _free_hands(game,rook): return
	var native := load(ART) as PackedScene
	if native == null: return
	if page[TAG] == "carry":
		Carry.begin_carry(game,rook,native)
		return
	var panel_ := game.hud.dialogue_layer as Control
	if panel_ == null or not panel_.is_visible_in_tree(): return
	var shot := new()
	shot.name = "TheShortRoadCoil"
	shot.host = game
	shot.speaker = rook
	shot.zone = game.zone_root
	shot.panel = panel_
	shot.hud = game.hud
	shot.talk = rook.get_node("StoryPerformance")
	shot.start = float(shot.talk.elapsed)
	shot.still = is_instance_valid(game.settings) and bool(game.settings.settings.get("reduced_motion",false))
	shot.process_mode = Node.PROCESS_MODE_ALWAYS
	shot.accessibility_name = str(page.text)
	shot.focus_mode = Control.FOCUS_NONE
	shot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shot.stretch_mode = TextureRect.STRETCH_SCALE
	var canvas := panel_.get_parent()
	canvas.add_child(shot)
	canvas.move_child(shot,panel_.get_index())
	shot._build(native)
	game.hud.dialogue_speech_interrupted.connect(shot.retire,CONNECT_ONE_SHOT)
	game.hud.dialogue_closed.connect(shot.retire,CONNECT_ONE_SHOT)
	rook.tree_exiting.connect(shot.retire,CONNECT_ONE_SHOT)
	panel_.visibility_changed.connect(shot._fit)
	panel_.item_rect_changed.connect(shot._fit)
	shot.get_viewport().size_changed.connect(shot._fit)
	shot._fit()

func _build(native: PackedScene) -> void:
	view = SubViewport.new()
	view.own_world_3d = true
	view.gui_disable_input = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(view)
	var props := native.instantiate() as Node3D
	view.add_child(props)
	giver = props.get_node("Provisions/RooksHand")
	receiver = props.get_node("Provisions/KaelsHand")
	props.get_node("Provisions/NessasLoaf").hide()
	coil = props.get_node("ShortCoil")
	giver_seat = coil.mesh.get_meta("rook_offset")
	receiver_seat = coil.mesh.get_meta("kael_offset")
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("#44483c")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("#e1dfce")
	environment.environment.ambient_light_energy = .82
	view.add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-49,-37,9)
	sun.light_color = Color("#ffebcb")
	sun.light_energy = 1.05
	sun.shadow_enabled = true
	view.add_child(sun)
	var lane := MeshInstance3D.new()
	lane.position = Vector3(0,-.96,0)
	lane.mesh = Materials.make_tiled_box(Vector3(6,.12,6),lane.position)
	if is_instance_valid(host.world_materials):
		lane.material_override = host.world_materials.get_material("cobblestone","balanced",Color("#837d6b"),0.,false)
	view.add_child(lane)
	lens = Camera3D.new()
	lens.near = .022
	lens.fov = 32.
	view.add_child(lens)
	lens.position = Vector3(.018,.396,.286)
	lens.look_at(Vector3(0,.004,0),Vector3.UP)
	lens.make_current()
	texture = view.get_texture()

func _fit() -> void:
	if closed or not is_instance_valid(panel) or not is_instance_valid(lens) or not is_instance_valid(talk): return
	var screen := get_viewport().get_visible_rect()
	var safe: Rect2 = hud.state._layout_policy.get("safe_rect",screen)
	var usable := minf(safe.size.y, panel.get_global_rect().position.y-safe.position.y)
	visible = panel.is_visible_in_tree() and usable >= 52. and safe.size.x >= 110.
	if not visible:
		if held_at < 0.: held_at = float(talk.elapsed)
		return
	if held_at >= 0.:
		start += float(talk.elapsed)-held_at
		held_at = -1.
	var width := minf(safe.size.x*.94,minf(usable*1.57,650.))
	size = Vector2(width,width/1.57)
	global_position = Vector2(safe.get_center().x-size.x*.5,safe.position.y+(usable-size.y)*.5)
	view.size = Vector2i(size.ceil()).max(Vector2i(2,2))
	_sample()

func _process(_delta: float) -> void:
	if closed: return
	if not is_instance_valid(host) or not is_instance_valid(talk) or not talk.active or not is_instance_valid(speaker) or not speaker.is_visible_in_tree() or host.zone_root != zone:
		retire()
		return
	if not visible or still or last_sample >= 1.: return
	var t := clampf((float(talk.elapsed)-start)/2.25,0.,1.)
	if t-last_sample > 1./(24.*2.25) or t >= 1.: _sample()

func _sample() -> void:
	var t := .60 if still else clampf((float(talk.elapsed)-start)/2.25,0.,1.)
	last_sample = t
	var offer := smoothstep(.015,.39,t)
	var accept := smoothstep(.18,.54,t)
	var release := smoothstep(.62,.90,t)
	var tuck := 1.-offer
	var roll := Basis(Vector3.RIGHT,-.48*tuck)
	var here := Vector3(-.062*tuck,.017*tuck,-.013*tuck)
	# Do not pull the coil through the giver's closing fingers. Settle the
	# weight onto both palms, then take it after Rook has begun letting go.
	here.y -= .006*accept*(1.-release)
	var away := Vector3(.052,.023,.008)*smoothstep(.70,.98,t)
	coil.transform = Transform3D(roll,here+away)
	giver.transform = Transform3D(roll,here+roll*giver_seat+Vector3(-.093,-.032,-.022)*release)
	var catch_basis := Basis.IDENTITY.slerp(roll,accept)
	receiver.transform = Transform3D(catch_basis,catch_basis*receiver_seat + here + Vector3(.090,-.053,.025)*(1.-accept) + away)
	giver.set_blend_shape_value(0,release)
	receiver.set_blend_shape_value(0,1.-accept)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE

func retire() -> void:
	if closed: return
	closed = true
	hide()
	queue_free()
