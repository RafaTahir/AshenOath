extends MeshInstance3D

const ART := "res://assets_external/characters_prepared/opening/anwen_working_hands.res"
const NAME := ^"AnwensWorkingHand"
const Layout = preload("res://scripts/hud_layout_policy.gd")
const Cast = preload("res://scripts/story_cast_profile.gd")
static var _hidden: ShaderMaterial
var keeper_body: MeshInstance3D
var rig: Skeleton3D
var host: Node
var stage := -1
var tied_for_chapel := false
var chapel_sleeves: MeshInstance3D

static func attach(owner: Node3D) -> void:
	var body := owner.find_child("Anwen_Review_body", true, false) as MeshInstance3D
	if body == null or body.skin == null or body.has_node(NAME): return
	var skeleton := body.get_node_or_null(body.skeleton) as Skeleton3D
	if skeleton == null or not ResourceLoader.exists(ART, "ArrayMesh"): return
	var pattern := load(ART) as ArrayMesh
	if pattern == null: return
	var hand := new()
	hand.name = NAME.get_name(0)
	hand.keeper_body = body
	hand.rig = skeleton
	hand.mesh = pattern
	hand.skin = body.skin
	hand.layers = body.layers
	hand.lod_bias = body.lod_bias
	hand.cast_shadow = body.cast_shadow
	hand.custom_aabb = body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	hand.visibility_range_begin = body.visibility_range_begin
	hand.visibility_range_end = body.visibility_range_end
	hand.visibility_range_begin_margin = body.visibility_range_begin_margin
	hand.visibility_range_end_margin = body.visibility_range_end_margin
	hand.visibility_range_fade_mode = body.visibility_range_fade_mode
	hand.hide()
	body.add_child(hand)
	hand.skeleton = hand.get_path_to(skeleton)

func _ready() -> void:
	var ancestor := get_parent()
	while ancestor != null and not ancestor.has_method("_handle_interaction"):
		ancestor = ancestor.get_parent()
	_bind_game(ancestor)

static func project(game: Node) -> void:
	var keeper := Cast.registered_actor(game.zone_root, "sister_anwen")
	if keeper == null: return
	var hand = keeper.find_child(str(NAME), true, false)
	if hand != null: hand._bind_game(game)

func _bind_game(game: Node) -> void:
	if game == null or not is_instance_valid(game.get("story_state")) or not is_instance_valid(game.get("quests")): return
	if game == host:
		_dress()
		return
	if is_instance_valid(host):
		if host.story_state.changed.is_connected(_dress): host.story_state.changed.disconnect(_dress)
		if host.quests.changed.is_connected(_dress): host.quests.changed.disconnect(_dress)
	host = game
	host.story_state.changed.connect(_dress)
	host.quests.changed.connect(_dress)
	_dress()

func _dress() -> void:
	var next_stage := 1
	if host.story_state.get_flag("novel_edition", 0) != 1 or host.story_state.get_flag("novel_season", "") == "spring":
		next_stage = 0
	elif host.quests.is_completed("main_teeth_in_rain") or host.story_state.get_flag("final_choice_completed", false):
		# Weeks have passed by the time Kael leaves for the tally house.
		next_stage = 3
	elif int(host.story_state.get_flag("novel_step_chain_wedge", 0)) >= 1 or host.quests.is_objective_done("main_bell_beneath_greyfen", "cemetery_ambush") or host.quests.is_completed("main_bell_beneath_greyfen"):
		next_stage = 2
	var at_chapel: bool = next_stage == 2 and host.current_zone_id in ["greyfen", "cemetery"] and host.quests.is_active("main_bell_beneath_greyfen")
	if stage == next_stage and tied_for_chapel == at_chapel: return
	stage = next_stage
	tied_for_chapel = at_chapel
	_set_cemetery_sleeves(at_chapel)
	visible = stage > 0
	if not visible: return
	for i in mesh.get_surface_count():
		var part := (mesh as ArrayMesh).surface_get_name(i)
		var show_part := part == "CaughtGrayThread" or (part == "OpenKnuckle" and stage == 1) or (part == "FreshLinen" and stage == 2)
		set_surface_override_material(i, mesh.surface_get_material(i) if show_part else _off())

