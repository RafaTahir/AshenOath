extends MeshInstance3D

## Render the original M05 bronze in place during its shockwave. The cast
## bell remains fixed on the harness; only its original hammer and shaft
## rotate, around their actual pin. All contacts and audio belong to EnemyAI.
const ART := "res://assets/characters/bell_eaters_swinging_clapper.res"
const NAME := &"BellEatersSwingingClapper"
var bearer: CharacterBody3D
var source: MeshInstance3D
var bronze := -1
var covered: StandardMaterial3D
var original_override: Material
var clay_surface := -1
var clay: MeshInstance3D
var previous_clay: Material
var limit := 0.
var returning := false
var return_length := 0.
var reduced := false


static func stroke(actor: CharacterBody3D, settings: Node) -> void:
	if not is_instance_valid(actor) or actor.dead or not actor.encounter_active or str(actor.enemy_id) != "bell_eater": return
	if actor.pending_attack_time <= 0. or actor._boss_attack_id() != "bell_shockwave" or not is_instance_valid(actor.visual_root): return
	var body := actor.visual_root.find_child("M05_Connected_Anatomy_SkinnedAssembly", true, false) as MeshInstance3D
	if body == null or body.mesh == null or body.skin == null or body.material_override != null or not body.is_visible_in_tree(): return
	var piece = body.get_node_or_null(NodePath(NAME))
	if piece == null:
		if not ResourceLoader.exists(ART, "ArrayMesh"): return
		var fitted := load(ART) as ArrayMesh
		if fitted == null or fitted.get_surface_count() != 1 or fitted.get_blend_shape_count() != 2: return
		piece = new()
		if not piece._mount(actor, body, fitted):
			piece.free()
			return
	piece._lift(settings)


func _mount(actor: CharacterBody3D, body: MeshInstance3D, fitted: ArrayMesh) -> bool:
	var native := body.mesh as ArrayMesh
	if native == null: return false
	for i in native.get_surface_count():
		var base := native.surface_get_material(i)
		var title := str(native.surface_get_name(i)).to_lower()
		if "m05_bronze" in title or (base != null and "m05_bronze" in str(base.resource_name).to_lower()):
			bronze = i
		elif "m05_clayskin" in title or (base != null and "m05_clayskin" in str(base.resource_name).to_lower()):
			clay_surface = i
	var native_skeleton := body.get_node_or_null(body.skeleton) as Skeleton3D
	if bronze < 0 or native_skeleton == null: return false
	limit = float(fitted.get_meta("strike_radians", 0.))
	if limit <= 0.: return false
	source = body
	bearer = actor
	name = NAME
	mesh = fitted
	skin = body.skin
	layers = body.layers
	cast_shadow = body.cast_shadow
	lod_bias = body.lod_bias
	visibility_range_begin = body.visibility_range_begin
	visibility_range_end = body.visibility_range_end
	visibility_range_begin_margin = body.visibility_range_begin_margin
	visibility_range_end_margin = body.visibility_range_end_margin
	visibility_range_fade_mode = body.visibility_range_fade_mode
	custom_aabb = body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	covered = StandardMaterial3D.new()
	covered.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	covered.albedo_color = Color(0., 0., 0., 0.)
	visible = false
	body.add_child(self)
	skeleton = get_path_to(native_skeleton)
	var hollow := fitted.get_meta("rib_hollow", null) as ArrayMesh
	if clay_surface >= 0 and hollow != null and hollow.get_blend_shape_count() == 1:
		clay = MeshInstance3D.new()
		clay.name = "HollowAboveTheBell"
		clay.mesh = hollow
		clay.skin = body.skin
		clay.custom_aabb = custom_aabb.grow(.09)
		clay.layers = layers
		clay.lod_bias = lod_bias
		clay.cast_shadow = cast_shadow
		clay.visibility_range_begin = visibility_range_begin
		clay.visibility_range_end = visibility_range_end
		clay.visibility_range_begin_margin = visibility_range_begin_margin
		clay.visibility_range_end_margin = visibility_range_end_margin
		clay.visibility_range_fade_mode = visibility_range_fade_mode
		clay.hide()
		add_child(clay)
		clay.skeleton = clay.get_path_to(native_skeleton)
	set_process(false)
	actor.special_attack_resolved.connect(_released)
	actor.special_attack_interrupted.connect(_interrupted)
	actor.visibility_changed.connect(_visibility_changed)
	actor.died.connect(_died)
	return true


