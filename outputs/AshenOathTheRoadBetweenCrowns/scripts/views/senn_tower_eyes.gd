extends Marker3D

## Dress only the two curved C07 globe UVs on the original anatomy surface.
## Head, jaw, brows, lids and attached clothing keep their imported draw.
const Cast = preload("res://scripts/story_cast_profile.gd")
const ART := "res://assets/characters/senn_tower_eyes.res"
const NAME := &"SennsGreyEyes"
const QUEST := "main_soldier_without_banner"
var _body: MeshInstance3D
var _rig: Skeleton3D
var _paint: ShaderMaterial
var _game: Node
var _story: Node
var _quests: Node
var _bones := PackedInt32Array()
var _points := PackedVector3Array()
var _directions := PackedVector3Array()
var _weights := PackedFloat32Array()
var _tracking := false

static func attach(owner: Node3D) -> void:
	if not is_instance_valid(owner): return
	var body := owner.find_child("C07_MotionFittedAssembly",true,false) as MeshInstance3D
	if body==null or body.skin==null or body.mesh==null or body.mesh.get_surface_count()==0: return
	if body.get_node_or_null(NodePath(NAME))!=null or body.material_override!=null: return
	var native := body.get_active_material(0) as StandardMaterial3D
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig==null or native==null or not ResourceLoader.exists(ART,"ShaderMaterial"): return
	var original := load(ART) as ShaderMaterial
	if original==null or not original.has_meta("pupils"): return
	var pair := new()
	pair.name=NAME
	pair._body=body
	pair._rig=rig
	if not pair._bind(original.get_meta("pupils")):
		pair.free()
		return
	pair._paint=original.duplicate(false) as ShaderMaterial
	var anatomy := native.duplicate(false) as StandardMaterial3D
	pair._paint.next_pass=anatomy.next_pass
	anatomy.next_pass=pair._paint
	body.set_surface_override_material(0,anatomy)
	body.add_child(pair)

func _bind(samples: Dictionary) -> bool:
	for side: String in ["L","R"]:
		var slots: PackedInt32Array=samples[side].binds
		var weights: PackedFloat32Array=samples[side].weights
		var point: Vector3=samples[side].point
		var has_eye := false
		for i in slots.size():
			var slot := slots[i]
			if slot<0 or slot>=_body.skin.get_bind_count(): return false
			var bone := _rig.find_bone(_body.skin.get_bind_name(slot))
			if bone<0: bone=_body.skin.get_bind_bone(slot)
			if bone<0: return false
			if _rig.get_bone_name(bone)==StringName("Face_Eye_"+side): has_eye=true
			var bind := _body.skin.get_bind_pose(slot)
			_bones.append(bone)
			_points.append(bind*point)
			_directions.append(bind.basis.inverse().transposed()*Vector3.BACK)
			_weights.append(.5*weights[i])
		if not has_eye: return false
	return true

static func marker(owner: Node3D) -> Marker3D:
	if not is_instance_valid(owner): return null
	var eyes = owner.find_child(str(NAME),true,false)
	if eyes==null or not eyes.is_visible_in_tree() or eyes._body.layers==0: return null
	eyes._tracking=true
	eyes._watch()
	eyes._follow()
	return eyes as Marker3D

func _follow() -> void:
	if not is_inside_tree() or not is_instance_valid(_rig): return
	var center := Vector3.ZERO
	var forward := Vector3.ZERO
	for i in _bones.size():
		var transform_now := _rig.get_bone_global_pose(_bones[i])
		center+=(transform_now*_points[i])*_weights[i]
		forward+=(transform_now.basis.inverse().transposed()*_directions[i])*_weights[i]
	var normal := (_rig.global_basis.inverse().transposed()*forward).normalized()
	if normal.is_zero_approx(): return
	var up := Vector3.UP if absf(normal.dot(Vector3.UP))<.96 else Vector3.FORWARD
	global_transform=Transform3D(Basis.looking_at(-normal,up),_rig.to_global(center))

func _watch() -> void:
	if not is_instance_valid(_rig) or not _tracking: return
	if is_visible_in_tree():
		if not _rig.skeleton_updated.is_connected(_follow): _rig.skeleton_updated.connect(_follow)
	elif _rig.skeleton_updated.is_connected(_follow): _rig.skeleton_updated.disconnect(_follow)

func _enter_tree() -> void:
	call_deferred("_bind_game")

func _bind_game() -> void:
	if not is_inside_tree(): return
	var host := get_parent()
	while host!=null and not host.has_method("_handle_interaction"): host=host.get_parent()
	if host==null: return
	var story := host.get("story_state") as Node
	var quests := host.get("quests") as Node
	if host!=_game or story!=_story or quests!=_quests:
		_disconnect_game()
		_game=host
		_story=story
		_quests=quests
		_game.zone_changed.connect(_zone_changed)
		if is_instance_valid(_story): _story.changed.connect(_dress)
		if is_instance_valid(_quests): _quests.changed.connect(_dress)
	_dress()

func _zone_changed(_zone: String) -> void:
	_bind_game()

func _at_checkpoint() -> bool:
	if not is_instance_valid(_game) or not is_instance_valid(_quests) or not is_instance_valid(_story): return false
	if _game.current_zone_id!="bandit_road" or not _quests.is_active(QUEST) or _quests.is_objective_done(QUEST,"senn_choice"): return false
	if str(_story.get_flag("senn_fate","")) not in ["","unresolved"]: return false
	var captain := Cast.registered_actor(_game.zone_root,"captain_senn")
	return is_instance_valid(captain) and captain.is_ancestor_of(self)

func _dress() -> void:
	if _paint!=null: _paint.set_shader_parameter("poor_sleep",1. if _at_checkpoint() else 0.)

func _notification(what: int) -> void:
	if what==NOTIFICATION_VISIBILITY_CHANGED and is_inside_tree():
		_watch()
		if is_visible_in_tree(): _dress()

func _disconnect_game() -> void:
	if is_instance_valid(_game) and _game.zone_changed.is_connected(_zone_changed): _game.zone_changed.disconnect(_zone_changed)
	if is_instance_valid(_story) and _story.changed.is_connected(_dress): _story.changed.disconnect(_dress)
	if is_instance_valid(_quests) and _quests.changed.is_connected(_dress): _quests.changed.disconnect(_dress)
	_game=null
	_story=null
	_quests=null

func _exit_tree() -> void:
	_disconnect_game()
	if _paint!=null: _paint.set_shader_parameter("poor_sleep",0.)
	if is_instance_valid(_rig) and _rig.skeleton_updated.is_connected(_follow): _rig.skeleton_updated.disconnect(_follow)
	_tracking=false
