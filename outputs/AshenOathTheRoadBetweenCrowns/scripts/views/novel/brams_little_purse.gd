extends MeshInstance3D

## Origin rests on the tabletop. Local +Z is the low lip facing the viewer.
## The four loose originals stay in the same purse from the cart to Greyfen.
const PIECES := [^"BroadCoin", ^"ClippedCoin", ^"LittleCoin", ^"HornButton"]
const CLOSED := [Vector3(-.011,.0017,-.004), Vector3(.010,.0017,-.003),
	Vector3(-.006,.0029,.006), Vector3(.007,.0032,.006)]
const OPEN := [Vector3(-.019,.00225,-.009), Vector3(.009,.00195,-.011),
	Vector3(-.007,.00185,.013), Vector3(.017,.00245,.013)]
const ROLL := [0.57, -0.24, 0.81, -0.43]

func _notification(what: int) -> void:
	if what == NOTIFICATION_SCENE_INSTANTIATED: set_open(0.0)

func set_open(t: float) -> void:
	if mesh == null: return
	var progress := clampf(t, 0.0, 1.0)
	# The slip loop comes loose first. Its mouth then rolls outward onto
	# the table before the counters become visible on the softer inside.
	var loose := smoothstep(0.0, 0.47, progress)
	var flat := smoothstep(0.47, 1.0, progress)
	set_blend_shape_value(0, loose * (1.0-flat))
	set_blend_shape_value(1, flat)
	var center := Vector3.ZERO
	for i in PIECES.size():
		var item := get_node(PIECES[i]) as MeshInstance3D
		var fraction := smoothstep(.34+float(i)*.035, .92+float(i)*.022, progress)
		item.position = CLOSED[i].lerp(OPEN[i], fraction)
		item.rotation.y = float(ROLL[i]) * lerpf(0.49,1.0,fraction)
		center += item.position
	$ThreeCoinsAndButton.position = center*.25 + Vector3.UP*.0018
	$Mouth.position = Vector3(.000,.065,-.002).lerp(Vector3(.000,.046,-.001),loose).lerp(Vector3(0,.007,.003),flat)
