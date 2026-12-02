extends RefCounted

const Wood = preload("res://scripts/prop_craft_geometry.gd")
const AXE := "res://assets_external/environment/props/Axe_Bronze.obj"

static func dress(stand: Node3D) -> void:
	var oak := Wood.material(Color("#66503b"))
	for row in 3:
		_part(stand, Wood.box(Vector3(1.64, 0.06, 0.316)), Vector3(0, 0.70, (row - 1) * 0.32), oak)
	for x: float in [-0.68, 0.68]:
		for z: float in [-0.32, 0.32]:
			_part(stand, Wood.box(Vector3(0.08, 0.67, 0.09)), Vector3(x, 0.335, z), oak)
	var effects := Node3D.new()
	effects.name = "Effects"
	effects.position.y = 0.73
	stand.add_child(effects)

	var axe := load(AXE) as Mesh if ResourceLoader.exists(AXE) else null
	for i in 2:
		var tool := Node3D.new()
		tool.name = "WorkAxe%d" % (i + 1)
		tool.position = Vector3(-0.60 + 0.23 * i, 0, -0.005 + 0.025 * i)
		tool.rotation.y = -0.08 + 0.13 * i
		effects.add_child(tool)
		if axe != null:
			var model := _part(tool, axe, Vector3.ZERO)
			model.rotation.x = PI / 2
			model.scale = Vector3.ONE * 0.83
			var bounds := model.transform * axe.get_aabb()
			model.position.y -= bounds.position.y
		else:
			var haft := Wood.box(Vector3(0.045, 0.035, 0.66))
			_part(tool, haft, Vector3(0.0, 0.018, 0.02), oak)
			var head := PrismMesh.new()
			head.size = Vector3(0.17, 0.09, 0.034)
			var wedge := _part(tool, head, Vector3(0.044, 0.020, -0.23), Wood.material(Color("#696961"), "iron"))
			wedge.rotation.x = PI / 2

	var finishes := [Color("#aa8151"), Color("#9a9589"), Color("#796750")]
	for i in 3:
		var loop := TorusMesh.new()
		loop.inner_radius = 0.033 + 0.002 * i
		loop.outer_radius = loop.inner_radius + (0.006 if i == 1 else 0.008)
		loop.rings = 24
		loop.ring_segments = 6
		var band := _part(effects, loop, Vector3(-0.095 + 0.112 * i, 0.0045, 0.040 + 0.042 * i), Wood.material(finishes[i], "iron"))
		band.name = "Bracelet%d" % (i + 1)
		band.scale.z = 0.88
	var shoe := Node3D.new()
	shoe.name = "SmallShoe"
	shoe.position = Vector3(0.295, 0.0, 0.254)
	shoe.rotation.y = -0.30
	effects.add_child(shoe)
	_small_shoe(shoe)

	var book := Node3D.new()
	book.name = "InventoryLedger"
	book.position = Vector3(0.39, 0.0, -0.22)
	book.rotation.y = 0.08
	effects.add_child(book)
	_part(book, Wood.box(Vector3(0.45, 0.022, 0.29)), Vector3(0, 0.011, 0), Wood.material(Color("#554338")))
	var paper := Wood.material(Color("#c6baa1"), "cloth")
	for side: int in [-1, 1]:
		var leaf := _part(book, Wood.box(Vector3(0.203, 0.014, 0.265)), Vector3(side * 0.104, 0.030, 0), paper)
		leaf.rotation.z = side * 0.045

static func _small_shoe(parent: Node3D) -> void:
	# The leather turns in at the ankle. The dark insole can be seen through the opening.
	var hide := Wood.material(Color("#75513b"), "cloth")
	var inner := Wood.material(Color("#392f29"), "cloth")
	var sole := CylinderMesh.new()
	sole.top_radius = 1.0
	sole.bottom_radius = 0.95
	sole.height = 0.012
	sole.radial_segments = 18
	var bottom := _part(parent, sole, Vector3(0, 0.006, 0), inner)
	bottom.scale = Vector3(0.043, 1.0, 0.096)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 20:
		var a := TAU * float(i) / 20.0
		var b := TAU * float(i + 1) / 20.0
		for level in 3:
			var lo := _shoe_point(a, level)
			var next_lo := _shoe_point(b, level)
			var hi := _shoe_point(a, level + 1)
			var next_hi := _shoe_point(b, level + 1)
			for point: Vector3 in [hi, lo, next_lo, hi, next_lo, next_hi]:
				surface.add_vertex(point)
	surface.generate_normals()
	surface.index()
	_part(parent, surface.commit(), Vector3.ZERO, hide)

static func _shoe_point(angle: float, level: int) -> Vector3:
	var x := cos(angle)
	var z := sin(angle)
	match level:
		0: return Vector3(0.042 * x, 0.010, 0.095 * z)
		1: return Vector3(0.042 * x, 0.040 - maxf(z, 0.0) * 0.014, 0.088 * z - 0.002)
		2: return Vector3(0.028 * x, 0.062 + maxf(-z, 0.0) * 0.008, 0.039 * z - 0.035)
	return Vector3(0.025 * x, 0.055, 0.035 * z - 0.035)

static func _part(parent: Node3D, mesh: Mesh, pos: Vector3, material: Material = null) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	node.material_override = material
	parent.add_child(node)
	return node
