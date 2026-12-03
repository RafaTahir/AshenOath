extends Marker3D
## Applied only by Rook's named wardrobe branch. The shoe shells share his
## original skin. Each camera mark lives on the real foot below its repair.

const MODEL := "res://assets/characters/rook_boot_repairs.res"
const PIECE := ^"RookMendedBoots"

var _rig: Skeleton3D
var _bones := PackedInt32Array()
var _in_bone := PackedVector3Array()
var _normals := PackedVector3Array()
var _weights := PackedFloat32Array()


static func attach(owner: Node3D) -> void:
	if not is_instance_valid(owner): return
	var body := owner.find_child("C02_MotionFittedAssembly", true, false) as MeshInstance3D
	if body == null or body.skin == null or body.has_node(PIECE): return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null or not ResourceLoader.exists(MODEL, "ArrayMesh"): return
	var mesh := load(MODEL) as ArrayMesh
	if mesh == null: return
	var boots := MeshInstance3D.new()
	boots.name = PIECE.get_name(0)
	boots.mesh = mesh
	boots.skin = body.skin
	boots.layers = body.layers
	boots.cast_shadow = body.cast_shadow
	boots.lod_bias = body.lod_bias
	boots.visibility_range_begin = body.visibility_range_begin
	boots.visibility_range_end = body.visibility_range_end
	boots.visibility_range_begin_margin = body.visibility_range_begin_margin
	boots.visibility_range_end_margin = body.visibility_range_end_margin
	boots.visibility_range_fade_mode = body.visibility_range_fade_mode
	boots.custom_aabb = body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	body.add_child(boots)
	boots.skeleton = boots.get_path_to(rig)
	for label: String in ["RookBootToeMend", "RookBootHeelMend"]:
		_add_mark(rig, body.skin, label, mesh.get_meta(label, {}))


static func _add_mark(rig: Skeleton3D, skin: Skin, label: String, target: Dictionary) -> void:
	var bone := StringName(target.get("bone", ""))
	if rig.find_bone(bone) < 0: return
	var bind := int(target.get("bind", -1))
	if bind < 0 or bind >= skin.get_bind_count() or skin.get_bind_name(bind) != bone: return
	var socket_name := label + "Socket"
	var socket := rig.get_node_or_null(NodePath(socket_name)) as BoneAttachment3D
	if socket == null:
		socket = BoneAttachment3D.new()
		socket.name = socket_name
		socket.bone_name = bone
		rig.add_child(socket)
	if socket.has_node(NodePath(label)): return
	var marker := new()
	marker.name = label
	marker._rig = rig
	var binds: PackedInt32Array = target.binds
	marker._weights = target.weights
	for index in binds:
		var linked := rig.find_bone(skin.get_bind_name(index))
		if linked < 0:
			marker.free()
			return
		var rest_to_bone := skin.get_bind_pose(index)
		marker._bones.append(linked)
		marker._in_bone.append(rest_to_bone * Vector3(target.point))
		marker._normals.append((rest_to_bone.basis.inverse().transposed() * Vector3(target.normal)))
	socket.add_child(marker)
	rig.skeleton_updated.connect(marker._follow)
	marker._follow()


func _follow() -> void:
	if not is_inside_tree() or not is_visible_in_tree(): return
	var point := Vector3.ZERO
	var normal := Vector3.ZERO
	for i in _bones.size():
		var pose := _rig.get_bone_global_pose(_bones[i])
		point += (pose * _in_bone[i]) * _weights[i]
		normal += (pose.basis.inverse().transposed() * _normals[i]) * _weights[i]
	# Compute the residual relative to the dominant foot joint. This keeps
	# the landmark on the repaired upper even while Rook rolls through a step.
	var foot := _rig.get_bone_global_pose(_bones[0])
	position = foot.affine_inverse() * point
	var outward := (foot.basis.inverse() * normal).normalized()
	var up := Vector3.UP if absf(outward.dot(Vector3.UP)) < .95 else Vector3.FORWARD
	basis = Basis.looking_at(-outward, up)
