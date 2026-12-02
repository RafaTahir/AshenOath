extends RefCounted

const ROOT_CROWN := Vector3(-0.04, 0.235, 0.035)
const MAIN_STALK := Vector3(0.055, 0, -0.025)
const LEAF_NODE_HEIGHT := 0.34
static var _meshes: Dictionary = {}
static var _surface: StandardMaterial3D

## Both shapes grow in local space around the pickup that is removed at harvest.
static func dress(area: Node3D, id: String) -> Vector3:
	if not _meshes.has(id):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		if id == "redroot":
			_redroot(tool)
		else:
			_bitterleaf(tool)
		tool.index()
		_meshes[id] = tool.commit()
	if _surface == null:
		_surface = StandardMaterial3D.new()
		_surface.vertex_color_use_as_albedo = true
		_surface.vertex_color_is_srgb = true
		_surface.cull_mode = BaseMaterial3D.CULL_DISABLED
		_surface.roughness = 0.94
	var plant := MeshInstance3D.new()
	plant.name = "RedrootRosette" if id == "redroot" else "BitterleafStems"
	plant.mesh = _meshes[id]
	plant.material_override = _surface
	area.add_child(plant)
	return ROOT_CROWN if id == "redroot" else MAIN_STALK + Vector3.UP * LEAF_NODE_HEIGHT

static func _redroot(tool: SurfaceTool) -> void:
	# Two shoulders emerge from the bank and fork below the crown.
	var root := Color("ad5540")
	var shoulder := ROOT_CROWN - Vector3(0.045, 0.08, 0.015)
	_stem(tool, shoulder + Vector3(-0.15, -0.18, 0.07), shoulder, 0.025, 0.119, root.darkened(0.09))
	_stem(tool, shoulder, ROOT_CROWN, 0.119, 0.063, root)
	var second := Vector3(0.13, 0.14, -0.065)
	_stem(tool, second + Vector3(0.12, -0.16, -0.06), second, 0.020, 0.084, root.darkened(0.16))
	_stem(tool, second, second + Vector3(-0.038, 0.055, 0.012), 0.084, 0.047, root.lightened(0.03))
	var greens := [Color("637047"), Color("747e4e"), Color("52603f")]
	for i in 7:
		var angle := float(i) * TAU / 7.0 + 0.32
		var length := 0.35 + 0.055 * float(i % 3)
		_leaf(tool, ROOT_CROWN, angle, length, 0.072, -0.11 + float(i % 2) * 0.047, 0.080, greens[i % 3])
	_leaf(tool, second + Vector3(-0.038, 0.055, 0.012), -0.82, 0.24, 0.052, 0.083, 0.041, greens[2])

static func _bitterleaf(tool: SurfaceTool) -> void:
	# Opposite leaves make three open pairs on each stalk. The change of plane
	# between pairs keeps the opposite-side silhouette readable from the path.
	var olive := Color("788454")
	var leaves := [Color("74925b"), Color("829c65"), Color("91a56d")]
	for stalk in 2:
		var size := 1.0 if stalk == 0 else 0.69
		var base := MAIN_STALK if stalk == 0 else Vector3(-0.19, 0, 0.13)
		var lean := Vector3(0.077, 0, -0.052) if stalk == 0 else Vector3(-0.12, 0, 0.036)
		var bend := base + Vector3.UP * LEAF_NODE_HEIGHT * size
		var top := base + (Vector3.UP * 0.75 + lean) * size
		_stem(tool, base, bend, 0.023 * size, 0.019 * size, olive.darkened(0.11))
		_stem(tool, bend, top, 0.019 * size, 0.008 * size, olive)
		for pair in 3:
			var height := (0.16 + 0.18 * float(pair)) * size
			var joint := base + Vector3.UP * height
			joint += lean * size * maxf(height - LEAF_NODE_HEIGHT * size, 0.0) / (0.41 * size)
			var angle := 0.28 + 1.47 * float(pair) + 0.65 * float(stalk)
			for side in 2:
				_leaf(tool, joint, angle + PI * float(side), (0.30 - 0.026 * pair) * size, (0.106 - 0.007 * pair) * size, (0.07 + 0.018 * pair) * size, 0.052 * size, leaves[pair])
		_leaf(tool, top, 0.9, 0.080 * size, 0.029 * size, 0.079 * size, 0.012 * size, leaves[2])
		_leaf(tool, top, PI + 0.9, 0.069 * size, 0.022 * size, 0.066 * size, 0.013 * size, leaves[2])

static func _leaf(tool: SurfaceTool, base: Vector3, angle: float, length: float, width: float, rise: float, arch: float, color: Color) -> void:
	var along := Vector3(cos(angle), 0, sin(angle))
	var across := Vector3(-along.z, 0, along.x) * width
	var tip := base + along * length + Vector3.UP * rise
	var belly := base.lerp(tip, 0.47) + Vector3.UP * arch
	var left := belly + across
	var right := belly - across
	var ridge := belly + Vector3.UP * width * 0.36
	_face(tool, base, left, ridge, color.darkened(0.10), Vector3.UP)
	_face(tool, left, tip, ridge, color.darkened(0.05), Vector3.UP)
	_face(tool, tip, right, ridge, color.lightened(0.045), Vector3.UP)
	_face(tool, right, base, ridge, color, Vector3.UP)

static func _stem(tool: SurfaceTool, base: Vector3, tip: Vector3, bottom: float, top: float, color: Color) -> void:
	var axis := (tip - base).normalized()
	var across := axis.cross(Vector3.FORWARD).normalized()
	var other := axis.cross(across)
	for i in 6:
		var start := TAU * float(i) / 6.0
		var end := TAU * float(i + 1) / 6.0
		var a := across * cos(start) + other * sin(start)
		var b := across * cos(end) + other * sin(end)
		var outward := a + b
		_face(tool, base + a * bottom, tip + a * top, tip + b * top, color, outward)
		_face(tool, base + a * bottom, tip + b * top, base + b * bottom, color, outward)
		_face(tool, tip, tip + b * top, tip + a * top, color, axis)

static func _face(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color, outward: Vector3) -> void:
	var normal := (c - a).cross(b - a).normalized()
	if normal.dot(outward) < 0.0:
		var swap := b
		b = c
		c = swap
		normal = -normal
	for point: Vector3 in [a, b, c]:
		tool.set_normal(normal)
		tool.set_color(color)
		tool.add_vertex(point)
