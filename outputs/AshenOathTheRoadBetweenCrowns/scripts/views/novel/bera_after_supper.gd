extends MeshInstance3D
## Board-local actor. The caller owns its clock and supplies the same progress
## to the three physical beans after posing Bera and her receiving palm.

const POSES := ["Poised", "MidSweep", "AtTheRim", "AcrossAtRook"]
const MARKS := [^"BeraBeanPalm", ^"BeraTableEyes", ^"BeraSweepingFingers"]
var _poses: Dictionary
var _markers: Array[Marker3D] = []


func _notification(what: int) -> void:
	if what == NOTIFICATION_SCENE_INSTANTIATED: set_collection(0.0)


func set_collection(progress: float) -> void:
	if _markers.is_empty():
		if mesh == null or not mesh.has_meta("collection_poses"): return
		_poses = mesh.get_meta("collection_poses")
		for path: NodePath in MARKS:
			var mark := get_node_or_null(path) as Marker3D
			if mark == null:
				_markers.clear()
				return
			_markers.append(mark)
	var t := clampf(progress, 0., 1.)
	var start := 0
	var weight := t/.32
	if t >= .64:
		start = 2
		# The right hand stays at the lip until the last bean is supported.
		weight = smoothstep(.72,1.,t)
	elif t >= .32:
		start = 1
		weight = (t-.32)/.32
	for i in 3:
		var value := (1.-weight if i+1==start else 0.) + (weight if i==start else 0.)
		set_blend_shape_value(i,value)
	var source: Dictionary = _poses[POSES[start]]
	var target: Dictionary = _poses[POSES[start+1]]
	for mark in _markers:
		var a: Transform3D = source[str(mark.name)]
		var b: Transform3D = target[str(mark.name)]
		mark.transform = a.interpolate_with(b,weight)
