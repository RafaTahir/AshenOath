extends MeshInstance3D

## Fresh ink belongs to Vale's first shift in the damp Record Hall. The
## prepared facial skin and Archive costume both continue to own their motion.
const Cast = preload("res://scripts/story_cast_profile.gd")
const ART := "res://assets/characters/vale_archive_ink.res"
const PIECE := &"ValesArchiveInk"
const LANDMARK := &"InkOnValesCheek"
const QUEST := "main_blood_under_stone"

var _body: MeshInstance3D
var _rig: Skeleton3D
var _mark: Marker3D
var _host: Node
var _story: Node
var _quests: Node
var _slots := PackedInt32Array()
var _positions := PackedVector3Array()
var _normals := PackedVector3Array()
var _weights := PackedFloat32Array()

static func attach(owner: Node3D) -> void:
	if not is_instance_valid(owner): return
	var body := owner.find_child("C09_MotionFittedAssembly",true,false) as MeshInstance3D
	if body == null or body.skin == null or body.get_node_or_null(NodePath(PIECE)) != null: return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null or not ResourceLoader.exists(ART,"ArrayMesh"): return
	var original := load(ART) as ArrayMesh
	if original == null or not original.has_meta("touch"): return
	var ink := new()
	ink.name = PIECE
	ink._body = body
	ink._rig = rig
	ink.mesh = original
	ink.skin = body.skin
	ink.layers = body.layers
	ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ink.lod_bias = body.lod_bias
	ink.visibility_range_begin = body.visibility_range_begin
	ink.visibility_range_end = body.visibility_range_end
	ink.visibility_range_begin_margin = body.visibility_range_begin_margin
	ink.visibility_range_end_margin = body.visibility_range_end_margin
	ink.visibility_range_fade_mode = body.visibility_range_fade_mode
	ink.custom_aabb = body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	if not ink._bind_landmark(original.get_meta("touch")):
		ink.free()
		return
	ink.hide()
	body.add_child(ink)
	ink.skeleton = ink.get_path_to(rig)

func _bind_landmark(sample: Dictionary) -> bool:
	var slot: PackedInt32Array = sample.slot
	var positions: PackedVector3Array = sample.point
	var normals: PackedVector3Array = sample.normal
	for i in slot.size():
		var id := _rig.find_bone(skin.get_bind_name(slot[i]))
		if id < 0: id = skin.get_bind_bone(slot[i])
		if id < 0: return false
		var bind := skin.get_bind_pose(slot[i])
		_slots.append(id)
		_positions.append(bind * positions[i])
		_normals.append(bind.basis.inverse().transposed() * normals[i])
	_weights = sample.weight
	_mark = Marker3D.new()
	_mark.name = LANDMARK
	add_child(_mark)
	return true

func _enter_tree() -> void:
	call_deferred("_bind_game")

func _bind_game() -> void:
	if not is_inside_tree(): return
	var game := get_parent()
	while game != null and not game.has_method("_handle_interaction"):
		game = game.get_parent()
	if game == null: return
	if _host != game:
		_disconnect_signals()
		_host = game
		_host.zone_changed.connect(_zone_changed)
	var story := game.get("story_state") as Node
	var quests := game.get("quests") as Node
	if not is_instance_valid(story) or not is_instance_valid(quests): return
	if _story != story:
		if is_instance_valid(_story) and _story.changed.is_connected(_dress): _story.changed.disconnect(_dress)
		_story = story
		_story.changed.connect(_dress)
	if _quests != quests:
		if is_instance_valid(_quests) and _quests.changed.is_connected(_dress): _quests.changed.disconnect(_dress)
		_quests = quests
		_quests.changed.connect(_dress)
	_dress()

func _zone_changed(_zone_id: String) -> void:
	_bind_game()

func _dress() -> void:
	var keeper: Node3D = null
	if is_instance_valid(_host) and _host.current_zone_id == "record_hall":
		keeper = Cast.registered_actor(_host.zone_root, "vargan_record_keeper")
	visible = is_instance_valid(keeper) and keeper.is_ancestor_of(self) and is_instance_valid(_story) \
		and is_instance_valid(_quests) and _story.get_flag("novel_edition", 0) == 1 \
		and _quests.is_active(QUEST) and not _quests.is_objective_done(QUEST, "recover_ledger")
	_watch_rig()

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_inside_tree(): _watch_rig()

func _watch_rig() -> void:
	if not is_instance_valid(_rig): return
	if is_visible_in_tree():
		if not _rig.skeleton_updated.is_connected(_follow): _rig.skeleton_updated.connect(_follow)
		_follow()
	elif _rig.skeleton_updated.is_connected(_follow):
		_rig.skeleton_updated.disconnect(_follow)

func _follow() -> void:
	if not is_instance_valid(_mark) or not is_inside_tree(): return
	var p := Vector3.ZERO
	var n := Vector3.ZERO
	for i in _slots.size():
		var pose := _rig.get_bone_global_pose(_slots[i])
		p += (pose * _positions[i]) * _weights[i]
		n += (pose.basis.inverse().transposed() * _normals[i]) * _weights[i]
	var world_normal := (_rig.global_basis.inverse().transposed()*n).normalized()
	if world_normal.is_zero_approx(): return
	var up := Vector3.UP if absf(world_normal.dot(Vector3.UP)) < .96 else Vector3.FORWARD
	_mark.global_transform = Transform3D(Basis.looking_at(-world_normal,up),_rig.to_global(p))

static func marker(owner: Node3D) -> Marker3D:
	if not is_instance_valid(owner): return null
	var ink = owner.find_child(str(PIECE),true,false)
	if ink == null or not ink.is_visible_in_tree() or ink.layers == 0 or ink._body.layers == 0: return null
	ink._follow()
	return ink._mark

func _disconnect_signals() -> void:
	if is_instance_valid(_host) and _host.zone_changed.is_connected(_zone_changed): _host.zone_changed.disconnect(_zone_changed)
	if is_instance_valid(_story) and _story.changed.is_connected(_dress): _story.changed.disconnect(_dress)
	if is_instance_valid(_quests) and _quests.changed.is_connected(_dress): _quests.changed.disconnect(_dress)
	_host = null
	_story = null
	_quests = null

func _exit_tree() -> void:
	_disconnect_signals()
	if is_instance_valid(_rig) and _rig.skeleton_updated.is_connected(_follow): _rig.skeleton_updated.disconnect(_follow)
