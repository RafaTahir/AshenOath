extends RefCounted

## The basket stands to the west of the cart's nearest wheel. Leave its
## center clear and show the warm brick at the far end under the folded linen.
const Props = preload("res://scripts/builders/novel/tabletop.gd")
const REED := Color("#917451")
const LINEN := Color("#b9aa8d")
const EARTH := Color("#544739")

static func stage(root: Node3D) -> void:
	var focus := Marker3D.new()
	focus.name = "BasketByTheRut"
	root.add_child(focus)
	focus.position = Vector3(0, 0.085, 0)
	var basket := Node3D.new()
	basket.name = "WickerBasket"
	root.add_child(basket)
	basket.position = Vector3(-0.18, 0.012, 0)
	basket.rotation.y = -0.12
	var base := CylinderMesh.new()
	base.top_radius = 0.285
	base.bottom_radius = 0.274
	base.height = 0.025
	var floor_disc := Props.part(basket, base, Vector3(0, 0.017, 0), REED.darkened(0.28))
	floor_disc.scale.x = 1.34
	for row in 6:
		var hoop := TorusMesh.new()
		var radius := 0.272 + row * 0.004
		hoop.inner_radius = radius
		hoop.outer_radius = radius + (0.017 if row == 5 else 0.011)
		hoop.rings = 32
		hoop.ring_segments = 5
		var rim := Props.part(basket, hoop, Vector3(0, 0.033 + row * 0.018, 0), REED.lightened(0.03 * (row % 3)))
		rim.scale = Vector3(1.34, 0.83, 0.84)
	floor_disc.scale.z = 0.84
	for stake in 18:
		var angle := TAU * stake / 18.0
		var point := Vector3(0.38 * cos(angle), 0.075, 0.24 * sin(angle))
		var upright := Props.box(basket, point, Vector3(0.011, 0.099, 0.009), REED.darkened(0.18))
		upright.rotation.y = -angle
	var brick := preload("res://scripts/views/novel/bracken_brick_parcel.gd").place(basket)
	brick.position = Vector3(0.17, 0.032, 0.046)
	brick.rotation.y = -0.08
	_blanket(basket)
	_wheel_rut(root, 0.52)
	_wheel_rut(root, 1.78)

static func _cloth_point(u: float, v: float) -> Vector3:
	var x := lerpf(-0.30, 0.223, u)
	var z := lerpf(-0.15, 0.15, v)
	# The raised far fold follows the brick. Its visible corner faces Kael;
	# the rest of the blanket settles flat, leaving room beside the warmth.
	var over_brick := smoothstep(0.018, 0.083, x)
	var fold := 0.004 * sin(9.0 * v + 2.0 * u) + 0.002 * sin(15.0 * u - 3.0 * v)
	return Vector3(x - 0.04 * smoothstep(0.48, 1.0, v) * over_brick, 0.040 + 0.065 * over_brick + fold, z)

static func _blanket(basket: Node3D) -> void:
	var cloth := SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	for col in 12:
		for row in 8:
			var a := _cloth_point(col / 12.0, row / 8.0)
			var b := _cloth_point((col + 1) / 12.0, row / 8.0)
			var c := _cloth_point((col + 1) / 12.0, (row + 1) / 8.0)
			var d := _cloth_point(col / 12.0, (row + 1) / 8.0)
			for vertex: Vector3 in [a,b,c,a,c,d]: cloth.add_vertex(vertex)
	cloth.generate_normals()
	var woven := Props.part(basket, cloth.commit(), Vector3.ZERO, LINEN)
	woven.name = "LinenOverWarmBrick"

static func _wheel_rut(root: Node3D, x: float) -> void:
	# An uninterrupted shallow tread and its pushed-up bank make the gap
	# beside the basket visible in the same frame as the exposed brick.
	var track := Node3D.new()
	root.add_child(track)
	track.position.x = x
	track.rotation.y = 0.075
	Props.box(track, Vector3(0, 0.005, 0), Vector3(0.068, 0.010, 2.65), EARTH)
	Props.box(track, Vector3(0.046, 0.012, 0), Vector3(0.023, 0.024, 2.65), EARTH.lightened(0.12))
