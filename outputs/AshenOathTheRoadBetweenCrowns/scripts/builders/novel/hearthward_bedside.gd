extends RefCounted

const Props = preload("res://scripts/builders/novel/tabletop.gd")
const Utensils = preload("res://scripts/held_prop_geometry.gd")
const OAK := Color("#826547")
const CANVAS := Color("#bea981")
const PATCH := Color("#927d5d")
const TWINE := Color("#d5c6a5")

static func project(bed: Node3D, cloth: String) -> void:
	if not bed.has_node("CupShelf"): _cup_shelf(bed)
	for choice: String in ["roof", "privacy"]:
		var label := "BorrowedScreen" if choice == "roof" else "SailclothDivider"
		var divider := bed.get_node_or_null(label) as Node3D
		if divider == null and cloth == choice:
			divider = _group(bed, label, Vector3(-0.65, 0, -0.12))
			if choice == "roof": _screen(divider)
			else: _sailcloth(divider)
		if divider != null: divider.visible = cloth == choice

static func _cup_shelf(bed: Node3D) -> void:
	var shelf := _group(bed, "CupShelf", Vector3(0.41, 0, -0.43))
	Props.box(shelf, Vector3(-0.012, 0.38, 0), Vector3(0.245, 0.042, 0.235), OAK)
	Props.box(shelf, Vector3(-0.042, 0.325, 0), Vector3(0.18, 0.040, 0.062), OAK.darkened(0.13)).rotation.z = 0.46
	var cup := MeshInstance3D.new()
	cup.name = "BedsideCup"
	cup.mesh = Utensils.vessel(0.064, 0.046, 0.13)
	cup.position = Vector3(0.025, 0.466, 0.010)
	shelf.add_child(cup)
	var clay := StandardMaterial3D.new()
	clay.albedo_color = Color("#8b5d45")
	clay.roughness = 0.63
	cup.material_override = clay
	var handle := TorusMesh.new()
	handle.inner_radius = 0.029
	handle.outer_radius = 0.037
	handle.rings = 16
	handle.ring_segments = 6
	var ear := MeshInstance3D.new()
	ear.mesh = handle
	ear.material_override = clay
	cup.add_child(ear)
	ear.position = Vector3(0.064, 0.007, 0)
	ear.rotation.x = PI / 2
	ear.scale.x = 0.73
	_group(bed, "ShelterPillowCup", Vector3(0.22, 0.485, -0.415))

static func _screen(root: Node3D) -> void:
	for side: float in [-1.0, 1.0]:
		var leaf := _group(root, "FirstLeaf" if side < 0 else "SecondLeaf", Vector3.ZERO)
		leaf.rotation.y = side * 0.27
		for i in 4:
			Props.box(leaf, Vector3(0, 0.85, side * (0.09 + i * 0.124)), Vector3(0.030, 1.29, 0.126), OAK.lightened(0.028 * (i % 2)))
		for z: float in [0.020, 0.545]:
			Props.box(leaf, Vector3(0, 0.825, side * z), Vector3(0.054, 1.65, 0.047), OAK.darkened(0.12))
		for y: float in [0.17, 1.51]:
			Props.box(leaf, Vector3(0.010, y, side * 0.284), Vector3(0.058, 0.089, 0.492), OAK)
		for y: float in [0.44, 1.12]:
			Props.box(leaf, Vector3(0.035, y, side * 0.066), Vector3(0.012, 0.048, 0.128), Props.IRON)
	for y: float in [0.44, 1.12]:
		var pin := CylinderMesh.new()
		pin.top_radius = 0.014
		pin.bottom_radius = 0.014
		pin.height = 0.068
		pin.radial_segments = 8
		Props.part(root, pin, Vector3(0.042, y, 0), Props.IRON.lightened(0.23))
	_group(root, "BorrowedScreenHinge", Vector3(0.045, 0.95, 0.03))

static func _sailcloth(root: Node3D) -> void:
	for z: float in [-0.73, 0.73]:
		Props.box(root, Vector3(0, 0.82, z), Vector3(0.055, 1.64, 0.055), OAK)
		Props.box(root, Vector3(0, 0.039, z), Vector3(0.33, 0.078, 0.09), OAK)
	Props.box(root, Vector3(0, 1.628, 0), Vector3(0.05, 0.047, 1.52), OAK)
	_fabric(root, Vector2(0, 0), Vector2(1, 1), CANVAS, 0.0)
	_fabric(root, Vector2(0.39, 0.31), Vector2(0.68, 0.55), PATCH, 0.006)
	for i in 6:
		var u := lerpf(0.41, 0.66, i / 5.0)
		for v: float in [0.32, 0.54]:
			Props.box(root, _fold(u, v) + Vector3.RIGHT * 0.011, Vector3(0.010, 0.009, 0.032), TWINE)
	for u: float in [0.03, 0.32, 0.65, 0.97]:
		var top := _fold(u, 0)
		var tie := Vector3(0, 1.65, top.z)
		var loop := Props.box(root, (top + tie) * 0.5, Vector3(0.017, top.distance_to(tie) + 0.015, 0.024), TWINE)
		loop.quaternion = Quaternion(Vector3.UP, (tie - top).normalized())
	_group(root, "SailclothMend", _fold(0.53, 0.43) + Vector3.RIGHT * 0.012)

static func _fold(u: float, v: float) -> Vector3:
	var hang := sin(PI * u)
	var x := 0.039 * sin(18.0 * u + 0.45 * v) + 0.017 * sin(33.0 * u - v)
	var y := 1.575 - v * 1.39 - hang * 0.058 + 0.019 * v * sin(8.0 * u)
	return Vector3(x, y, lerpf(-0.704, 0.704, u))

static func _fabric(root: Node3D, start: Vector2, end: Vector2, tint: Color, lift: float) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = 0.98
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	surface.set_material(material)
	const WIDTH := 26
	const HEIGHT := 6
	for j in range(HEIGHT + 1):
		for i in range(WIDTH + 1):
			var u := lerpf(start.x, end.x, float(i) / WIDTH)
			var v := lerpf(start.y, end.y, float(j) / HEIGHT)
			var across := _fold(u + 0.001, v) - _fold(u - 0.001, v)
			var down := _fold(u, v + 0.001) - _fold(u, v - 0.001)
			surface.set_normal(across.cross(down).normalized())
			surface.add_vertex(_fold(u, v) + Vector3.RIGHT * lift)
	for j in HEIGHT:
		for i in WIDTH:
			var a := j * (WIDTH + 1) + i
			var b := a + WIDTH + 1
			for vertex: int in [a, b, a + 1, a + 1, b, b + 1]: surface.add_index(vertex)
	var cloth := MeshInstance3D.new()
	cloth.mesh = surface.commit()
	root.add_child(cloth)

static func _group(parent: Node3D, label: String, point: Vector3) -> Node3D:
	var node := Marker3D.new()
	node.name = label
	parent.add_child(node)
	node.position = point
	return node
