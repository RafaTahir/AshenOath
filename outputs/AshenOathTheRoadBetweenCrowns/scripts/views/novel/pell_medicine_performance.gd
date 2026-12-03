extends RefCounted
## An optional performance on an existing kitchen pallet. The director owns
## the clock; reframing, pausing and reduced-motion stills all use the same pose.

const IDS := ["MedicineReady","SmellMedicine","AtTheSmell","RimAtLip","DrinkHalf","FromHerLip","LowerMedicine","TomasLook"]
const TIMES := [0.,.18,.29,.41,.53,.62,.70,.79]
const LIVE := &"pell_medicine_owner"

var _pallet: Node3D
var _girl: MeshInstance3D
var _cup: MeshInstance3D
var _dose: MeshInstance3D
var _marks := {}
var _poses: Dictionary
var _shapes := PackedInt32Array()
var _levels := PackedInt32Array()
var _bill := -1
var _prior_bill := 0.
var _prior_shapes := PackedFloat32Array()
var _prior_levels := PackedFloat32Array()


static func take(pallet: Node3D):
	if not is_instance_valid(pallet): return null
	var previous: WeakRef = pallet.get_meta(LIVE, null) if pallet.has_meta(LIVE) else null
	if previous != null and previous.get_ref() != null: return null
	var play := new()
	if not play._prepare(pallet): return null
	pallet.set_meta(LIVE, weakref(play))
	pallet.tree_exiting.connect(play.release,CONNECT_ONE_SHOT)
	play.set_progress(0.)
	return play


func _prepare(pallet: Node3D) -> bool:
	_girl = pallet.get_node_or_null(^"Pell") as MeshInstance3D
	_cup = pallet.get_node_or_null(^"MedicineCup") as MeshInstance3D
	_dose = pallet.get_node_or_null(^"MedicineCup/MedicineInCup") as MeshInstance3D
	if _girl == null or _cup == null or _dose == null or _girl.mesh == null or _dose.mesh == null: return false
	if not _girl.mesh.has_meta("medicine_poses"): return false
	_poses = _girl.mesh.get_meta("medicine_poses")
	_bill = _girl.find_blend_shape_by_name("KeepTheBill")
	if _bill < 0: return false
	_prior_bill = _girl.get_blend_shape_value(_bill)
	for i in IDS.size():
		var key: String = IDS[i]
		var index := _girl.find_blend_shape_by_name(key)
		if index < 0 or not _poses.has(key): return false
		_shapes.append(index)
		_prior_shapes.append(_girl.get_blend_shape_value(index))
		if i == 0: continue
		var fill := _dose.find_blend_shape_by_name(key)
		if fill < 0: return false
		_levels.append(fill)
		_prior_levels.append(_dose.get_blend_shape_value(fill))
	for key: String in _poses[IDS[0]]:
		if key == "Cup": continue
		var mark := pallet.get_node_or_null(NodePath(key)) as Marker3D
		if mark == null: return false
		_marks[key] = mark
	_pallet = pallet
	return true


func set_progress(progress: float) -> void:
	if not is_instance_valid(_pallet) or not is_instance_valid(_girl): return
	var t := clampf(progress,0.,1.)
	var before := 0
	while before < IDS.size()-2 and t >= float(TIMES[before+1]): before+=1
	var start := float(TIMES[before])
	# A brief held sip precedes the swallow. At the end, let her father sit
	# with that look for the final fifth of the shot.
	if IDS[before] == "DrinkHalf": start += .024
	var blend := smoothstep(start,float(TIMES[before+1]),t)
	_girl.set_blend_shape_value(_bill,0.)
	for i in IDS.size():
		var value := (1.-blend if i==before else 0.)+(blend if i==before+1 else 0.)
		_girl.set_blend_shape_value(_shapes[i],value)
		if i > 0: _dose.set_blend_shape_value(_levels[i-1],value)
	var left: Dictionary = _poses[IDS[before]]
	var right: Dictionary = _poses[IDS[before+1]]
	for key: String in _marks:
		var left_mark: Transform3D = left[key]
		var right_mark: Transform3D = right[key]
		_marks[key].transform = left_mark.interpolate_with(right_mark,blend)
	var a: Transform3D = left.Cup
	var b: Transform3D = right.Cup
	var cup_pose := a.interpolate_with(b,blend)
	# Interpolate at the drinking rim. Its actual edge remains on the lower
	# lip while her wrist tips the cup, including the in-between frames.
	var near_rim := a.affine_inverse() * (left.PellMedicineRim as Transform3D).origin
	cup_pose.origin = (_marks.PellMedicineRim as Marker3D).position-cup_pose.basis*near_rim
	_cup.transform = cup_pose
	_cup.visible = true


func release() -> void:
	if not is_instance_valid(_pallet): return
	if is_instance_valid(_cup): _cup.visible = false
	if is_instance_valid(_girl):
		_girl.set_blend_shape_value(_bill,_prior_bill)
		for i in _shapes.size(): _girl.set_blend_shape_value(_shapes[i],_prior_shapes[i])
	if is_instance_valid(_dose):
		for i in _levels.size(): _dose.set_blend_shape_value(_levels[i],_prior_levels[i])
	if _pallet.tree_exiting.is_connected(release): _pallet.tree_exiting.disconnect(release)
	_pallet.remove_meta(LIVE)
	_pallet = null
