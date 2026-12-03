extends MeshInstance3D

const ART := "res://assets/characters/ashwings_ash_rimmed_nares.res"
const Hide = preload("res://scripts/views/ashwings_breath_pouch.gd")
const END := 2.90
var drake: CharacterBody3D
var age := 0.
var still := false

static func attach(mapped: Node3D, actor: CharacterBody3D) -> void:
	if actor.enemy_id != "ashwing" or not ResourceLoader.exists(ART,"ArrayMesh"): return
	var body := mapped.find_child("M07_CompiledPrivateBody",true,false) as MeshInstance3D
	if body == null or body.skin == null or body.has_node("AshAtTheNostrils"): return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	var ash := load(ART) as ArrayMesh
	if rig == null or ash == null or ash.get_blend_shape_count() != 1: return
	var material := Hide._coat(body.get_active_material(0),ash)
	if material == null: return
	var rim := new()
	rim.name = "AshAtTheNostrils"
	rim.drake = actor
	rim.mesh = ash
	rim.skin = body.skin
	rim.layers = body.layers
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rim.lod_bias = body.lod_bias
	rim.custom_aabb = body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	rim.visibility_range_begin = body.visibility_range_begin
	rim.visibility_range_end = body.visibility_range_end
	rim.visibility_range_begin_margin = body.visibility_range_begin_margin
	rim.visibility_range_end_margin = body.visibility_range_end_margin
	rim.visibility_range_fade_mode = body.visibility_range_fade_mode
	rim.set_surface_override_material(0,material)
	body.add_child(rim)
	rim.skeleton = rim.get_path_to(rig)
	rim.set_process(false)
	actor.special_attack_resolved.connect(rim._after_plume)
	actor.windup_started.connect(rim._rest.unbind(1))
	actor.died.connect(rim._rest.unbind(1))
	rim.visibility_changed.connect(rim._visibility)

func _after_plume(actor: Node, move: String, _at: Vector3, _radius: float, _amount: float, parried: bool) -> void:
	_rest()
	if actor != drake or move != "ash_breath" or parried or drake.dead or not is_visible_in_tree(): return
	var input: Node = drake.player.get("input_source") if is_instance_valid(drake.player) else null
	var settings: Node = input.get("settings_manager") if input != null else null
	still = is_instance_valid(settings) and bool(settings.settings.get("reduced_motion",false))
	if still: set_blend_shape_value(0,.66)
	age = 0.
	set_process(true)

func _process(delta: float) -> void:
	if not is_instance_valid(drake) or drake.dead or not drake.encounter_active or drake.pending_attack_time > 0. or drake.stagger_time > 0.:
		_rest()
		return
	age += delta
	if age >= END:
		_rest()
		return
	if still: return
	# Three intakes, progressively quieter, after the dust has left its mouth.
	var intake := smoothstep(.055,.28,age)*(1.-smoothstep(.39,.80,age))
	intake += .82*smoothstep(.89,1.20,age)*(1.-smoothstep(1.30,1.74,age))
	intake += .61*smoothstep(1.88,2.23,age)*(1.-smoothstep(2.34,2.86,age))
	set_blend_shape_value(0,intake)

func _visibility() -> void:
	if not is_visible_in_tree(): _rest()

func _rest() -> void:
	set_process(false)
	set_blend_shape_value(0,0.)