func _lift(settings: Node) -> void:
	if visible: _put_back()
	var stock := source.get_active_material(bronze)
	if stock == null or stock == covered: return
	original_override = source.get_surface_override_material(bronze)
	set_surface_override_material(0, stock)
	material_overlay = source.material_overlay
	source.set_surface_override_material(bronze, covered)
	reduced = is_instance_valid(settings) and bool(settings.settings.get("reduced_motion", false))
	if clay != null:
		var coat := source.get_active_material(clay_surface)
		if coat != null and coat != covered:
			previous_clay = source.get_surface_override_material(clay_surface)
			clay.set_surface_override_material(0,coat)
			clay.material_overlay = source.material_overlay
			source.set_surface_override_material(clay_surface,covered)
			clay.set_blend_shape_value(0,.82 if reduced else 0.)
			clay.show()
	returning = false
	_set_angle(limit * .40 if reduced else 0.)
	show()
	set_process(true)


func _process(_delta: float) -> void:
	if not is_instance_valid(bearer) or bearer.dead or not bearer.encounter_active \
			or not source.is_visible_in_tree() or source.material_override != null or source.get_surface_override_material(bronze) != covered:
		_put_back()
		return
	material_overlay = source.material_overlay
	layers = source.layers
	if clay != null and clay.visible:
		if source.get_surface_override_material(clay_surface) != covered:
			# A new appearance took over the original clay. Relinquish this pass.
			clay.hide()
			previous_clay = null
		else:
			clay.layers = layers
			clay.material_overlay = material_overlay
	if returning:
		var left := float(bearer.attack_recovery_time)
		if left <= 0. or bearer.stagger_time > 0.:
			_put_back()
			return
		var t := clampf(1. - left / return_length, 0., 1.)
		if reduced or t > .92:
			_put_back()
			return
		var rebound := 1. - smoothstep(0., .48, t)
		rebound -= .115 * sin(PI * smoothstep(.28, .92, t))
		_set_angle(limit * rebound)
		if clay != null and clay.visible: clay.set_blend_shape_value(0,1.-smoothstep(.015,.60,t))
		return
	if bearer.pending_attack_time <= 0. or bearer.attack_windup_total <= 0. or bearer.stagger_time > 0. or bearer._boss_attack_id() != "bell_shockwave":
		_put_back()
		return
	if reduced: return
	var elapsed := 1. - clampf(float(bearer.pending_attack_time) / float(bearer.attack_windup_total), 0., 1.)
	var gather := -.23 * sin(PI * smoothstep(0., .47, elapsed))
	var stroke_arc := smoothstep(.29, 1., elapsed)
	_set_angle(limit * (gather + stroke_arc))
	if clay != null and clay.visible:
		# Contract under the two leather straps, then open the central hollow
		# just ahead of the hammer. The player's existing cue owns the timing.
		var narrow := .24*sin(PI*smoothstep(.015,.45,elapsed))
		clay.set_blend_shape_value(0,smoothstep(.36,.88,elapsed) - narrow)


func _set_angle(angle: float) -> void:
	set_blend_shape_value(0, sin(angle))
	set_blend_shape_value(1, 1. - cos(angle))


func _released(_enemy: Node, move: String, _position: Vector3, _radius: float, _amount: float, _parried: bool) -> void:
	if not visible or move != "bell_shockwave": return
	_set_angle(limit)
	if clay != null and clay.visible and not reduced: clay.set_blend_shape_value(0,1.)
	return_length = maxf(.001, float(bearer.attack_recovery_time))
	returning = true


func _interrupted(_enemy: Node, _move: String, _reason: String) -> void:
	if visible: _put_back()


func _visibility_changed() -> void:
	if visible and not bearer.is_visible_in_tree(): _put_back()


func _died(_enemy: Node) -> void:
	if visible: _put_back()


func _put_back() -> void:
	if is_instance_valid(source) and source.get_surface_override_material(bronze) == covered:
		source.set_surface_override_material(bronze, original_override)
	original_override = null
	if is_instance_valid(clay) and clay.visible:
		if is_instance_valid(source) and source.get_surface_override_material(clay_surface) == covered:
			source.set_surface_override_material(clay_surface,previous_clay)
		clay.hide()
	previous_clay = null
	returning = false
	visible = false
	set_process(false)


func _exit_tree() -> void:
	if visible: _put_back()
