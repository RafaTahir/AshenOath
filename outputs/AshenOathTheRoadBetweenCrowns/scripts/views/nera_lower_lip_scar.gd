extends MeshInstance3D

## Nera's original lower-lip surface drives both the mature seam and its
## camera contact. Only the separate dry clay is conditional on the cart visit.
const Cast = preload("res://scripts/story_cast_profile.gd")
const Saga = preload("res://scripts/saga_catalog.gd")
const ART := "res://assets/characters/nera_lower_lip_scar.res"
const PIECE := &"NerasHealedLip"
const LANDMARK := &"NerasLowerLipScar"
const QUEST := "side_escort_01"

var _body: MeshInstance3D
var _skeleton: Skeleton3D
var _contact: Marker3D
var _mud: MeshInstance3D
var _game: Node
var _quests: Node
var _story: Node
var _finish: StandardMaterial3D
var _joints := PackedInt32Array()
var _positions := PackedVector3Array()
var _normals := PackedVector3Array()
var _weights := PackedFloat32Array()

static func attach(owner: Node3D) -> void:
	if not is_instance_valid(owner): return
	var body := owner.find_child("C12_MotionFittedAssembly",true,false) as MeshInstance3D
	if body == null or body.skin == null or body.get_node_or_null(NodePath(PIECE)) != null: return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null or not ResourceLoader.exists(ART,"ArrayMesh"): return
	var art := load(ART) as ArrayMesh
	if art == null or not art.has_meta("touch"): return
	var seam := new()
	seam.name = PIECE
	seam._body = body
	seam._skeleton = rig
	seam.mesh = art
	_fit(seam,body)
	if not seam._bind_contact(art.get_meta("touch")):
		seam.free()
		return
	var clay := art.get_meta("arrival_clay",null) as ArrayMesh
	if clay != null:
		seam._mud = MeshInstance3D.new()
		seam._mud.name = &"FirstArrivalClay"
		seam._mud.mesh = clay
		_fit(seam._mud,body)
		seam._mud.hide()
		seam.add_child(seam._mud)
	body.add_child(seam)
	seam.skeleton = seam.get_path_to(rig)
	if seam._mud != null: seam._mud.skeleton = seam._mud.get_path_to(rig)

static func _fit(draw: MeshInstance3D, body: MeshInstance3D) -> void:
	draw.skin = body.skin
	draw.layers = body.layers
	draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	draw.lod_bias = body.lod_bias
	draw.visibility_range_begin = body.visibility_range_begin
	draw.visibility_range_end = body.visibility_range_end
	draw.visibility_range_begin_margin = body.visibility_range_begin_margin
	draw.visibility_range_end_margin = body.visibility_range_end_margin
	draw.visibility_range_fade_mode = body.visibility_range_fade_mode
	draw.custom_aabb = body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()

func _bind_contact(sample: Dictionary) -> bool:
	var slots: PackedInt32Array = sample.slot
	var points: PackedVector3Array = sample.point
	var directions: PackedVector3Array = sample.normal
	for i in slots.size():
		var joint := _skeleton.find_bone(skin.get_bind_name(slots[i]))
		if joint<0: joint = skin.get_bind_bone(slots[i])
		if joint<0: return false
		var bind := skin.get_bind_pose(slots[i])
		_joints.append(joint)
		_positions.append(bind*points[i])
		_normals.append(bind.basis.inverse().transposed()*directions[i])
	_weights = sample.weight
	_contact = Marker3D.new()
	_contact.name = LANDMARK
	add_child(_contact)
	return true

static func marker(owner: Node3D) -> Marker3D:
	if not is_instance_valid(owner): return null
	var seam = owner.find_child(str(PIECE),true,false)
	if seam == null or not seam.is_visible_in_tree() or seam.layers == 0 or seam._body.layers == 0: return null
	seam._follow()
	return seam._contact

static func set_press(owner: Node3D, amount: float) -> void:
	if not is_instance_valid(owner): return
	var seam = owner.find_child(str(PIECE),true,false)
	if seam != null: seam._press(clampf(amount,0.,1.))

