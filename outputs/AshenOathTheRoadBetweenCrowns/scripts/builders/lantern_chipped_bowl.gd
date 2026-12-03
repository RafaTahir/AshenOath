extends RefCounted
## The rejected vessel stays outside the three actual meal places. The broken
## edge is cut through the lip and exposes the fired clay beneath its slip.
const NAME := &"BowlSetAside"
const REST := Vector3(.605, .84, -.214)
const RADIUS := .104
const HEIGHT := .091
const CHIP := 2.34
const STEPS := 88
const PROFILE := [Vector2(.0, .002), Vector2(.046, .0), Vector2(.052, .0),
	Vector2(.054, .008), Vector2(.064, .016), Vector2(.078, .031),
	Vector2(.093, .058), Vector2(.101, .078), Vector2(RADIUS, .088),
	Vector2(.1033, HEIGHT), Vector2(.099, .091), Vector2(.096, .087),
	Vector2(.088, .060), Vector2(.071, .034), Vector2(.048, .019), Vector2(.0, .016)]
static var _pot: ArrayMesh

static func project(table: Node3D, laid: bool) -> void:
	var piece := table.get_node_or_null(NodePath(String(NAME))) as MeshInstance3D
	if piece == null and laid:
		piece = MeshInstance3D.new()
		piece.name = NAME
		if _pot == null: _pot = _throw_bowl()
		piece.mesh = _pot
		piece.transform = resting()
		table.add_child(piece)
	if piece != null: piece.visible = laid

static func resting() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, PI), REST + Vector3.UP * HEIGHT)

static func rim(angle: float) -> Vector3:
	return _point(9, angle)

static func _loss(angle: float) -> float:
	# A thumb-wide flake is missing, with the taller spur on its clockwise side.
	var arc := angle_difference(CHIP, angle)
	return maxf(0., 1. - absf(arc) / (.108 if arc > 0. else .249))

static func _point(row: int, angle: float) -> Vector3:
	var section: Vector2 = PROFILE[row]
	var fracture := _loss(angle) * smoothstep(.060, .087, section.y)
	var radius := section.x * (1. + .009 * sin(3. * angle + .37) + .005 * cos(5. * angle)) - .0032 * fracture
	return Vector3(cos(angle) * radius, section.y - .018 * fracture, sin(angle) * radius)

static func _throw_bowl() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var slip := StandardMaterial3D.new()
	slip.vertex_color_use_as_albedo = true
	slip.vertex_color_is_srgb = true
	slip.roughness = .87
	st.set_material(slip)
	for row in PROFILE.size() - 1:
		for i in STEPS:
			var a := TAU * i / STEPS
			var b := TAU * (i + 1) / STEPS
			var u := _point(row, a)
			var v := _point(row, b)
			var w := _point(row + 1, b)
			var x := _point(row + 1, a)
			var clay := Color("#856849") if row < 9 else Color("#967b5f")
			if row in [8, 9, 10] and _loss((a + b) * .5) > .04: clay = Color("#c69973")
			var tone := .032 * sin(i * .79 + row * .41) + .015 * sin(i * 2.77 + row)
			var pigment := clay.lightened(maxf(0., tone)).darkened(maxf(0., -tone))
			_face(st, u, v, w, pigment)
			_face(st, u, w, x, pigment)
	st.index()
	var mesh := st.commit()
	mesh.resource_name = "Lantern Reach · chipped earthenware"
	return mesh

static func _face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var face := (c - a).cross(b - a)
	if face.length_squared() < 1e-16: return
	var n := face.normalized()
	for point: Vector3 in [a, b, c]:
		st.set_color(color)
		st.set_normal(n)
		st.add_vertex(point)
