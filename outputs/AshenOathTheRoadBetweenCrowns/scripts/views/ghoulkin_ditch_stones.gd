extends MeshInstance3D

## Three stones seated among the first ditch Ghoulkin's four surviving teeth.
## Read the actual clerk's palm to shape a single word. Attacks and death
## retain their own native pose. No second combat or speech clock is needed.
const ART := "res://assets/characters/wychwood_hunters/m01_ditch_stones.res"
const BODY := "M01_Connected_Anatomy_SkinnedAssembly"
const PIECE := &"PebblesBehindTheClerksTeeth"
const PALM = preload("res://scripts/views/novel/ghoulkin_clerks_hand.gd")
var foe: CharacterBody3D
var anatomy: MeshInstance3D
var prefs: Node
var palm: PALM
var finished := false
var entered := false
var focal: Marker3D

static func install(enemy: CharacterBody3D, settings: Node) -> void:
	if not is_instance_valid(enemy) or enemy.get("enemy_id") != "ghoulkin" or enemy.get_meta("wychwood_wave",-1) != 0:
		return
	var body := enemy.find_child(BODY,true,false) as MeshInstance3D
	if body == null or body.skin == null or body.has_node(NodePath(PIECE)) or not ResourceLoader.exists(ART,"ArrayMesh"):
		return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	var live := body.mesh as ArrayMesh
	var fitted := load(ART) as ArrayMesh
	if rig == null or live == null or fitted == null or fitted.get_surface_count() != 3:
		return
	var bone := int(fitted.get_meta("head_bind",-1))
	var mouth := int(fitted.get_meta("mouth_surface",-1))
	var hide := int(fitted.get_meta("skin_surface",-1))
	if bone < 0 or bone >= body.skin.get_bind_count() or body.skin.get_bind_name(bone) != &"Head":
		return
	if mini(hide,mouth) < 0 or maxi(hide,mouth) >= live.get_surface_count():
		return
	var keeper := new()
	keeper.name = PIECE
	keeper.mesh = fitted
	keeper.skin = body.skin
	keeper.layers = body.layers
	keeper.lod_bias = body.lod_bias
	keeper.cast_shadow = body.cast_shadow
	keeper.visibility_range_begin = body.visibility_range_begin
	keeper.visibility_range_end = body.visibility_range_end
	keeper.visibility_range_begin_margin = body.visibility_range_begin_margin
	keeper.visibility_range_end_margin = body.visibility_range_end_margin
	keeper.visibility_range_fade_mode = body.visibility_range_fade_mode
	keeper.custom_aabb = body.custom_aabb if body.custom_aabb.has_volume() else live.get_aabb()
	keeper.anatomy = body
	keeper.foe = enemy
	keeper.prefs = settings
	body.add_child(keeper)
	keeper.skeleton = keeper.get_path_to(rig)
	keeper._materials()
	keeper.palm = rig.get_node_or_null("ClerksOpenHand") as PALM
	# Without the optional hand performance the pebbles still sit in the bite.
	if keeper.palm != null:
		enemy.connect(&"damaged",keeper._wounded)
		enemy.connect(&"died",keeper._died,CONNECT_ONE_SHOT)
		keeper.visibility_changed.connect(keeper._visibility_changed)

func _materials() -> void:
	var native := mesh as ArrayMesh
	set_surface_override_material(0,anatomy.get_active_material(int(native.get_meta("mouth_surface"))))
	set_surface_override_material(1,anatomy.get_active_material(int(native.get_meta("skin_surface"))))
	material_overlay = anatomy.material_overlay

func _wounded(_actor: Node, health: float, maximum: float) -> void:
	_materials()
	if finished or health <= 0. or health >= maximum or not is_instance_valid(palm):
		return
	if not palm.modification_processed.is_connected(_sample):
		palm.modification_processed.connect(_sample)

func _sample() -> void:
	if not is_instance_valid(palm) or not is_instance_valid(foe) or foe.dead or palm.fallen:
		_finish()
		return
	if not foe.encounter_active or not is_visible_in_tree() or not is_zero_approx(foe.pending_attack_time) or foe.native_attack_tail_active:
		set_blend_shape_value(0,0.)
		if entered: _finish()
		return
	var time: float = palm.time
	if time < 0.:
		if entered or palm.performed:
			_finish()
		elif palm.queued <= 0.:
			# This opportunity passed in stagger. Listen again after another
			# actual blow only if the original palm still hasn't performed.
			_disconnect()
		return
	if not palm.performed: return
	entered = true
	if time >= 1.66:
		_finish()
		return
	var reduced := is_instance_valid(prefs) and bool(prefs.settings.get("reduced_motion",false))
	# The lips part as the palm gathers, round briefly and settle as its
	# five fingers reopen. Reduced Motion holds a single resting mouth.
	var aperture := 0. if reduced else smoothstep(.53,.90,time)*(1.-smoothstep(1.12,1.62,time))
	set_blend_shape_value(0,aperture)

func _disconnect() -> void:
	if is_instance_valid(palm) and palm.modification_processed.is_connected(_sample):
		palm.modification_processed.disconnect(_sample)

func _finish() -> void:
	finished = true
	set_blend_shape_value(0,0.)
	_disconnect()

func _died(_actor: Node) -> void:
	_finish()

func _visibility_changed() -> void:
	if not is_visible_in_tree() and entered:
		_finish()

## Optional close framing of the original central tooth gap. The stones and
## the teeth share this Head bind; the framing marker has no per-frame script.
static func marker(enemy: Node3D) -> Marker3D:
	if not is_instance_valid(enemy) or not enemy.is_visible_in_tree(): return null
	var detail = enemy.find_child(str(PIECE),true,false)
	if detail == null or not detail.is_visible_in_tree() or detail.layers == 0 or detail.anatomy.layers == 0: return null
	return detail._central_stone()

func _central_stone() -> Marker3D:
	if is_instance_valid(focal): return focal
	var rig := get_node_or_null(skeleton) as Skeleton3D
	if rig == null or rig.find_bone("Head") < 0: return null
	var mount := BoneAttachment3D.new()
	mount.name = "DitchMouthFrame"
	mount.bone_name = &"Head"
	rig.add_child(mount)
	var slot := int(mesh.get_meta("head_bind"))
	var rest := skin.get_bind_pose(slot)
	var point: Vector3 = mesh.get_meta("pebble")
	var outward: Vector3 = mesh.get_meta("outward")
	var normal := (rest.basis.inverse().transposed()*outward).normalized()
	var up := (rest.basis*Vector3.UP).slide(normal).normalized()
	focal = Marker3D.new()
	focal.name = "StoneBetweenTheTeeth"
	mount.add_child(focal)
	focal.transform = Transform3D(Basis.looking_at(-normal,up),rest*point)
	tree_exiting.connect(mount.queue_free,CONNECT_ONE_SHOT)
	return focal
