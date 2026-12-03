extends MeshInstance3D
## Vale keeps her working pen. The archive encounter and the optional drain
## return account for the two spares independently of the fate of the ledger.
const ART := "res://assets/characters/vales_three_pens.res"
const ATTACHMENT := &"ValesArchivePens"
const QUEST := "main_blood_under_stone"

var game: Node

static func attach(owner: Node3D) -> void:
	if not is_instance_valid(owner): return
	var body := owner.find_child("C09_MotionFittedAssembly",true,false) as MeshInstance3D
	if body == null or body.skin == null or body.has_node(NodePath(ATTACHMENT)): return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null or not ResourceLoader.exists(ART,"ArrayMesh"): return
	var art := load(ART) as ArrayMesh
	if art == null: return
	var roll := new()
	roll.name = ATTACHMENT
	roll.mesh = art
	roll.skin = body.skin
	roll.layers = body.layers
	roll.cast_shadow = body.cast_shadow
	roll.lod_bias = body.lod_bias
	roll.visibility_range_begin = body.visibility_range_begin
	roll.visibility_range_end = body.visibility_range_end
	roll.visibility_range_begin_margin = body.visibility_range_begin_margin
	roll.visibility_range_end_margin = body.visibility_range_end_margin
	roll.visibility_range_fade_mode = body.visibility_range_fade_mode
	roll.custom_aabb = body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	roll.hide()
	body.add_child(roll)
	roll.skeleton = roll.get_path_to(rig)

func _ready() -> void:
	var host := get_parent()
	while host != null and not host.has_method("_handle_interaction"):
		host = host.get_parent()
	if host == null or not is_instance_valid(host.get("story_state")) or not is_instance_valid(host.get("quests")): return
	game = host
	game.story_state.changed.connect(_dress)
	game.quests.changed.connect(_dress)
	if game.has_signal(&"zone_changed"): game.connect(&"zone_changed",_dress.unbind(1))
	_dress()

func _dress() -> void:
	visible = game.current_zone_id == "record_hall"
	if not visible: return
	var state: Node = game.story_state
	# The second pen is already in Kael's hand when the return becomes
	# available. Its physical home afterwards is Vale's reading table.
	var step: Variant = state.get_flag("novel_step_north_drain",0)
	var returning: bool = state.get_flag("novel_done_north_drain",false) == true or (typeof(step) in [TYPE_INT,TYPE_FLOAT] and float(step) >= 2.)
	var copies: bool = state.get_flag("command_ledger_copied",false) == true or game.quests.is_objective_done(QUEST,"ledger_choice") or game.quests.is_completed(QUEST)
	set_blend_shape_value(0,1. if returning or copies else 0.)
	set_blend_shape_value(1,1. if returning else 0.)
