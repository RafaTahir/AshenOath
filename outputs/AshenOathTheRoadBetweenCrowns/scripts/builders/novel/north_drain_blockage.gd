extends Node3D

const Held = preload("res://scripts/held_prop_geometry.gd")
const Joinery = preload("res://scripts/prop_craft_geometry.gd")

var rag: MeshInstance3D
var paste: Node3D
var chips: Array[MeshInstance3D] = []
var run: Node3D
var gutter: Node3D
var mouth: Vector3

func mount(paste_exit: Marker3D, outlet: Marker3D) -> void:
	mouth = to_local(paste_exit.global_position)
	var end := to_local(outlet.global_position)
	rag = _piece(self, "CaughtLinen", Held.cloth(), mouth, Joinery.material(Color("#786f59"), "cloth"))
	paste = Node3D.new()
	paste.name = "WetPlaster"
	add_child(paste)
	paste.position = mouth
	var lime := Joinery.material(Color("#b8ac94"), "stone")
	for i in 6:
		var pebble := SphereMesh.new()
		pebble.radius = 0.043 if i < 2 else 0.026
		pebble.height = pebble.radius * 0.72
		pebble.radial_segments = 6
		pebble.rings = 2
		var chip := _piece(paste, "Plaster", pebble, Vector3.ZERO, lime)
		chip.rotation.y = i * 1.17
		chip.scale.x = 1.28
		chips.append(chip)
	run = _ribbon("RunnelToCourtyard", mouth, end, 0.052)
	# Through the existing gap and along the main courtyard gutter, below its bars.
	gutter = _ribbon("UnderCourtyardGrate", end, end + Vector3(0, -0.008, 0.52), 0.066)
	draw(0.0)

func draw(fraction: float) -> void:
	var tug := smoothstep(0.10, 0.60, fraction)
	var spread := smoothstep(0.52, 0.89, fraction)
	rag.position = mouth + Vector3(0.011, 0.024, 0.012).lerp(Vector3(0.13, -mouth.y - 0.002, -0.23), tug)
	rag.position.y += sin(tug * PI) * 0.095
	rag.rotation = Vector3(deg_to_rad(lerpf(-61.0, -88.0, tug)), lerpf(-0.15, 0.56, spread), 0.14 * (1.0 - tug))
	rag.scale = Vector3(lerpf(0.68, 1.08, spread), lerpf(0.67, 1.02, spread), 1.0)
	for i in chips.size():
		var side := float(i % 3 - 1)
		var row := float(floori(float(i) / 3.0))
		var packed := Vector3(side * 0.051, 0.006, row * 0.048 - 0.021)
		var loose := Vector3(0.085 + side * 0.071, (0.001 if i < 2 else -0.005) - mouth.y, -0.13 - row * 0.09 + side * 0.019)
		var t := smoothstep(0.24 + 0.048 * i, 0.72 + 0.032 * i, fraction)
		chips[i].position = packed.lerp(loose, t) + Vector3.UP * sin(t * PI) * 0.037
	_flow(run, smoothstep(0.59, 0.92, fraction))
	_flow(gutter, smoothstep(0.90, 1.0, fraction))

func _ribbon(title: String, from: Vector3, to: Vector3, width: float) -> Node3D:
	var length := from.distance_to(to)
	var axis := (to - from).normalized()
	var across := Vector3.UP.cross(axis).normalized()
	var strip := Node3D.new()
	strip.name = title
	add_child(strip)
	strip.transform = Transform3D(Basis(across, axis.cross(across), axis), from + Vector3.UP * 0.001)
	var water := Joinery.material(Color("#586761")).duplicate() as StandardMaterial3D
	water.roughness = 0.17
	water.cull_mode = BaseMaterial3D.CULL_DISABLED
	_piece(strip, "Water", _strip(length, width), Vector3.ZERO, water)
	var gleam := Joinery.material(Color("#909b8c")).duplicate() as StandardMaterial3D
	gleam.roughness = 0.27
	for i in 3:
		var z := length * (0.10 + 0.30 * i)
		_piece(strip, "BrokenReflection", _strip(length * (0.18 - 0.026 * i), width * 0.075), Vector3(width * (0.16 - 0.12 * i), 0.001, z), gleam)
	return strip

static func _strip(length: float, width: float) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var left := PackedVector3Array()
	var right := PackedVector3Array()
	for i in 9:
		var t := i / 8.0
		var half := width * (0.37 + 0.09 * sin(2.43 * i) + 0.13 * sin(t * PI))
		var drift := width * 0.11 * sin(1.63 * i)
		left.append(Vector3(drift - half, 0.0, length * t))
		right.append(Vector3(drift + half, 0.0, length * t))
	for i in 8:
		for p: Vector3 in [left[i], right[i], left[i + 1], right[i], right[i + 1], left[i + 1]]:
			surface.set_normal(Vector3.UP)
			surface.add_vertex(p)
	return surface.commit()

static func _flow(strip: Node3D, amount: float) -> void:
	strip.visible = amount > 0.005
	strip.scale.z = maxf(0.005, amount)

static func _piece(parent: Node3D, title: String, mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = title
	node.mesh = mesh
	node.material_override = material
	parent.add_child(node, true)
	node.position = at
	return node
