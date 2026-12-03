extends MeshInstance3D

## While Nera looks, the sleeve is drawn back from the same fingerless
## glove. This short-lived view owns only the right hem and the uncovered skin.
const ART := "res://assets/characters/kael_eastern_crossing_wrist.res"
const VIEW := ^"EasternCrossingWrist"
const RANGER := "Kael_MI_Ranger"
const SKIN := "Kael_MI_Regular_Male"

var body: MeshInstance3D
var rig: Skeleton3D
var actor_motion: Node
var original: ArrayMesh
var turned: ArrayMesh
var contact: Marker3D
var bones := PackedInt32Array()
var positions := PackedVector3Array()
var directions := PackedVector3Array()
var weights := PackedFloat32Array()
var closed := false

static func reveal(player: Node) -> Node:
	if not is_instance_valid(player) or not player.is_inside_tree() or player.is_queued_for_deletion(): return null
	var animation: Node=player.get("animation_driver")
	if not is_instance_valid(animation) or not animation.is_valid() or animation.dead or not animation.story_dialogue_active: return null
	var source:=animation.character_root.find_child("P01_MotionFittedAssembly",true,false) as MeshInstance3D
	var armature:=animation.get_skeleton() as Skeleton3D
	if not is_instance_valid(source) or not is_instance_valid(armature) or source.skin==null or source.get_node_or_null(source.skeleton)!=armature: return null
	if source.layers==0 or not source.is_visible_in_tree() or source.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: return null
	var earlier:=source.get_node_or_null(VIEW)
	if earlier!=null and not earlier.is_queued_for_deletion():
		if is_instance_valid(earlier.marker()): return earlier
		earlier.retire()
	var base:=source.mesh as ArrayMesh
	if base==null or not ResourceLoader.exists(ART,"ArrayMesh"): return null
	var ranger:=base.surface_find_by_name(RANGER)
	var skin_slot:=base.surface_find_by_name(SKIN)
	if ranger<0 or skin_slot<0: return null
	var complexion:=source.get_active_material(skin_slot)
	var art:=load(ART) as ArrayMesh
	if art==null or complexion==null or art.surface_find_by_name("NativeWrist")<0: return null
	var view:=new()
	view.body=source
	view.rig=armature
	view.actor_motion=animation
	view.original=base
	view.turned=_pull_sleeve(base,ranger,art)
	if view.turned==null or not view._fit(art):
		view.free()
		return null
	view.name="EasternCrossingWrist"
	view.mesh=art
	view.skin=source.skin
	view.layers=source.layers
	view.cast_shadow=source.cast_shadow
	view.custom_aabb=source.custom_aabb if source.custom_aabb.has_volume() else source.get_aabb()
	view.lod_bias=source.lod_bias
	view.visibility_range_begin=source.visibility_range_begin
	view.visibility_range_end=source.visibility_range_end
	view.visibility_range_begin_margin=source.visibility_range_begin_margin
	view.visibility_range_end_margin=source.visibility_range_end_margin
	view.visibility_range_fade_mode=source.visibility_range_fade_mode
	view.set_surface_override_material(art.surface_find_by_name("NativeWrist"),complexion)
	view._swap(view.turned)
	source.add_child(view)
	view.skeleton=view.get_path_to(armature)
	view.contact=Marker3D.new()
	view.contact.name="KaelOldWristMarks"
	view.add_child(view.contact)
	armature.skeleton_updated.connect(view._follow)
	source.visibility_changed.connect(view._body_visibility)
	player.tree_exiting.connect(view.retire,CONNECT_ONE_SHOT)
	view._follow()
	return view

