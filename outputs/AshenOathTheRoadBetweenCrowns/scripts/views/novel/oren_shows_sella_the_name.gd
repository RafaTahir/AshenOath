extends Node

const CAPTION := "A little black paint is still caught under Oren’s thumbnail. He lifts it clear. Beneath the crow’s belly Sella can read all four letters. AVEL."

var hand: MeshInstance3D
var token: Node3D
var lens: Camera3D
var screen: SubViewport
var last_letter := -1
var lifted_thumb := -1
var basin_view: Transform3D
var original_aspect := Camera3D.KEEP_HEIGHT
var close_view := false
var reduced := false
var movement: Tween

static func install(setting: Node3D, crow: Node3D, display: SubViewport, still: bool):
	var figure := setting.get_node_or_null("OrensPaintStainedHand") as MeshInstance3D
	var camera := setting.get_node_or_null("Shot") as Camera3D
	if figure == null or figure.mesh == null or camera == null or crow == null: return null
	var covered := figure.find_blend_shape_by_name("LastLetter")
	var lifted := figure.find_blend_shape_by_name("ThumbLift")
	if covered < 0 or lifted < 0 or not figure.mesh.has_meta("clean_rim"): return null
	var detail := new()
	detail.hand = figure
	detail.token = crow
	detail.lens = camera
	detail.screen = display
	detail.last_letter = covered
	detail.lifted_thumb = lifted
	detail.basin_view = camera.transform
	detail.original_aspect = camera.keep_aspect
	detail.reduced = still
	setting.add_child(detail)
	detail.reveal()
	return detail

func prefer_still(still: bool) -> void:
	if reduced == still: return
	reduced = still
	if reduced:
		if movement != null: movement.kill()
		_pose(1.)

func turn() -> void:
	close_view = not close_view
	reframe()
	if close_view:
		reveal()
	else:
		if movement != null: movement.kill()
		_pose(1.)

func reveal() -> void:
	if movement != null: movement.kill()
	if reduced:
		_pose(1.)
		return
	_pose(0.)
	movement = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	movement.tween_method(_pose, 0., 1., 2.15)

func _pose(phase: float) -> void:
	var lift := smoothstep(.19, .55, phase)
	var aside := smoothstep(.55, .87, phase)
	hand.set_blend_shape_value(last_letter, 1. - lift)
	hand.set_blend_shape_value(lifted_thumb, lift * (1. - aside))
	screen.render_target_update_mode = SubViewport.UPDATE_ONCE

func reframe() -> void:
	if not close_view:
		lens.transform = basin_view
		lens.keep_aspect = original_aspect
		return
	var size := screen.get_visible_rect().size
	if size.x < 1. or size.y < 1.: return
	# Frame the pale scratches on the token and the paint in the actual nail.
	# Coordinates for the lettering follow the UVs of the original brass face.
	var start := token.to_global(Vector3(-.009, -.0142, .002))
	var finish := token.to_global(Vector3(.0092, -.0174, .002))
	var rim := hand.to_global(hand.mesh.get_meta("clean_rim"))
	var lift := hand.to_global(hand.mesh.get_meta("ThumbLift"))
	var near_letter := hand.to_global(hand.mesh.get_meta("LastLetter"))
	var focus := start.lerp(rim,.50)
	var eye := Vector3(-.26,.85,.49).normalized()
	var across := Vector3.UP.cross(eye).normalized()
	var up := eye.cross(across)
	var aspect := size.x / size.y
	lens.keep_aspect = Camera3D.KEEP_WIDTH if aspect < 1. else Camera3D.KEEP_HEIGHT
	var span := tan(deg_to_rad(lens.fov * .5))
	var distance := .081
	for mark: Vector3 in [start, finish, rim, lift, near_letter]:
		var offset := mark - focus
		var width := (absf(offset.dot(across)) + .006) / (span * maxf(1.,aspect))
		var height := (absf(offset.dot(up)) + .006) / (span / minf(1.,aspect))
		distance = maxf(distance, offset.dot(eye) + maxf(width,height))
	lens.look_at_from_position(focus + eye * distance,focus,Vector3.UP)
	screen.render_target_update_mode = SubViewport.UPDATE_ONCE
