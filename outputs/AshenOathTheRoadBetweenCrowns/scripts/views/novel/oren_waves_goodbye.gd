extends Node3D

const BASE := "res://assets/narrative_props/prologue/"
const SCENE := BASE + "oren_leaves_home.tscn"
const CAPTION := "Oren waves to the window of their rented room. He always does. No one is home to wave back."
const CUFF_CAPTION := "Sella lifts the edge of Oren’s cuff. If the salt sells well, she can buy cloth. If it sells badly, she’ll turn the cuffs again."
const ROAD := "Ride on to Greyfen"
const TRAVEL := .64
const DURATION := 3.4
const EYES := preload("res://scripts/views/novel/orens_window_gaze.gdshader")

@onready var cart: Node3D = $Yard/Cart
@onready var window: Marker3D = $Yard/Window
@onready var boy: MeshInstance3D = $Oren
@onready var mother: MeshInstance3D = $Sella
@onready var camera: Camera3D = $Shot
var origin: Vector3
var wheel_radius: float
var looking_home := false
var lift := 0.0
var rock := 0.0
var screen: SubViewport
var motion: Tween
var reduced := false
var sleeve := false
var cuff_turn := 0.0
var irises: ShaderMaterial
var left_center := Vector3.ZERO
var right_center := Vector3.ZERO
var forward := Vector3.FORWARD
var greeting := 1.0

static func available() -> bool:
	return ResourceLoader.exists(BASE + "oren_waves_from_the_wagon.res", "ArrayMesh") and ResourceLoader.exists(BASE + "sella_on_the_tailboard.res", "ArrayMesh") and ResourceLoader.exists(BASE + "brams_departing_wagon.scn", "PackedScene") and ResourceLoader.exists(SCENE, "PackedScene")

func begin(view: SubViewport, reduced_motion: bool, audio: Node) -> void:
	screen = view
	reduced = reduced_motion
	boy.reparent(cart, false)
	var seat := cart.get_node("Seat") as Marker3D
	var edge := cart.get_node("BoardEdge") as Marker3D
	var slope := atan2(seat.position.y - edge.position.y, seat.position.z - edge.position.z)
	boy.basis = Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, slope)
	var seat_mark: Vector3 = boy.mesh.get_meta("seat")
	var board_mark: Vector3 = boy.mesh.get_meta("board_edge")
	boy.position = edge.position - boy.basis * board_mark
	boy.position.x = seat.position.x - (boy.basis * seat_mark).x
	mother.reparent(cart, false)
	mother.transform = boy.transform.translated_local(mother.mesh.get_meta("child_offset", Vector3(.420, 0., 0.)))
	wheel_radius = cart.get_meta("wheel_radius")

	# The midpoint of the greeting is the point where his gaze crosses the
	# window. Use the direction authored in his eyes and the original jamb.
	var gaze: Vector3 = boy.global_basis * Vector3(boy.mesh.get_meta("gaze"))
	var eyes := _mark("eyes")
	var depth := 2.9
	var sightline := gaze * (depth / absf(gaze.z))
	cart.global_position.x += window.global_position.x - sightline.x - eyes.x
	cart.global_position.z += window.global_position.z + depth - TRAVEL * .5 - eyes.z
	origin = cart.position
	_fit_eyes()
	if is_instance_valid(audio):
		$Axle.bus = audio.cue_bus_name
	if reduced_motion:
		looking_home = true
		_pose(.65, 1., 0.)
		return
	_tick(0.)
	motion = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	motion.tween_method(_tick, 0., 1., DURATION)
	motion.parallel().tween_callback($Axle.play).set_delay(.28)

func show_sleeve(show_detail: bool) -> void:
	if sleeve == show_detail: return
	sleeve = show_detail
	if motion != null: motion.kill()
	if not sleeve:
		mother.set_blend_shape_value(0, 0.)
		mother.set_blend_shape_value(1, 0.)
		looking_home = true
		greeting = 1.
		_pose(1., 1. if reduced else .22, 0.)
		return
	# The wagon holds its present position through the cut. The boy's raised
	# right hand and the left cuff under her thumb are independent.
	if reduced:
		_cuff_pose(1.)
		return
	_cuff_pose(0.)
	motion = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	motion.tween_method(_cuff_pose, 0., 1., 2.35)

func _cuff_pose(t: float) -> void:
	var reach := smoothstep(.05, .52, t)
	cuff_turn = smoothstep(.55, .88, t)
	mother.set_blend_shape_value(0, reach * (1. - cuff_turn))
	mother.set_blend_shape_value(1, reach * cuff_turn)
	reframe()
	screen.render_target_update_mode = SubViewport.UPDATE_ONCE

func _mark(key: StringName) -> Vector3:
	return boy.to_global(boy.mesh.get_meta(key))

func _fit_eyes() -> void:
	var mesh := boy.mesh as ArrayMesh
	if mesh == null or not mesh.has_meta("eye_left") or not mesh.has_meta("eye_right"): return
	var slot := mesh.surface_find_by_name("WarmEyes")
	if slot < 0: return
	var finish := boy.get_active_material(slot) as StandardMaterial3D
	if finish == null or finish.albedo_texture == null: return
	left_center = mesh.get_meta("eye_left")
	right_center = mesh.get_meta("eye_right")
	forward = Vector3(mesh.get_meta("gaze")).normalized()
	irises = ShaderMaterial.new()
	irises.shader = EYES
	irises.set_shader_parameter("left_center", left_center)
	irises.set_shader_parameter("right_center", right_center)
	irises.set_shader_parameter("brown_eyes", finish.albedo_texture)
	irises.set_shader_parameter("eye_tint", finish.albedo_color)
	irises.set_shader_parameter("eye_roughness", finish.roughness)
	boy.set_surface_override_material(slot, irises)

