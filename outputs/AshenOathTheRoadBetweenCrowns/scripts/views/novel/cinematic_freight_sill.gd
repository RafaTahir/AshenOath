extends RefCounted

const Props = preload("res://scripts/builders/novel/tabletop.gd")
const TIMBER := Color("#79593f")
const WET := Color("#493c34")
const HEMP := Color("#ac9164")
const GLAZE := Color("#557669")
const LINEN := Color("#d5c4a3")
const STEEL := Color("#788282")
const DECK := 0.66
static var _cube := BoxMesh.new()
static var _round: CylinderMesh
static var _shoulder: CylinderMesh
static var _bit: ArrayMesh

static func dress(root: Node3D, saved: String, shot_index: int, reduced: bool) -> void:
	if saved not in ["medicine", "tools"] or shot_index not in [0, 1]: return
	if _round == null:
		_round = _cylinder(0.5)
		_shoulder = _cylinder(0.30)
	var lost_side := 1.0 if saved == "medicine" else -1.0
	var moving := shot_index == 0 and not reduced
	_group(root, "YieldingSill", Vector3(0, DECK, 0))
	var lip := _landing(root, lost_side)
	var kept := _chest(root, saved)
	var seated := Vector3(-lost_side * 0.42, DECK, -0.075)
	kept.position = seated
	_group(kept, "SafeCargo", Vector3(0, 0.17, -0.005))
	if not moving:
		lip.rotation.z = -lost_side * 0.21
		return
	var other := _chest(root, "tools" if saved == "medicine" else "medicine")
	other.position = Vector3(lost_side * 0.51, DECK, 0.045)
	var fall_angle := -lost_side * 0.79

	# Both chests are visible before the overhanging board rolls. The kept
	# chest rocks back onto its runners while the loose one clears the edge.
	kept.position += Vector3(-lost_side * 0.065, 0.017, 0.065)
	kept.rotation.z = -lost_side * 0.047
	var settle := root.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_BOUND)
	settle.tween_interval(0.23)
	settle.tween_property(kept, "position", seated, 0.47).set_trans(Tween.TRANS_SINE)
	settle.parallel().tween_property(kept, "rotation:z", 0.0, 0.50).set_trans(Tween.TRANS_SINE)
	var slip := root.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_BOUND)
	slip.tween_interval(0.34)
	slip.tween_property(lip, "rotation:z", -lost_side * 0.21, 0.55).set_trans(Tween.TRANS_SINE)
	slip.parallel().tween_property(other, "position", Vector3(lost_side * 0.99, DECK - 0.045, 0.045), 0.71).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	slip.parallel().tween_property(other, "rotation:z", -lost_side * 0.18, 0.71)
	slip.tween_property(other, "position", Vector3(lost_side * 1.39, -0.43, 0.085), 0.51).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	slip.parallel().tween_property(other, "rotation:z", fall_angle, 0.51)
	slip.tween_callback(other.hide)

static func _landing(root: Node3D, side: float) -> Node3D:
	for z: float in [-0.33, 0.31]:
		for x: float in [-0.59, 0.59]:
			_board(root, Vector3(x, 0.25, z), Vector3(0.115, 0.50, 0.12), WET)
		_board(root, Vector3(0, 0.48, z), Vector3(1.70, 0.18, 0.12), TIMBER)
	# The short timber pivots where its inner end rests on the crossbeam.
	for row in 4:
		_board(root, Vector3(-side * 0.145, DECK - 0.049, -0.306 + row * 0.205), Vector3(1.52, 0.098, 0.198), TIMBER.lightened(0.032 * (row % 2)))
	var lip := _group(root, "LooseTimber", Vector3(side * 0.615, DECK - 0.049, 0))
	_board(lip, Vector3(side * 0.145, 0, 0), Vector3(0.29, 0.098, 0.81), TIMBER.lightened(0.09))
	var belay := Vector3(side * 0.41, DECK + 0.045, -0.32)
	_shape(root, _round, belay, Vector3(0.057, 0.09, 0.057), WET)
	for turn in 2:
		_shape(root, _round, belay + Vector3.UP * (0.022 * turn), Vector3(0.083, 0.016, 0.083), HEMP)
	var edge := Vector3(side * 0.29, 0.075, -0.23)
	_rod(root, belay + Vector3.UP * 0.015, Vector3(side * 0.615, DECK + 0.021, -0.225), 0.018, HEMP)
	_rod(lip, Vector3(0, 0.070, -0.225), edge, 0.018, HEMP)
	_rod(lip, edge, Vector3(side * 0.31, -0.13, -0.24), 0.018, HEMP)
	_rod(lip, Vector3(side * 0.31, -0.13, -0.24), Vector3(side * 0.44, -0.12, -0.22), 0.017, HEMP)
	# A narrow strip of millrace below the open end receives the loose chest.
	_board(root, Vector3(side * 1.41, 0.11, 0), Vector3(1.02, 0.04, 0.89), Color("#425d5d"))
	for z: float in [-0.47, 0.47]:
		_board(root, Vector3(side * 1.41, 0.12, z), Vector3(1.02, 0.18, 0.055), WET)
	return lip

static func _chest(root: Node3D, cargo: String) -> Node3D:
	var chest := _group(root, "MedicineChest" if cargo == "medicine" else "ToolChest", Vector3.ZERO)
	var wood := Color("#ae8760") if cargo == "medicine" else Color("#755141")
	_board(chest, Vector3(0, 0.026, 0), Vector3(0.65, 0.052, 0.40), wood.darkened(0.20))
	for z: float in [-0.19, 0.19]:
		_board(chest, Vector3(0, 0.095, z), Vector3(0.65, 0.094, 0.024), wood)
	for x: float in [-0.31, 0.31]:
		_board(chest, Vector3(x, 0.111, 0), Vector3(0.03, 0.12, 0.36), wood)
		for z: float in [-0.205, 0.205]:
			_board(chest, Vector3(x, 0.090, z), Vector3(0.053, 0.124, 0.012), Props.IRON)
	if cargo == "medicine": _medicine(chest)
	else: _tools(chest)
	return chest

