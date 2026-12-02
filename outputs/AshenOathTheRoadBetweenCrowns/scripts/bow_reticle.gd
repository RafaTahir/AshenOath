extends Control

const INK := Color(0.075, 0.06, 0.05, 0.92)
const TICKS := [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]

var hud: CanvasLayer
var point := Vector2.ZERO
var draw_fraction := 0.0
var blocked := false
var empty := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _process(_delta: float) -> void:
	var owner: Node = hud._game_owner if is_instance_valid(hud) else null
	var player: Node3D = owner.get("player") if is_instance_valid(owner) else null
	visible = is_instance_valid(player) and not get_tree().paused and not hud._gameplay_surface_blocked() and ((player.is_bow_pose_active() and player.bow_aiming) or player.field_tool_aiming)
	if not visible:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		hide()
		return
	var field_tool: bool = player.field_tool_aiming
	var solution: Dictionary = player.field_tool_aim() if field_tool else player.bow_aim_solution
	var target: Vector3 = solution.get("point", camera.global_position - camera.global_basis.z * 10.0)
	if camera.is_position_behind(target):
		hide()
		return
	blocked = bool(solution.get("blocked", false))
	empty = not owner.inventory.can_consume(owner.inventory.quick_item("throw_bomb")) if field_tool else not bool(solution.get("ammo", false))
	draw_fraction = 0.0 if field_tool else clampf(float(solution.get("draw", 0.0)), 0.0, 1.0)
	point = camera.unproject_position(target) if blocked or bool(solution.get("obstructed", false)) else get_viewport_rect().size * 0.5
	queue_redraw()

func _draw() -> void:
	if not visible:
		return
	var contrast: bool = hud.high_contrast
	var width := 2.2 if contrast else 1.5
	var colour := Color.WHITE if contrast else Color(0.95, 0.89, 0.73)
	if blocked:
		colour = Color(1.0, 0.68, 0.52) if contrast else Color(1.0, 0.40, 0.27)
	elif empty or draw_fraction >= 0.99:
		colour = Color(1.0, 0.89, 0.55) if contrast else Color(1.0, 0.78, 0.36)
	var radius := lerpf(14.0, 5.0, draw_fraction)
	for direction: Vector2 in TICKS:
		_stroke(point + direction * radius, point + direction * (radius + 4.0), colour, width)
	if blocked:
		_stroke(point + Vector2(-4, -4), point + Vector2(4, 4), colour, width)
		_stroke(point + Vector2(-4, 4), point + Vector2(4, -4), colour, width)
	elif empty:
		_stroke(point + Vector2.LEFT * 3.0, point + Vector2.RIGHT * 3.0, colour, width)
	else:
		draw_circle(point, 2.5, INK, true, -1.0, true)
		draw_circle(point, 1.4, colour, true, -1.0, true)
	if draw_fraction > 0.0:
		var start := -PI * 0.5
		var end := start + TAU * draw_fraction
		draw_arc(point, 22.0, start, end, 40, INK, width + 2.5, true)
		draw_arc(point, 22.0, start, end, 40, colour, width, true)

func _stroke(from: Vector2, to: Vector2, colour: Color, width: float) -> void:
	draw_line(from, to, INK, width + 2.5, true)
	draw_line(from, to, colour, width, true)
