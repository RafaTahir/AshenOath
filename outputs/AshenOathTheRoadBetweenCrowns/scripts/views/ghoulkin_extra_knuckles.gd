extends MeshInstance3D

## The particular animal at the ditch has an extra joint in two right
## fingers. All five original digits remain. Its arm, wrist iron, opposite
## palm, locomotion and native strike sample continue on their original rig.
const ART := "res://assets/characters/wychwood_hunters/m01_extra_knuckles.res"
const PART := &"TwoKnucklesAboveTheWristIron"
var enemy: CharacterBody3D
var body: MeshInstance3D
var skin_surface := -1
var settings: Node
var in_recovery := false
var recovery := 0.
var played := false


static func install(actor: CharacterBody3D, preferences: Node) -> void:
	if not is_instance_valid(actor) or actor.get("enemy_id") != "ghoulkin" or actor.get_meta("wychwood_wave",-1) != 0: return
	var original := actor.find_child("M01_Connected_Anatomy_SkinnedAssembly",true,false) as MeshInstance3D
	if original == null or original.skin == null or original.has_node(NodePath(PART)): return
	var rig := original.get_node_or_null(original.skeleton) as Skeleton3D
	var old := original.mesh as ArrayMesh
	if rig == null or old == null or not ResourceLoader.exists(ART,"ArrayMesh"): return
	var fingers := load(ART) as ArrayMesh
	if fingers == null or fingers.get_surface_count() != 1 or fingers.get_blend_shape_count() != 4: return
	var index := int(fingers.get_meta("source_surface",-1))
	var replacement := _without_original_triangles(old, fingers, index)
	if replacement == null: return
	var overrides: Array[Material] = []
	for i in old.get_surface_count(): overrides.append(original.get_surface_override_material(i))
	var part := new()
	part.name = PART
	part.enemy = actor
	part.settings = preferences
	part.body = original
	part.skin_surface = index
	part.mesh = fingers
	part.skin = original.skin
	part.layers = original.layers
	part.lod_bias = original.lod_bias
	part.cast_shadow = original.cast_shadow
	part.visibility_range_begin = original.visibility_range_begin
	part.visibility_range_end = original.visibility_range_end
	part.visibility_range_begin_margin = original.visibility_range_begin_margin
	part.visibility_range_end_margin = original.visibility_range_end_margin
	part.visibility_range_fade_mode = original.visibility_range_fade_mode
	part.custom_aabb = original.custom_aabb if original.custom_aabb.has_volume() else old.get_aabb()
	original.mesh = replacement
	for i in overrides.size(): original.set_surface_override_material(i,overrides[i])
	original.add_child(part)
	part.skeleton = part.get_path_to(rig)
	part._finish_changed()
	part.set_process(false)
	actor.windup_started.connect(part._windup)
	actor.damaged.connect(part._damaged)
	actor.died.connect(part._fell)
	actor.visibility_changed.connect(part._visibility_changed)


static func _without_original_triangles(original: ArrayMesh, fingers: ArrayMesh, index: int) -> ArrayMesh:
	if index < 0 or index >= original.get_surface_count() or original.get_blend_shape_count() != 0: return null
	var surfaces: Array = original.get("_surfaces")
	var previous: Dictionary = surfaces[index]
	if int(previous.get("vertex_count",0)) != int(fingers.get_meta("source_vertices",0)): return null
	if not previous.has("index_data") or hash(previous.index_data) != int(fingers.get_meta("source_geometry",0)): return null
	# The donor's packed attributes, skin, secondary UVs, material order and
	# other surfaces are retained verbatim. Only the selected native triangles
	# move into the little morphable patch; there is no original digit below it.
	var next: Dictionary = previous.duplicate()
	next.index_data = fingers.get_meta("retained_indices")
	next.index_count = int(fingers.get_meta("retained_count"))
	if next.has("lods"):
		if not fingers.has_meta("retained_lods"): return null
		next.lods = fingers.get_meta("retained_lods")
	surfaces = surfaces.duplicate()
	surfaces[index] = next
	var unique := ArrayMesh.new()
	unique.set("_surfaces",surfaces)
	if unique.get_surface_count() != original.get_surface_count(): return null
	for i in unique.get_surface_count():
		unique.surface_set_name(i, original.surface_get_name(i))
		unique.surface_set_material(i, original.surface_get_material(i))
	unique.custom_aabb = original.custom_aabb
	return unique


func _windup(_attacker: Node) -> void:
	_finish_changed()
	if played or enemy.dead or not enemy.encounter_active or enemy.pending_attack_time <= 0.: return
	in_recovery = false
	set_process(true)
	_pose()


func _process(_delta: float) -> void:
	if enemy.dead or not enemy.encounter_active or not enemy.is_visible_in_tree() or enemy.stagger_time > 0.:
		_rest()
		return
	_pose()


func _pose() -> void:
	var quiet := is_instance_valid(settings) and bool(settings.settings.get("reduced_motion",false))
	if not in_recovery and enemy.pending_attack_time > 0. and enemy.attack_windup_total > 0.:
		var t := 1. - clampf(float(enemy.pending_attack_time)/float(enemy.attack_windup_total),0.,1.)
		# The two distal joints straighten separately as the long hand opens,
		# then fold over the existing pads as that same attack comes down.
		var i_open := .64 if quiet else smoothstep(0.,.26,t)*(1.-smoothstep(.37,.72,t))
		var m_open := .50 if quiet else smoothstep(.06,.34,t)*(1.-smoothstep(.43,.79,t))
		_fingers(i_open,0. if quiet else smoothstep(.47,.95,t),m_open,0. if quiet else smoothstep(.55,1.,t))
		return
	if not in_recovery:
		if enemy.attack_recovery_time <= 0.:
			_rest()
			return
		played = true
		in_recovery = true
		recovery = maxf(.001, float(enemy.attack_recovery_time))
	var elapsed := 1. - clampf(float(enemy.attack_recovery_time)/recovery,0.,1.)
	if quiet or elapsed >= .87:
		_rest()
		return
	_fingers(0.,1.-smoothstep(.12,.85,elapsed),0.,1.-smoothstep(.055,.74,elapsed))


func _fingers(index_open: float,index_fold: float,middle_open: float,middle_fold: float) -> void:
	set_blend_shape_value(0,index_open); set_blend_shape_value(1,index_fold)
	set_blend_shape_value(2,middle_open); set_blend_shape_value(3,middle_fold)


func _finish_changed() -> void:
	material_override = body.material_override
	material_overlay = body.material_overlay
	set_surface_override_material(0,body.get_active_material(skin_surface))


func _damaged(_actor: Node, _health: float, _maximum: float) -> void:
	_finish_changed()
	if enemy.stagger_time > 0.: _rest()


func _fell(_actor: Node) -> void:
	_finish_changed()
	_rest()


func _visibility_changed() -> void:
	if not enemy.is_visible_in_tree(): _rest()


func _rest() -> void:
	_fingers(0.,0.,0.,0.)
	in_recovery = false
	set_process(false)
