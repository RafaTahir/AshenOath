extends MeshInstance3D

## The caller owns the exchange clock, the root's travel, and its visibility.
## This mesh contains one hen, including both eyes, feet and planted claws.
const TARGETS := [&"Judge", &"Reach", &"Peck", &"Snub", &"LeftStep", &"RightStep", &"LeftLifts", &"RightLifts", &"BalanceAtTheTurn", &"Swallow"]
var _eye := PackedVector3Array()
var _beak := PackedVector3Array()
var _grip := PackedVector3Array()
var _mouth := PackedVector3Array()
var crumb_grip := Vector3.ZERO
var mouth := Vector3.ZERO

func _notification(what: int) -> void:
	if what == NOTIFICATION_SCENE_INSTANTIATED: set_progress(0.0)

func _pose(weights: Array[float]) -> void:
	if mesh == null or mesh.get_blend_shape_count() < 8: return
	if _eye.is_empty():
		_eye = mesh.get_meta("eye")
		_beak = mesh.get_meta("beak")
		_grip = mesh.get_meta("crumb_grip", _beak)
		_mouth = mesh.get_meta("mouth", _beak)
	var eye := _eye[0]
	var beak := _beak[0]
	crumb_grip = _grip[0]
	mouth = _mouth[0]
	for i in mini(mesh.get_blend_shape_count(),TARGETS.size()):
		var amount:=weights[i] if i<weights.size() else 0.
		set_blend_shape_value(i, amount)
		eye += (_eye[i+1] - _eye[0]) * amount
		beak += (_beak[i+1] - _beak[0]) * amount
		crumb_grip += (_grip[i+1] - _grip[0]) * amount
		mouth += (_mouth[i+1] - _mouth[0]) * amount
	$HenEye.position = eye
	$Beak.position = beak

func set_progress(t: float, reduced := false, feeding := false) -> void:
	var p := clampf(t, 0.0, 1.0)
	if reduced:
		var lift := .55 if feeding else 0.
		_pose([0., 0., 0., 1.-lift, 0., 0., 0., 0., 0., lift])
		return
	# Look at the crumb with one eye; one short peck, then turn away and
	# bring the head back over the shoulders. Both feet stay on the ground.
	var judge := smoothstep(0.0, 0.19, p) * (1.0 - smoothstep(0.26, 0.39, p))
	var reach := smoothstep(0.26, 0.39, p) * (1.0 - smoothstep(0.39, 0.49, p))
	var peck := smoothstep(0.39, 0.49, p) * (1.0 - smoothstep(0.51, 0.64, p))
	var snub := smoothstep(0.64, 0.82, p)
	reach += smoothstep(0.51, 0.64, p) * (1.0 - snub)
	var swallow := smoothstep(.68,.83,p)*(1.-smoothstep(.89,.99,p)) if feeding else 0.
	_pose([judge, reach*(1.-swallow), peck, snub*(1.-swallow), 0., 0., 0., 0., 0., swallow])

func set_escape(distance_m: float, reduced := false, balance := 0.) -> void:
	if reduced:
		_pose([0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0])
		return
	# Over each 8 cm half-step the support foot travels from front to rear
	# relative to the translating body. Both claws are grounded at exchange.
	var cycle := fposmod(maxf(0.0, distance_m) / 0.16, 1.0)
	var travel := clampf(maxf(0.0, distance_m) / 0.035, 0.0, 1.0)
	var left := (1.0 - absf(cycle * 2.0 - 1.0)) * travel
	var right := (1.0 - absf(fposmod(cycle + 0.5, 1.0) * 2.0 - 1.0)) * travel
	var lifting := sin(TAU * cycle) * travel
	_pose([0.0, 0.0, 0.0, 0.0, left, right, maxf(0.0, lifting), maxf(0.0, -lifting), balance])
