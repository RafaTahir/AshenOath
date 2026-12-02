extends RefCounted

enum Motion { ADJUST, SWITCH, FREE_ORBIT }
const CYCLE_ACTIONS := [&"target_next", &"target_previous"]
const FLICK := 0.78
const NEUTRAL := 0.25

var horizontal := Motion.ADJUST
var vertical := Motion.ADJUST
var _latched_axes: Dictionary[int, float] = {}

func _init(router: Node) -> void:
	router.transient_input_reset.connect(_reset)

func _reset(_reason: String) -> void:
	horizontal = Motion.ADJUST
	vertical = Motion.ADJUST
	_latched_axes.clear()

func observe(event: InputEventJoypadMotion) -> bool:
	var displacement := absf(event.axis_value)
	var direction := signf(event.axis_value)
	var horizontal_look := event.is_action(&"camera_left", true) or event.is_action(&"camera_right", true)
	var vertical_look := event.is_action(&"camera_up", true) or event.is_action(&"camera_down", true)
	var controls_look := horizontal_look or vertical_look
	var target_pressed := event.is_action_pressed(&"target_next", false, true) or event.is_action_pressed(&"target_previous", false, true)
	var latched_direction := float(_latched_axes.get(event.axis, 0.0))
	var released := displacement <= NEUTRAL if controls_look else not target_pressed
	if released or direction != latched_direction:
		_latched_axes.erase(event.axis)
	var mode := Motion.ADJUST
	if displacement >= FLICK:
		mode = Motion.SWITCH if target_pressed else Motion.FREE_ORBIT
	if event.is_action(&"camera_left") or event.is_action(&"camera_right"):
		horizontal = mode if horizontal_look else Motion.ADJUST
	if event.is_action(&"camera_up") or event.is_action(&"camera_down"):
		vertical = mode if vertical_look else Motion.ADJUST
	if not target_pressed or (controls_look and mode != Motion.SWITCH) or _latched_axes.has(event.axis):
		return false
	_latched_axes[event.axis] = direction
	return true