func _press(amount: float) -> void:
	if amount <= .0001:
		if _finish != null: set_surface_override_material(0,null)
		return
	if _finish == null:
		_finish = mesh.surface_get_material(0).duplicate() as StandardMaterial3D
	if get_surface_override_material(0) != _finish: set_surface_override_material(0,_finish)
	# Color stays local to the scar. Neither signal nor contrast moves the jaw.
	_finish.albedo_color = Color(1.+.12*amount,1.+.11*amount,1.+.095*amount,1.)
	_finish.roughness = .59+.085*amount
	_finish.normal_scale = .38-.09*amount

func _follow() -> void:
	if not is_instance_valid(_contact) or not is_instance_valid(_skeleton) or not is_inside_tree(): return
	var point := Vector3.ZERO
	var normal := Vector3.ZERO
	for i in _joints.size():
		var pose := _skeleton.get_bone_global_pose(_joints[i])
		point += (pose*_positions[i])*_weights[i]
		normal += (pose.basis.inverse().transposed()*_normals[i])*_weights[i]
	var outward := (_skeleton.global_basis.inverse().transposed()*normal).normalized()
	if outward.is_zero_approx(): return
	var up := Vector3.UP if absf(outward.dot(Vector3.UP))<.96 else Vector3.FORWARD
	_contact.global_transform = Transform3D(Basis.looking_at(-outward,up),_skeleton.to_global(point))

func _enter_tree() -> void:
	call_deferred("_bind_game")

func _bind_game() -> void:
	if not is_inside_tree(): return
	_watch_face()
	var host := get_parent()
	while host != null and not host.has_method("_handle_interaction"): host = host.get_parent()
	if host == null or _mud == null: return
	var quests := host.get("quests") as Node
	var story := host.get("story_state") as Node
	if host != _game or quests != _quests or story != _story:
		_disconnect_game()
		_game = host
		_quests = quests
		_story = story
		_game.zone_changed.connect(_zone_changed)
		if is_instance_valid(_quests): _quests.changed.connect(_refresh_clay)
		if is_instance_valid(_story): _story.changed.connect(_refresh_clay)
	_refresh_clay()

func _zone_changed(_zone: String) -> void:
	_bind_game()

func _refresh_clay() -> void:
	if _mud != null: _mud.visible = _at_first_arrival()

func _at_first_arrival() -> bool:
	if not is_inside_tree() or not is_instance_valid(_game) or not is_instance_valid(_story) or not is_instance_valid(_quests): return false
	if _game.current_zone_id != "greyfen": return false
	if _quests.is_completed(QUEST) or _quests.is_objective_done(QUEST,"steady_arrival"): return false
	var site: Dictionary = Saga.person_location("saga_maren",_quests,_story)
	if site.zone != "greyfen" or site.site != "arrivals": return false
	var person := Cast.registered_actor(_game.zone_root,"saga_maren")
	if not is_instance_valid(person): return false
	if not person.is_ancestor_of(self):
		var alias_id := int(_game.player.read_presentation_tag(person, &"saga_actor_instance", 0))
		if not is_instance_id_valid(alias_id): return false
		person = instance_from_id(alias_id) as Node3D
		if person == null or not person.is_ancestor_of(self): return false
	var at: Vector3 = _game.zone_root.to_local(person.global_position)
	var cart: Vector3 = Saga.SITES.greyfen.arrivals
	return Vector2(at.x-cart.x,at.z-cart.z).length_squared()<=12.25

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_inside_tree():
		_watch_face()
		if is_visible_in_tree() and _mud != null: _refresh_clay()

func _watch_face() -> void:
	if not is_instance_valid(_skeleton): return
	if is_visible_in_tree():
		if not _skeleton.skeleton_updated.is_connected(_follow): _skeleton.skeleton_updated.connect(_follow)
		_follow()
	elif _skeleton.skeleton_updated.is_connected(_follow): _skeleton.skeleton_updated.disconnect(_follow)

func _disconnect_game() -> void:
	if is_instance_valid(_game) and _game.zone_changed.is_connected(_zone_changed): _game.zone_changed.disconnect(_zone_changed)
	if is_instance_valid(_quests) and _quests.changed.is_connected(_refresh_clay): _quests.changed.disconnect(_refresh_clay)
	if is_instance_valid(_story) and _story.changed.is_connected(_refresh_clay): _story.changed.disconnect(_refresh_clay)
	_game = null
	_quests = null
	_story = null

func _exit_tree() -> void:
	_disconnect_game()
	if is_instance_valid(_skeleton) and _skeleton.skeleton_updated.is_connected(_follow): _skeleton.skeleton_updated.disconnect(_follow)
