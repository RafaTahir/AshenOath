extends Marker3D
## Weighted center of the repair for close views of Elna's own elbow.

const PATCH := "res://assets/characters/elna_elbow_patch.res"
var _skeleton: Skeleton3D
var _bones := PackedInt32Array()
var _in_bone := PackedVector3Array()
var _weights := PackedFloat32Array()

static func attach(owner: Node3D) -> void:
	var body := owner.find_child("C05_MotionFittedAssembly",true,false) as MeshInstance3D
	if body==null or body.skin==null or body.has_node(^"ElnaWoolRepair") or not ResourceLoader.exists(PATCH,"ArrayMesh"): return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig==null: return
	var cloth := load(PATCH) as ArrayMesh
	if cloth==null: return
	var patch := MeshInstance3D.new()
	patch.name = "ElnaWoolRepair"
	patch.mesh = cloth
	patch.skin = body.skin
	patch.layers = body.layers
	patch.cast_shadow = body.cast_shadow
	patch.visibility_range_begin = body.visibility_range_begin
	patch.visibility_range_end = body.visibility_range_end
	patch.visibility_range_begin_margin = body.visibility_range_begin_margin
	patch.visibility_range_end_margin = body.visibility_range_end_margin
	patch.visibility_range_fade_mode = body.visibility_range_fade_mode
	patch.lod_bias = body.lod_bias
	patch.custom_aabb = body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	body.add_child(patch)
	patch.skeleton = patch.get_path_to(rig)
	var marker := new()
	marker.name = "ElnaMendedElbow"
	var point: Vector3 = cloth.get_meta("mend_center")
	var binds: PackedInt32Array = cloth.get_meta("mend_bindings")
	var weights: PackedFloat32Array = cloth.get_meta("mend_weights")
	for i in binds.size():
		var bone := rig.find_bone(body.skin.get_bind_name(binds[i]))
		if bone<0: bone=body.skin.get_bind_bone(binds[i])
		if bone<0:
			marker.free()
			return
		marker._bones.append(bone)
		marker._in_bone.append(body.skin.get_bind_pose(binds[i])*point)
		marker._weights.append(weights[i])
	marker._skeleton=rig
	patch.add_child(marker)
	rig.skeleton_updated.connect(marker._follow)
	marker._follow()

func _follow() -> void:
	if not is_inside_tree() or not is_visible_in_tree(): return
	var point := Vector3.ZERO
	for i in _bones.size():
		point += (_skeleton.get_bone_global_pose(_bones[i])*_in_bone[i])*_weights[i]
	global_position = _skeleton.to_global(point)