func _set_cemetery_sleeves(worn: bool) -> void:
	if chapel_sleeves == null and worn:
		var cut := mesh.get_meta(&"chapel_sleeves", null) as ArrayMesh
		if cut == null: return
		chapel_sleeves = MeshInstance3D.new()
		chapel_sleeves.name = &"SleevesTiedForTheChapel"
		chapel_sleeves.mesh = cut
		chapel_sleeves.skin = skin
		chapel_sleeves.layers = layers
		chapel_sleeves.cast_shadow = cast_shadow
		chapel_sleeves.lod_bias = lod_bias
		chapel_sleeves.custom_aabb = custom_aabb
		chapel_sleeves.visibility_range_begin = visibility_range_begin
		chapel_sleeves.visibility_range_end = visibility_range_end
		chapel_sleeves.visibility_range_begin_margin = visibility_range_begin_margin
		chapel_sleeves.visibility_range_end_margin = visibility_range_end_margin
		chapel_sleeves.visibility_range_fade_mode = visibility_range_fade_mode
		add_child(chapel_sleeves)
		chapel_sleeves.skeleton = chapel_sleeves.get_path_to(rig)
	if chapel_sleeves != null: chapel_sleeves.visible = worn

static func _off() -> Material:
	if _hidden == null:
		var no_draw := Shader.new()
		# A constant discard loses its fragment output on WebGL. Keep the covered surface invisible.
		no_draw.code = "shader_type spatial; render_mode unshaded, depth_draw_never; uniform bool covered = true; void fragment() { if (covered) { discard; } }"
		_hidden = ShaderMaterial.new()
		_hidden.shader = no_draw
	return _hidden

func _contact(key: String) -> Dictionary:
	var sample: Dictionary = mesh.get_meta(key)
	var point := Vector3.ZERO
	var normal := Vector3.ZERO
	for i in sample.bones.size():
		var weight: float = sample.weights[i]
		if weight <= 0.: continue
		var slot: int = sample.bones[i]
		var bone := rig.find_bone(skin.get_bind_name(slot))
		if bone < 0: bone = skin.get_bind_bone(slot)
		if bone < 0: return {}
		var pose := rig.global_transform * rig.get_bone_global_pose(bone) * skin.get_bind_pose(slot)
		point += (pose * (sample.position as Vector3)) * weight
		normal += (pose.basis.inverse().transposed() * (sample.normal as Vector3)).normalized() * weight
	return {"point":point, "normal":normal.normalized()}

static func bind_pages(topic: Dictionary, game: Node) -> void:
	project(game)
	for page: Dictionary in topic.get("pages", []):
		var mark := str(page.get("beat", ""))
		if mark in ["yarn", "knuckle"]: page.dialogue_insert = compose.bind(weakref(game), mark)

static func compose(rig_camera: Node, keeper: Node3D, game_ref: WeakRef, key: String) -> Dictionary:
	var game := game_ref.get_ref() as Node
	if game == null or game.current_zone_id != "greyfen" or keeper.get("interaction_id") != "sister_anwen": return {}
	var hand = keeper.find_child(str(NAME), true, false)
	if hand == null or hand.stage <= 0 or not hand.is_visible_in_tree() or hand.keeper_body.layers == 0: return {}
	if key == "knuckle" and hand.stage > 2: return {}
	var contact: Dictionary = hand._contact(key)
	if contact.is_empty(): return {}
	contact = preload("res://scripts/views/novel/anwen_caught_thread.gd").frame_contact(keeper, key, contact)
	var policy: Dictionary = game.hud.state._layout_policy
	if policy.is_empty(): return {}
	var size: Vector2 = policy.canvas_size
	var safe: Rect2 = policy.safe_rect
	var panel: Rect2 = Layout.dialogue_layout(policy, false, 1, 4).frame
	var open_space := panel.position.y - safe.position.y
	if size.x < 1. or size.y < 1. or open_space < size.y * .14: return {}
	var screen_y := (safe.position.y + open_space*.50) / size.y
	var distance := .31 * maxf(1., .81*size.y/size.x)
	var point: Vector3 = contact.point
	var side := (point - keeper.global_position).slide(Vector3.UP).normalized()
	for offset: float in [.32,.65,1.0]:
		var axis: Vector3 = (contact.normal + side*offset + Vector3.UP*.20).normalized()
		if axis.dot(side) < .08 or axis.dot(contact.normal) < .38: continue
		var eye := point + axis*distance
		var a := Vector2(point.x,point.z)
		var b := Vector2(eye.x,eye.z)
		if a.is_equal_approx(b): continue
		var player_at := Vector2(game.player.global_position.x,game.player.global_position.z)
		if Geometry2D.get_closest_point_to_segment(player_at,a,b).distance_squared_to(player_at) < .061: continue
		var up := (-axis).cross(Vector3.UP).normalized().cross(-axis)
		var aim := point - up*(1.-2.*screen_y)*distance*tan(deg_to_rad(18.))
		var placed: Vector3 = rig_camera._collide_camera(aim,eye)
		if placed.distance_squared_to(eye) < .002: return {"eye":placed, "look":aim, "fov":36., "subject_id":hand.get_instance_id()}
	return {}