func _eye_turn(center: Vector3, at_window: Vector3, found: float) -> Basis:
	var toward := (at_window - center).normalized()
	var waiting := (forward - Vector3.UP * .16).normalized()
	var aim := waiting.slerp(toward, found).normalized()
	var angle := forward.angle_to(aim)
	# Keep the gaze beneath the sculpted lids even at the near end of travel.
	if angle > .27: aim = forward.slerp(aim, .27 / angle)
	return Basis(Quaternion(forward, aim))

func _tick(t: float) -> void:
	greeting = t
	var raised := smoothstep(.11, .38, t) * (1. - .78 * smoothstep(.78, 1., t))
	var wave := smoothstep(.36, .52, t) * (1. - smoothstep(.59, .76, t))
	looking_home = t >= .54
	_pose(smoothstep(0., 1., t), raised, wave)

func _pose(travel_fraction: float, raised: float, wrist_turn: float) -> void:
	lift = raised
	rock = wrist_turn
	var distance := TRAVEL * travel_fraction
	cart.position = origin + Vector3.BACK * distance
	for wheel: Node3D in [cart.get_node("LeftWheel"), cart.get_node("RightWheel")]:
		wheel.rotation.x = distance / wheel_radius
	boy.set_blend_shape_value(0, lift * (1. - rock))
	boy.set_blend_shape_value(1, lift * rock)
	if irises != null:
		var target := boy.to_local(window.global_position)
		var found := smoothstep(.05, .18, greeting)
		irises.set_shader_parameter("left_turn", _eye_turn(left_center, target, found))
		irises.set_shader_parameter("right_turn", _eye_turn(right_center, target, found))
	reframe()
	screen.render_target_update_mode = SubViewport.UPDATE_ONCE

func reframe() -> void:
	if not is_instance_valid(screen): return
	if sleeve:
		var cuff: Vector3 = mother.mesh.get_meta("cuff_on_child")
		var edge: Vector3 = mother.mesh.get_meta("cuff_turned_on_child")
		var contact := boy.to_global(cuff.lerp(edge, cuff_turn))
		var thumb := mother.to_global(mother.mesh.get_meta("thumb_turn"))
		var index := mother.to_global(mother.mesh.get_meta("index_turn"))
		var across := boy.global_basis.x.normalized()
		var toward := (boy.global_basis * Vector3(-.39, .66, .74)).normalized()
		_frame_points(contact, toward, [thumb, index, contact - across * .085, contact + across * .083], .24, .018)
		return
	var eyes := _mark("eyes")
	var palm := _mark("palm_rest").lerp(_mark("palm_up").lerp(_mark("palm_wave"), rock), lift)
	if not looking_home:
		# Start at the face. Widen as the palm comes up into frame, then
		# match the ordinary greeting camera exactly before the window cut.
		var widen := smoothstep(.10, .33, greeting)
		var head := eyes - Vector3.UP * .026
		var opening_focus := head.lerp(eyes.lerp(palm, .32) - Vector3.UP * .095, widen)
		var face_axis := Vector3(boy.mesh.get_meta("gaze"))
		var toward := (boy.global_basis * (face_axis + Vector3(.10, .075, 0.))).normalized()
		toward = toward.slerp(Vector3(.28, .11, -.94).normalized(), widen)
		var jaw := eyes - Vector3.UP * .105
		var landmarks: Array[Vector3] = [eyes + Vector3.UP * lerpf(.095, .13, widen),
			jaw.lerp(palm, widen), eyes.lerp(_mark("palm_up") + Vector3.UP * .13, widen),
			jaw.lerp(_mark("seat") + Vector3.UP * .20, widen)]
		_frame_points(opening_focus, toward, landmarks, lerpf(.47, .82, widen), lerpf(.028, .085, widen))
		return
	var opening := window.global_position
	var both: Array[Vector3] = [eyes + Vector3.UP * .13, palm,
		opening + Vector3(-.57, .44, .09), opening + Vector3(.49, -.47, .14)]
	_frame_points(eyes.lerp(opening, .48), Vector3(.82, .20, .64).normalized(), both)

func _frame_points(focus: Vector3, direction: Vector3, points: Array[Vector3], minimum := .82, margin := .085) -> void:
	var size := screen.get_visible_rect().size
	if size.x < 1. or size.y < 1.: return
	var aspect := size.x / size.y
	camera.keep_aspect = Camera3D.KEEP_WIDTH if aspect < 1. else Camera3D.KEEP_HEIGHT
	var span := tan(deg_to_rad(camera.fov * .5))
	var wide := span * maxf(aspect, 1.)
	var tall := span / minf(aspect, 1.)
	var right := Vector3.UP.cross(direction).normalized()
	var up := direction.cross(right)
	var distance := minimum
	for point in points:
		var offset := point - focus
		var horiz := (absf(offset.dot(right)) + margin) / wide
		var vert := (absf(offset.dot(up)) + margin * .765) / tall
		distance = maxf(distance, offset.dot(direction) + maxf(horiz, vert))
	camera.look_at_from_position(focus + direction * distance, focus, Vector3.UP)
