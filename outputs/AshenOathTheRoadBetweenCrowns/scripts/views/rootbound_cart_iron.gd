extends MeshInstance3D

## The saved channels and the boss's actual attack clocks own the openings.
## This mesh renders only the original M06 heartwood and the iron around it.
const ART := "res://assets/characters/rootbound_cart_iron.res"
const NAME := &"CartIronAroundTheHeart"
const BODY := "M06_Connected_Anatomy_SkinnedAssembly"
const FIRST_JOINT := .29

var bearer: CharacterBody3D
var source: MeshInstance3D
var encounter: Node
var settings: Node
var old_wood: Material
var cover: StandardMaterial3D
var wood_slot := -1
var permanent := 0.
var current := 0.
var target := 0.
var from_fire := false
var from_heart_stroke := false


static func fit(director: Node) -> void:
	var actor: CharacterBody3D = director.actor
	if not is_instance_valid(actor) or actor.enemy_id != "rootbound_colossus" or actor.dead: return
	var body := actor.visual_root.find_child(BODY,true,false) as MeshInstance3D if is_instance_valid(actor.visual_root) else null
	if body == null or body.skin == null or body.has_node(NodePath(NAME)) or body.material_override != null: return
	var skeleton_node := body.get_node_or_null(body.skeleton) as Skeleton3D
	if skeleton_node == null or not ResourceLoader.exists(ART,"ArrayMesh"): return
	var art := load(ART) as ArrayMesh
	if art == null or art.get_surface_count() != 3 or art.get_blend_shape_count() != 2: return
	var torso := int(art.get_meta(&"torso_bind",-1))
	if torso < 0 or torso >= body.skin.get_bind_count(): return
	var body_bone := skeleton_node.find_bone(&"Body")
	if body_bone < 0 or (body.skin.get_bind_name(torso) != &"Body" and body.skin.get_bind_bone(torso) != body_bone): return
	var slot := -1
	for i in body.mesh.get_surface_count():
		var base := body.mesh.surface_get_material(i)
		if base != null and base.resource_name == &"M06_OldHeartwood": slot = i
	if slot < 0 or body.get_active_material(slot) == null: return
	var donor := body.mesh as ArrayMesh
	if donor == null or donor.surface_get_array_len(slot) != int(art.get_meta(&"wood_vertices",-1)): return
	var piece := new()
	piece.name = NAME
	piece.bearer = actor
	piece.source = body
	piece.encounter = director
	piece.settings = director.host.input_router.settings_manager if is_instance_valid(director.host.input_router) else null
	piece.wood_slot = slot
	piece.mesh = art
	piece.skin = body.skin
	piece.layers = body.layers
	piece.lod_bias = body.lod_bias
	piece.cast_shadow = body.cast_shadow
	piece.visibility_range_begin = body.visibility_range_begin
	piece.visibility_range_end = body.visibility_range_end
	piece.visibility_range_begin_margin = body.visibility_range_begin_margin
	piece.visibility_range_end_margin = body.visibility_range_end_margin
	piece.visibility_range_fade_mode = body.visibility_range_fade_mode
	piece.custom_aabb = (body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()).grow(.25)
	piece.old_wood = body.get_surface_override_material(slot)
	piece.set_surface_override_material(0,body.get_active_material(slot))
	piece.material_overlay = body.material_overlay
	piece.cover = StandardMaterial3D.new()
	piece.cover.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	piece.cover.albedo_color = Color.TRANSPARENT
	body.add_child(piece)
	piece.skeleton = piece.get_path_to(skeleton_node)
	body.set_surface_override_material(slot,piece.cover)
	director.host.story_state.state_changed.connect(piece._story_changed)
	actor.special_attack_resolved.connect(piece._strike)
	actor.windup_started.connect(piece._new_strike)
	actor.died.connect(piece._death)
	piece.visibility_changed.connect(piece._visibility)
	piece._channels()
	piece._pose(piece.permanent)
	piece.set_process(false)


static func fire_stagger(actor: CharacterBody3D) -> void:
	if not is_instance_valid(actor.visual_root): return
	var piece: Variant = actor.visual_root.find_child(String(NAME),true,false)
	if is_instance_valid(piece):
		piece.from_fire = true
		piece._choose()


func _channels() -> void:
	var count: int = encounter._root_count()
	permanent = 1. if count >= 2 else (FIRST_JOINT if count == 1 else 0.)


func _story_changed(changes: Dictionary) -> void:
	if bearer.dead: return
	var flags: Dictionary = changes.get("flags",{})
	if not changes.has("*") and not flags.has("*") and not flags.has("root_redirected_0") and not flags.has("root_redirected_1") and not flags.has("root_redirected_2"): return
	_channels()
	_choose()


func _strike(_actor: Node, move: String, _where: Vector3, _extent: float, _damage: float, _parried: bool) -> void:
	# Exposed Heart is also the third phase's move. Its release buys this
	# one recovery. Entering the phase alone never marks a channel redirected.
	if move == "heart_stagger":
		from_heart_stroke = true
		_choose()


func _new_strike(_actor: Node) -> void:
	from_heart_stroke = false
	from_fire = false
	_choose()


func _choose() -> void:
	if bearer.dead: return
	target = maxf(permanent,.83 if from_heart_stroke or from_fire else 0.)
	if not is_visible_in_tree() or _reduced(): _pose(target)
	set_process(is_visible_in_tree() and (not is_equal_approx(current,target) or from_fire or from_heart_stroke))


func _process(delta: float) -> void:
	if not is_instance_valid(bearer) or bearer.dead: set_process(false); return
	if not bearer.encounter_active or not is_visible_in_tree():
		_visibility()
		return
	if from_fire and bearer.stagger_time <= 0.: from_fire = false
	if from_heart_stroke and bearer.attack_recovery_time <= 0.: from_heart_stroke = false
	target = maxf(permanent,.83 if from_fire or from_heart_stroke else 0.)
	var step := (3.4 if target > current else 2.6)*delta
	_pose(target if _reduced() else move_toward(current,target,step))
	if is_equal_approx(current,target) and not from_fire and not from_heart_stroke:
		set_process(false)


func _pose(amount: float) -> void:
	current = amount
	var travel := smoothstep(FIRST_JOINT,1.,amount)
	var first := smoothstep(0.,FIRST_JOINT,amount)
	set_blend_shape_value(0,first*(1.-travel))
	set_blend_shape_value(1,travel)


func _visibility() -> void:
	if not is_instance_valid(bearer) or not is_instance_valid(encounter): return
	from_fire = false
	from_heart_stroke = false
	_channels()
	_pose(permanent)
	set_process(false)


func _death(_actor: Node) -> void:
	from_fire = false
	from_heart_stroke = false
	set_process(false)


func _reduced() -> bool:
	return is_instance_valid(settings) and bool(settings.settings.get("reduced_motion",false))


func _exit_tree() -> void:
	if is_instance_valid(source) and wood_slot >= 0 and source.get_surface_override_material(wood_slot) == cover:
		source.set_surface_override_material(wood_slot,old_wood)
