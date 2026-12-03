extends Node3D

const BASE := "res://assets/narrative_props/greyfen/"
const SCENE := BASE + "the_passenger_keeps_his_pot.tscn"
@onready var load_group: Node3D = $ChairAndPassenger
@onready var passenger: MeshInstance3D = $ChairAndPassenger/Passenger
@onready var pot: MeshInstance3D = $ChairAndPassenger/Furniture/CookingPot
@onready var bearers: MeshInstance3D = $Bearers
var draw_index := -1
var eyes_index := -1
var lower_index := -1
var pot_rest: Vector3
var pot_drawn: Vector3

static func passage() -> Dictionary:
	for path: String in ["passenger_with_his_pot.res", "the_two_chair_bearers.res", "passengers_chair_and_pot.scn", "the_passenger_keeps_his_pot.tscn"]:
		if not ResourceLoader.exists(BASE + path): return {}
	return {"shots":[
		{"subject":"node:ChairInTheSquare", "framing":"wide", "target_height":0., "axis":Vector3(.08,0.,1.),
			"distance":2.55, "elevation_degrees":8., "include_player":false, "seconds":2.4,
			"caption":"The two travelers lower the chair together. Between them, the old man keeps both hands on his pot."},
		{"subject":"node:GuardedCookingPot", "framing":"insert", "target_height":0., "axis":Vector3(.30,0.,1.),
			"distance":.66, "elevation_degrees":25., "include_player":false, "seconds":2.9,
			"caption":"Kael counts a blanket, a change of linen and a small pot. The man in the chair draws the pot closer."},
		{"subject":"node:PassengerLooksUp", "framing":"reaction", "target_height":0., "axis":Vector3(.18,0.,1.),
			"distance":1.27, "include_player":false, "seconds":2.45,
			"caption":"“My wife’s,” he says. He looks up at Kael, one hand still covering the lid. Kael leaves it at that."}
	]}

static func stage(root: Node3D, shot: int, reduced: bool) -> void:
	if not ResourceLoader.exists(SCENE, "PackedScene"): return
	var packed := load(SCENE) as PackedScene
	var group := packed.instantiate() as Node3D
	root.add_child(group)
	group.call("show_action", shot, reduced)

func show_action(shot: int, reduced: bool) -> void:
	draw_index = passenger.find_blend_shape_by_name("DrawClose")
	eyes_index = passenger.find_blend_shape_by_name("LookUp")
	lower_index = bearers.find_blend_shape_by_name("SetDown")
	pot_rest = passenger.mesh.get_meta("pot_rest")
	pot_drawn = passenger.mesh.get_meta("pot_drawn")
	var side: Vector3 = passenger.mesh.get_meta("right_pad_rest")
	var lid: Vector3 = passenger.mesh.get_meta("left_pad_drawn")
	var face: Vector3 = passenger.mesh.get_meta("eyes_up")
	var left_eye: Vector3 = bearers.mesh.get_meta("left_eyes_down")
	var right_eye: Vector3 = bearers.mesh.get_meta("right_eyes_down")
	$ChairInTheSquare.position = left_eye.lerp(right_eye, .5).lerp(Vector3(0.,.37,.06), .48)
	$GuardedCookingPot.position = side.lerp(lid, .55).lerp(pot_drawn, .16)
	$PassengerLooksUp.position = face.lerp(lid, .32)
	if reduced:
		_lower(1.)
		_pose(1., 1.)
		return
	var motion := create_tween()
	_lower(0. if shot == 0 else 1.)
	if shot == 0:
		_pose(0., 0.)
		motion.tween_interval(.26)
		motion.tween_method(_lower, 0., 1., 1.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	elif shot == 1:
		_pose(0., 0.)
		motion.tween_interval(.28)
		motion.tween_method(_hug, 0., 1., 1.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		_pose(1., 0.)
		motion.tween_interval(.15)
		motion.tween_method(_look_up, 0., 1., .82).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _hug(t: float) -> void:
	_pose(t, 0.)

func _lower(t: float) -> void:
	# Their boots stay planted. The hands and the passenger travel the
	# same four centimeters until the chair's own feet take the load.
	load_group.position.y = lerpf(.040, 0., t)
	if lower_index >= 0: bearers.set_blend_shape_value(lower_index, t)

func _look_up(t: float) -> void:
	_pose(1., t)

func _pose(drawn: float, looking: float) -> void:
	if draw_index >= 0: passenger.set_blend_shape_value(draw_index, drawn*(1.-looking))
	if eyes_index >= 0: passenger.set_blend_shape_value(eyes_index, looking)
	pot.position = pot_rest.lerp(pot_drawn, drawn)
