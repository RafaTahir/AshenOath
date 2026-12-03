extends MeshInstance3D

@export var burial_poses: ArrayMesh
const TIMES := [0., .62, 1.17, 1.78, 2.20, 2.88]
# His fingers reach the peak before the cap leaves his head. At chest
# height it hangs in one hand until his other hand finds the soft crown.
const SHAPES := [-1, 0, 1, 2, 2, 3]

func place_in_shot(perform: bool) -> Marker3D:
	var focus := Marker3D.new()
	focus.name = "TheCartersCap"
	add_child(focus)
	if burial_poses == null:
		focus.position = Vector3(0., 1.29, .14)
		return focus
	var start: Vector3 = burial_poses.get_meta("ClearBrow")
	var end: Vector3 = burial_poses.get_meta("Clutch")
	focus.position = start.lerp(end, .47)
	if not perform: return focus
	var original := mesh as ArrayMesh
	if original == null: return focus
	var finishes: Array[Material] = []
	for slot in burial_poses.get_surface_count():
		var source := original.surface_find_by_name(burial_poses.surface_get_name(slot))
		if source < 0: return focus
		finishes.append(get_active_material(source))
	mesh = burial_poses
	for slot in finishes.size(): set_surface_override_material(slot, finishes[slot])
	for i in get_blend_shape_count(): set_blend_shape_value(i, 0.)
	custom_aabb = burial_poses.custom_aabb
	var motion := create_tween()
	motion.tween_interval(.12)
	for i in range(1, TIMES.size()):
		var previous: int = SHAPES[i-1]
		var next: int = SHAPES[i]
		var duration: float = TIMES[i] - TIMES[i-1]
		if previous == next:
			motion.tween_interval(duration)
		else:
			motion.tween_method(_between.bind(previous, next), 0., 1., duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return focus

func _between(t: float, previous: int, next: int) -> void:
	if previous >= 0: set_blend_shape_value(previous, 1. - t)
	set_blend_shape_value(next, t)
