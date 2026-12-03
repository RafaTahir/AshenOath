extends MeshInstance3D

## Only the Stalker beside Bram's wheel has this closed eye. The opposite
## marker follows the existing dark socket on the original continuous hide.
const ART := "res://assets/characters/wychwood_hunters/m02_closed_eye.res"
const PIECE := &"CartStalkersClosedEye"
const SCAR := &"PaleEyeSeam"
const OPEN := &"RemainingEye"
var original: MeshInstance3D
var rig: Skeleton3D
var samples: Array[Dictionary] = []
var marks: Array[Marker3D] = []

static func install(enemy: CharacterBody3D, settings: Node, state: Node = null) -> void:
	if not is_instance_valid(enemy) or enemy.get("enemy_id") != "wychwood_stalker" or enemy.get_meta("wychwood_wave", -1) != 2: return
	var body := enemy.find_child("Body_lod0", true, false) as MeshInstance3D
	preload("res://scripts/views/stalker_caught_midstep.gd").install(enemy,body,settings,state)
	if body == null or body.mesh == null or body.skin == null or body.has_node(NodePath(PIECE)): return
	var skeleton_node := body.get_node_or_null(body.skeleton) as Skeleton3D
	if skeleton_node == null or not ResourceLoader.exists(ART, "ArrayMesh"): return
	var scar := load(ART) as ArrayMesh
	if scar == null or not scar.has_meta("seam") or not scar.has_meta("good_eye"): return
	var detail := new()
	detail.name = PIECE
	detail.mesh = scar
	detail.original = body
	detail.rig = skeleton_node
	detail.skin = body.skin
	detail.layers = body.layers
	detail.lod_bias = body.lod_bias
	detail.visibility_range_begin = body.visibility_range_begin
	detail.visibility_range_end = body.visibility_range_end
	detail.visibility_range_begin_margin = body.visibility_range_begin_margin
	detail.visibility_range_end_margin = body.visibility_range_end_margin
	detail.visibility_range_fade_mode = body.visibility_range_fade_mode
	detail.custom_aabb = body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	detail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not detail._bind(scar.get_meta("seam"), SCAR) or not detail._bind(scar.get_meta("good_eye"), OPEN):
		detail.free()
		return
	body.add_child(detail)
	detail.skeleton = detail.get_path_to(skeleton_node)

func _bind(contact: Dictionary, label: StringName) -> bool:
	var joints := PackedInt32Array()
	var weights := PackedFloat32Array()
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for pair: Array in contact.binds:
		var named := StringName(pair[0])
		var joint := rig.find_bone(named)
		if joint < 0: return false
		var i := _skin_slot(named, joint)
		if i < 0: return false
		var bind := skin.get_bind_pose(i)
		joints.append(joint)
		weights.append(float(pair[1]))
		points.append(bind * (contact.point as Vector3))
		normals.append(bind.basis.inverse().transposed() * (contact.normal as Vector3))
	if joints.is_empty(): return false
	samples.append({"joints":joints, "weights":weights, "points":points, "normals":normals})
	var pin := Marker3D.new()
	pin.name = label
	add_child(pin)
	marks.append(pin)
	return true

func _skin_slot(named: StringName, bone: int) -> int:
	for index in skin.get_bind_count():
		var id := skin.get_bind_name(index)
		if id == named or id == &"" and skin.get_bind_bone(index) == bone: return index
	return -1

static func marker(enemy: Node3D, good_eye: bool = false) -> Marker3D:
	if not is_instance_valid(enemy) or not enemy.is_visible_in_tree(): return null
	var detail = enemy.find_child(str(PIECE), true, false)
	if detail == null or not detail.is_visible_in_tree() or detail.layers == 0 or detail.original.layers == 0: return null
	if not detail.rig.skeleton_updated.is_connected(detail._follow):
		detail.rig.skeleton_updated.connect(detail._follow)
	detail._follow()
	return detail.marks[1 if good_eye else 0]

func _follow() -> void:
	if not is_inside_tree() or not is_visible_in_tree() or not is_instance_valid(rig): return
	for index in samples.size():
		var sample := samples[index]
		var p := Vector3.ZERO
		var n := Vector3.ZERO
		for i in sample.joints.size():
			var at := rig.get_bone_global_pose(int(sample.joints[i]))
			p += (at * (sample.points[i] as Vector3)) * float(sample.weights[i])
			n += (at.basis.inverse().transposed() * (sample.normals[i] as Vector3)) * float(sample.weights[i])
		var normal := (rig.global_basis.inverse().transposed() * n).normalized()
		var up := rig.global_basis.y.slide(normal).normalized()
		if up.is_zero_approx(): up = rig.global_basis.z.slide(normal).normalized()
		if not normal.is_zero_approx() and not up.is_zero_approx():
			marks[index].global_transform = Transform3D(Basis.looking_at(-normal, up), rig.to_global(p))
