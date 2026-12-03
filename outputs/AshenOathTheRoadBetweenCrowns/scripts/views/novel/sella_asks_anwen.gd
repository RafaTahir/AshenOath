extends Node3D
## Sella's physical performance in the shrine. The card owns its text and input.

const LANDMARKS := [&"SellaEyes", &"SellaNearEye", &"SellaMouth", &"SellaCollar", &"SellaCrown"]

@onready var portrait: MeshInstance3D = $Sella
@onready var camera: Camera3D = $Shot
var _motion: Tween

func _ready() -> void:
	set_progress(0.0)

func begin(screen: SubViewport, reduced: bool) -> void:
	if _motion != null:
		_motion.kill()
	set_progress(0.0, reduced)
	frame()
	screen.render_target_update_mode = SubViewport.UPDATE_ONCE
	if reduced:
		return
	var move := func(t: float) -> void:
		set_progress(t)
		screen.render_target_update_mode = SubViewport.UPDATE_ONCE
	_motion = create_tween()
	_motion.tween_method(move, 0.0, 1.0, 2.9)

func set_progress(t: float, reduced: bool = false) -> void:
	var eyes := smoothstep(.13, .30, t)
	var head := smoothstep(.24, .55, t)
	var question := smoothstep(.59, .83, t) * (1.0 - .65 * smoothstep(.86, 1.0, t))
	if reduced:
		eyes = 1.0
		head = 1.0
		question = .35
	var a := eyes * (1.0 - head)
	var b := head * (1.0 - question)
	var c := head * question
	portrait.set_blend_shape_value(0, a)
	portrait.set_blend_shape_value(1, b)
	portrait.set_blend_shape_value(2, c)
	for mark: StringName in LANDMARKS:
		var path: PackedVector3Array = portrait.mesh.get_meta(mark)
		var point := path[0] + (path[1]-path[0])*a + (path[2]-path[0])*b + (path[3]-path[0])*c
		(get_node(NodePath(mark)) as Marker3D).position = point

func frame() -> void:
	var size := camera.get_viewport().get_visible_rect().size
	if minf(size.x, size.y) <= 0.0:
		return
	var crowns: PackedVector3Array = portrait.mesh.get_meta(&"SellaCrown")
	var eyes: PackedVector3Array = portrait.mesh.get_meta(&"SellaEyes")
	var collars: PackedVector3Array = portrait.mesh.get_meta(&"SellaCollar")
	# Fixed crop for the whole gesture, with a little air towards Anwen. On a
	# narrow screen let the shoulders crop before the eyes, chin or hair do.
	var focus := eyes[2].lerp(collars[2], .34) + Vector3(-.015, 0.0, 0.0)
	var axis := Vector3(.18, .065, 1.0).normalized()
	var right := Vector3.UP.cross(axis).normalized()
	var up := axis.cross(right).normalized()
	var tangent := tan(deg_to_rad(camera.fov * .5))
	var width := tangent * size.x / size.y
	var distance := .48
	var limits := PackedVector3Array()
	for i in crowns.size():
		limits.append(crowns[i] + Vector3.UP*.032)
		limits.append(collars[i] - Vector3.UP*.050)
		limits.append(eyes[i] - Vector3.RIGHT*.106)
		limits.append(eyes[i] + Vector3.RIGHT*.095)
	for pin in limits:
		var offset := pin-focus
		distance = maxf(distance, offset.dot(axis) + maxf(absf(offset.dot(right))/width, absf(offset.dot(up))/tangent))
	camera.look_at_from_position(to_global(focus + axis*distance), to_global(focus), global_basis.y.normalized())