static func _pull_sleeve(source:ArrayMesh,slot:int,art:ArrayMesh) -> ArrayMesh:
	# Keep every original surface material, skin, index and distance LOD.
	# A hand already uncovered for Mira has different ranger indices and
	# remains entirely with its own presentation.
	var records:Array=source.get("_surfaces").duplicate(false)
	var retained:Dictionary=records[slot]
	if int(retained.format)!=art.get_meta("ranger_format") or int(retained.vertex_count)!=art.get_meta("ranger_vertices") or int(retained.index_count)!=art.get_meta("ranger_indices"): return null
	var copy:=retained.duplicate(false)
	copy.merge(art.get_meta("ranger_changes"),true)
	records[slot]=copy
	var outfit:=ArrayMesh.new()
	for i in source.get_blend_shape_count(): outfit.add_blend_shape(source.get_blend_shape_name(i))
	outfit.blend_shape_mode=source.blend_shape_mode
	outfit.set("_surfaces",records)
	outfit.custom_aabb=source.custom_aabb
	return outfit

func _swap(target:ArrayMesh) -> void:
	var materials: Array[Material]=[]
	var expression:=PackedFloat32Array()
	for i in body.mesh.get_surface_count(): materials.append(body.get_surface_override_material(i))
	for i in body.get_blend_shape_count(): expression.append(body.get_blend_shape_value(i))
	body.mesh=target
	for i in materials.size(): body.set_surface_override_material(i,materials[i])
	for i in expression.size(): body.set_blend_shape_value(i,expression[i])

func _fit(art:ArrayMesh) -> bool:
	var slots:PackedInt32Array=art.get_meta("binds")
	weights=art.get_meta("weights")
	if slots.is_empty() or slots.size()!=weights.size(): return false
	var at:Vector3=art.get_meta("point")
	var out:Vector3=art.get_meta("outward")
	for bind in slots:
		if bind>=body.skin.get_bind_count(): return false
		var bone:=rig.find_bone(body.skin.get_bind_name(bind))
		if bone<0: return false
		var to_bone:=body.skin.get_bind_pose(bind)
		bones.append(bone)
		positions.append(to_bone*at)
		directions.append(to_bone.basis.inverse().transposed()*out)
	return true

func marker() -> Marker3D:
	if closed or not is_instance_valid(contact) or not is_instance_valid(body) or body.mesh!=turned or not is_visible_in_tree() or body.layers==0 or body.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: return null
	_follow()
	return null if closed else contact

func _follow() -> void:
	if closed or not is_instance_valid(rig) or not is_instance_valid(contact) or not is_instance_valid(body): return
	if body.mesh!=turned or not is_instance_valid(actor_motion) or actor_motion.dead or not actor_motion.story_dialogue_active:
		retire()
		return
	if layers!=body.layers: layers=body.layers
	if cast_shadow!=body.cast_shadow: cast_shadow=body.cast_shadow
	var at:=Vector3.ZERO
	var out:=Vector3.ZERO
	for i in bones.size():
		var pose:=rig.get_bone_global_pose(bones[i])
		at+=(pose*positions[i])*weights[i]
		out+=(pose.basis.inverse().transposed()*directions[i])*weights[i]
	out=(rig.global_basis.inverse().transposed()*out).normalized()
	if out.is_zero_approx(): return
	var up:=Vector3.UP if absf(out.y)<.96 else Vector3.FORWARD
	contact.global_transform=Transform3D(Basis.looking_at(-out,up),rig.to_global(at))

func _body_visibility() -> void:
	if is_instance_valid(body) and not body.is_visible_in_tree(): retire()

func _exit_tree() -> void:
	_restore()

func _restore() -> void:
	if closed: return
	closed=true
	if is_instance_valid(rig) and rig.skeleton_updated.is_connected(_follow): rig.skeleton_updated.disconnect(_follow)
	if is_instance_valid(body):
		if body.visibility_changed.is_connected(_body_visibility): body.visibility_changed.disconnect(_body_visibility)
		if is_instance_valid(turned) and body.mesh==turned and is_instance_valid(original): _swap(original)

func retire() -> void:
	if closed: return
	_restore()
	hide()
	name="RetiringCrossingWrist"
	queue_free()
