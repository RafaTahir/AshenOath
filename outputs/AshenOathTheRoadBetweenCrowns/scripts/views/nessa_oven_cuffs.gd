extends Marker3D
## Keep both reading points on Nessa's actual deformed linen.
const CUFFS := "res://assets/characters/nessa_oven_cuffs.res"

var rig: Skeleton3D
var indices:=PackedInt32Array()
var points:=PackedVector3Array()
var weights:=PackedFloat32Array()

static func attach(owner: Node3D) -> void:
	if not is_instance_valid(owner): return
	var body:=owner.find_child("C11_MotionFittedAssembly",true,false) as MeshInstance3D
	if body==null or body.skin==null or body.has_node("NessasTurnedSleeves") or not ResourceLoader.exists(CUFFS,"ArrayMesh"): return
	var skeleton:=body.get_node_or_null(body.skeleton) as Skeleton3D
	if skeleton==null: return
	var linen:=load(CUFFS) as ArrayMesh
	if linen==null: return
	var cuffs:=MeshInstance3D.new()
	cuffs.name="NessasTurnedSleeves"
	cuffs.mesh=linen
	cuffs.skin=body.skin
	cuffs.layers=body.layers
	cuffs.cast_shadow=body.cast_shadow
	cuffs.lod_bias=body.lod_bias
	cuffs.visibility_range_begin=body.visibility_range_begin
	cuffs.visibility_range_end=body.visibility_range_end
	cuffs.visibility_range_begin_margin=body.visibility_range_begin_margin
	cuffs.visibility_range_end_margin=body.visibility_range_end_margin
	cuffs.visibility_range_fade_mode=body.visibility_range_fade_mode
	cuffs.custom_aabb=body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	body.add_child(cuffs)
	cuffs.skeleton=cuffs.get_path_to(skeleton)
	_track(cuffs,skeleton,"NessaOvenCuff","scorch")
	_track(cuffs,skeleton,"NessaBlueMend","mend")

static func _track(cuffs: MeshInstance3D, skeleton: Skeleton3D, id: String, key: String) -> void:
	var mark:=new()
	mark.name=id
	mark.rig=skeleton
	var position_on_sleeve: Vector3=cuffs.mesh.get_meta(key+"_center")
	var slots: PackedInt32Array=cuffs.mesh.get_meta(key+"_bindings")
	var influence: PackedFloat32Array=cuffs.mesh.get_meta(key+"_weights")
	for i in slots.size():
		var slot:=slots[i]
		if slot<0 or slot>=cuffs.skin.get_bind_count(): continue
		var bone:=skeleton.find_bone(cuffs.skin.get_bind_name(slot))
		if bone<0: bone=cuffs.skin.get_bind_bone(slot)
		if bone<0:
			mark.free()
			return
		mark.indices.append(bone)
		mark.points.append(cuffs.skin.get_bind_pose(slot)*position_on_sleeve)
		mark.weights.append(influence[i])
	if mark.indices.is_empty():
		mark.free()
		return
	cuffs.add_child(mark)
	skeleton.skeleton_updated.connect(mark._follow)
	mark._follow()

func _follow() -> void:
	if not is_inside_tree() or not is_visible_in_tree() or not is_instance_valid(rig): return
	var center:=Vector3.ZERO
	for i in indices.size(): center+=(rig.get_bone_global_pose(indices[i])*points[i])*weights[i]
	global_position=rig.to_global(center)