static func _medicine(chest: Node3D) -> void:
	_board(chest, Vector3(0, 0.065, 0), Vector3(0.57, 0.031, 0.34), LINEN.darkened(0.19))
	for i in 3:
		var jar := _group(chest, "WrappedJar%d" % i, Vector3((i - 1) * 0.18, 0.080, -0.038 if i == 1 else 0.025))
		jar.rotation.y = (i - 1) * 0.22
		_shape(jar, _round, Vector3(0, 0.067, 0), Vector3(0.136, 0.134, 0.136), GLAZE)
		_shape(jar, _shoulder, Vector3(0, 0.148, 0), Vector3(0.136, 0.029, 0.136), GLAZE)
		_shape(jar, _round, Vector3(0, 0.173, 0), Vector3(0.084, 0.025, 0.084), GLAZE.lightened(0.12))
		_shape(jar, _round, Vector3(0, 0.191, 0), Vector3(0.063, 0.021, 0.063), TIMBER)
		_shape(jar, _round, Vector3(0, 0.057, 0), Vector3(0.143, 0.101, 0.143), LINEN)
		var hem := _shape(jar, _round, Vector3(0, 0.094, 0), Vector3(0.148, 0.024, 0.148), LINEN.lightened(0.11))
		hem.rotation.z = 0.095
		_shape(jar, _round, Vector3(0, 0.068, 0), Vector3(0.149, 0.012, 0.149), HEMP.darkened(0.22))

static func _tools(chest: Node3D) -> void:
	# A wooden bench plane: iron sole, blade held by a wedge, toe and tote.
	var plane := _group(chest, "BenchPlane", Vector3(-0.035, 0.057, -0.072))
	plane.rotation.y = -0.06
	_board(plane, Vector3(0, 0.006, 0), Vector3(0.44, 0.012, 0.105), STEEL)
	_board(plane, Vector3(0, 0.038, 0), Vector3(0.44, 0.059, 0.102), Color("#b18857"))
	_board(plane, Vector3(0.016, 0.104, 0), Vector3(0.014, 0.115, 0.082), STEEL).rotation.z = -0.56
	_board(plane, Vector3(-0.005, 0.087, 0), Vector3(0.017, 0.072, 0.063), TIMBER).rotation.z = -0.56
	_shape(plane, _shoulder, Vector3(-0.149, 0.091, 0), Vector3(0.050, 0.050, 0.050), TIMBER)
	_rod(plane, Vector3(0.096, 0.064, 0), Vector3(0.127, 0.155, 0), 0.037, TIMBER)
	_rod(plane, Vector3(0.127, 0.155, 0), Vector3(0.166, 0.142, 0), 0.037, TIMBER)
	_rod(plane, Vector3(0.166, 0.142, 0), Vector3(0.187, 0.065, 0), 0.037, TIMBER)
	var auger := _group(chest, "HandAuger", Vector3(0.030, 0.095, 0.084))
	auger.rotation.y = -0.09
	_rod(auger, Vector3(-0.18, 0, -0.073), Vector3(-0.18, 0, 0.073), 0.035, Color("#ba915f"))
	var shank := _rod(auger, Vector3(-0.18, 0, 0), Vector3(0.223, 0, 0), 0.014, STEEL)
	if _bit == null: _bit = _auger_bit()
	var flight := MeshInstance3D.new()
	flight.mesh = _bit
	flight.material_override = shank.material_override
	auger.add_child(flight)

static func _auger_bit() -> ArrayMesh:
	# Four edges give the twisted iron a visible edge from either side.
	var strip := SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 25:
		var t := i / 24.0
		var radius := lerpf(0.019, 0.003, smoothstep(0.79, 1.0, t))
		var angle := t * TAU * 2.15
		var rim := Vector3(0, cos(angle), sin(angle)) * radius
		var edge := Vector3(0, -sin(angle), cos(angle)) * 0.002
		var center := Vector3(0.064 + t * 0.158, 0, 0)
		for offset: Vector3 in [rim + edge, -rim + edge, -rim - edge, rim - edge]:
			strip.add_vertex(center + offset)
		if i == 0: continue
		for face in 4:
			var here := 4 * i + face
			var next := 4 * i + (face + 1) % 4
			for index: int in [here - 4, here, next, here - 4, next, next - 4]:
				strip.add_index(index)
	strip.generate_normals()
	return strip.commit()

static func _group(parent: Node3D, label: String, point: Vector3) -> Node3D:
	var node := Marker3D.new()
	node.name = label
	parent.add_child(node)
	node.position = point
	return node

static func _cylinder(top: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 16
	mesh.rings = 0
	mesh.height = 1.0
	mesh.bottom_radius = 0.5
	mesh.top_radius = top
	return mesh

static func _board(parent: Node3D, point: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	return _shape(parent, _cube, point, size, tint)

static func _shape(parent: Node3D, mesh: PrimitiveMesh, point: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	var part := Props.part(parent, mesh, point, tint)
	part.scale = size
	return part

static func _rod(parent: Node3D, start: Vector3, end: Vector3, width: float, tint: Color) -> MeshInstance3D:
	var delta := end - start
	var rod := Props.part(parent, _round, (start + end) * 0.5, tint)
	rod.quaternion = Quaternion(Vector3.UP, delta.normalized())
	rod.scale = Vector3(width, delta.length(), width)
	return rod
