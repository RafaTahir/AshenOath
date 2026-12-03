extends RefCounted

const LINE := "res://assets/characters/neras_spare_line.res"
const DARN := "res://assets/characters/neras_mended_coat.res"
const BODY := &"C12_MotionFittedAssembly"
const HANK := ^"NerasSpareLine"
const SLEEVE := ^"DarnInNerasLeftSleeve"

## These optional contacts use the same four influences as the real rope.
## +Z is the outward face of the strand; +X follows it toward the second pin.
class Contact extends Marker3D:
	var rig: Skeleton3D
	var bones := PackedInt32Array()
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedVector3Array()
	var weights := PackedFloat32Array()

	func fit(skeleton: Skeleton3D,skin: Skin,data: Dictionary) -> bool:
		rig=skeleton
		var slots: PackedInt32Array=data.slots
		var share: PackedFloat32Array=data.weights
		var p: Vector3=data.point
		var n: Vector3=data.normal
		var tangent: Vector3=data.along
		for i in slots.size():
			if share[i]<=.000001: continue
			var slot:=slots[i]
			if slot<0 or slot>=skin.get_bind_count(): return false
			var joint:=rig.find_bone(skin.get_bind_name(slot))
			if joint<0: joint=skin.get_bind_bone(slot)
			if joint<0 or joint>=rig.get_bone_count(): return false
			var from_mesh:=skin.get_bind_pose(slot)
			bones.append(joint)
			points.append(from_mesh*p)
			normals.append(from_mesh.basis.inverse().transposed()*n)
			tangents.append(from_mesh.basis*tangent)
			weights.append(share[i])
		return not bones.is_empty()

	func _ready() -> void:
		visibility_changed.connect(_watch)
		_watch()

	func _exit_tree() -> void:
		if is_instance_valid(rig) and rig.skeleton_updated.is_connected(_follow):
			rig.skeleton_updated.disconnect(_follow)

	func _watch() -> void:
		if not is_instance_valid(rig): return
		if is_visible_in_tree():
			if not rig.skeleton_updated.is_connected(_follow): rig.skeleton_updated.connect(_follow)
			_follow()
		elif rig.skeleton_updated.is_connected(_follow):
			rig.skeleton_updated.disconnect(_follow)

	func _follow() -> void:
		if not is_inside_tree() or not is_instance_valid(rig): return
		var p:=Vector3.ZERO
		var n:=Vector3.ZERO
		var line:=Vector3.ZERO
		for i in bones.size():
			var pose:=rig.get_bone_global_pose(bones[i])
			p+=(pose*points[i])*weights[i]
			n+=(pose.basis.inverse().transposed()*normals[i])*weights[i]
			line+=(pose.basis*tangents[i])*weights[i]
		var outward:=(rig.global_basis.inverse().transposed()*n).normalized()
		var along:=(rig.global_basis*line).slide(outward).normalized()
		if outward.length_squared()<.9 or along.length_squared()<.9: return
		global_transform=Transform3D(Basis(along,outward.cross(along),outward),rig.to_global(p))

## Call from the role's own current load/work state. Her other appearances
## need neither the additional mesh nor a different version of her animation.
static func set_carried(owner: Node3D,enabled: bool) -> void:
	_fit(owner,HANK,LINE,enabled)

static func wear_mended_coat(owner: Node3D) -> void:
	_fit(owner,SLEEVE,DARN,true)

static func _fit(owner: Node3D,path: NodePath,art: String,enabled: bool) -> void:
	var body:=_body(owner)
	if body==null or body.skin==null: return
	var piece:=body.get_node_or_null(path) as MeshInstance3D
	if piece!=null:
		piece.visible=enabled
		return
	if not enabled or not ResourceLoader.exists(art,"ArrayMesh"): return
	var rig:=body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig==null: return
	var lay:=load(art) as ArrayMesh
	if lay==null: return
	piece=MeshInstance3D.new()
	piece.name=path.get_name(0)
	piece.mesh=lay
	piece.skin=body.skin
	piece.layers=body.layers
	piece.lod_bias=body.lod_bias
	piece.cast_shadow=body.cast_shadow
	piece.visibility_range_begin=body.visibility_range_begin
	piece.visibility_range_end=body.visibility_range_end
	piece.visibility_range_begin_margin=body.visibility_range_begin_margin
	piece.visibility_range_end_margin=body.visibility_range_end_margin
	piece.visibility_range_fade_mode=body.visibility_range_fade_mode
	var bounds:=body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	piece.custom_aabb=bounds.merge(lay.get_aabb())
	body.add_child(piece)
	piece.skeleton=piece.get_path_to(rig)

static func marker(owner: Node3D,second: bool=false) -> Marker3D:
	return _marker(owner,HANK,&"coil_next" if second else &"coil_face",^"AlongHempTurn" if second else ^"FaceOfHempTurn")

static func sleeve_marker(owner: Node3D) -> Marker3D:
	return _marker(owner,SLEEVE,&"darn",^"MendedWoolContact")

static func _marker(owner: Node3D,piece: NodePath,key: StringName,path: NodePath) -> Marker3D:
	var body:=_body(owner)
	if body==null or body.layers==0: return null
	var hank:=body.get_node_or_null(piece) as MeshInstance3D
	if hank==null or not hank.is_visible_in_tree(): return null
	var result:=hank.get_node_or_null(path) as Contact
	if result!=null:
		result._follow()
		return result
	var rig:=body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig==null or body.skin==null or not hank.mesh.has_meta(key): return null
	result=Contact.new()
	result.name=path.get_name(0)
	if not result.fit(rig,body.skin,hank.mesh.get_meta(key)):
		result.free()
		return null
	hank.add_child(result)
	return result

## Dialogue modifiers can sample immediately after moving Nera's own bones,
## even before the next skeleton_updated notification has been delivered.
static func sample(pin: Marker3D) -> Transform3D:
	var contact:=pin as Contact
	if not is_instance_valid(contact) or not contact.is_visible_in_tree(): return Transform3D.IDENTITY
	contact._follow()
	return contact.global_transform

static func _body(owner: Node3D) -> MeshInstance3D:
	if not is_instance_valid(owner): return null
	if owner.name==BODY and owner is MeshInstance3D: return owner as MeshInstance3D
	return owner.find_child(BODY,true,false) as MeshInstance3D
