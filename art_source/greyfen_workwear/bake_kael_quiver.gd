extends SceneTree
## Bake Kael's fitted back quiver. The existing back socket uses metres,
## with the mouth at +0.30 and the toe at -0.30 in local Y.

const OUTPUT := "res://assets/characters/kael_field_quiver.res"
const SEGMENTS := 32
const HIDE := Color("#634332")
const RUBBED := Color("#956c4c")
const THROAT := Color("#3e3028")
const WOOL := Color("#616746")
const HEMP := Color("#b3a086")
const OATH_CORD := Color("#934f3d")
const BRASS := Color("#aa8d59")

var surface := SurfaceTool.new()

func _initialize() -> void:
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Outer case, rolled lip, leather lining and the closed interior toe.
	var outline := [
		Vector2(-0.302, 0.01), Vector2(-0.299, 0.69), Vector2(-0.288, 0.82),
		Vector2(-0.245, 0.85), Vector2(-0.15, 0.90), Vector2(-0.025, 0.97),
		Vector2(0.11, 1.00), Vector2(0.22, 1.01), Vector2(0.273, 1.035),
		Vector2(0.292, 1.07), Vector2(0.301, 1.055), Vector2(0.305, 0.998),
		Vector2(0.297, 0.958), Vector2(0.276, 0.955), Vector2(-0.265, 0.71),
		Vector2(-0.280, 0.01)]
	for ring in outline.size() - 1:
		var a: Vector2 = outline[ring]
		var b: Vector2 = outline[ring + 1]
		for i in SEGMENTS:
			var theta := TAU * i / SEGMENTS
			var next := TAU * (i + 1) / SEGMENTS
			var corners := PackedVector3Array([rim(a.x, theta, a.y), rim(a.x, next, a.y),
					rim(b.x, next, b.y), rim(b.x, theta, b.y)])
			var base := THROAT if ring >= 12 else HIDE
			if ring >= 8 and ring <= 11:
				base = RUBBED
			elif ring < 3:
				base = THROAT.lerp(RUBBED, 0.16)
			var tone := base.lerp(RUBBED, 0.07 + 0.06 * cos(theta * 3.0 - ring * 0.32))
			quad(corners, tone)

	# A rubbed toe and a broad woven binding break up the dark coat from behind.
	collar(-0.253, -0.220, 0.880, THROAT)
	collar(0.183, 0.235, 1.042, WOOL)
	collar(0.182, 0.190, 1.055, RUBBED)
	collar(0.229, 0.237, 1.055, RUBBED)
	# A single lapped seam follows the side, with alternating light and shadow under each stitch.
	for i in 14:
		var y := -0.191 + i * 0.026
		var r := body_radius(y) + 0.025
		lace(rim(y, 1.32, r), rim(y + 0.012, 1.49, r), 0.0021, HEMP.darkened(0.12 * (i % 3)))
	for i in 24:
		var a := TAU * i / 24.0
		lace(rim(0.204, a, 1.061), rim(0.217, a + 0.11, 1.061), 0.0017, HEMP)
	# A small russet cord returns through the strap keeper; both tails sag toward the case.
	var ring_center := rim(0.19, 0.56, 1.09)
	var axis := Vector3(-sin(0.56), 0, cos(0.56))
	var loop := PackedVector3Array()
	for i in 17:
		var a := TAU * i / 16.0
		loop.append(ring_center + axis * (0.012 * cos(a)) + Vector3.UP * (0.018 * sin(a)))
	cord(loop, 0.0029, BRASS)
	var tie := ring_center - 0.015 * Vector3.UP
	for side in [-1, 1]:
		var tail := PackedVector3Array([tie + axis * 0.003 * side,
			tie + axis * 0.007 * side + Vector3(0.005, -0.012, 0.002),
			tie + axis * 0.010 * side + Vector3(0.002, -0.031, 0.003),
			tie + axis * (0.007 * side) + Vector3(-0.001, -0.052 - 0.010 * side, 0)])
		cord(tail, 0.0034, OATH_CORD)
		lace(tail[2], tail[2].lerp(tail[3], 0.23), 0.0039, HEMP)
	var mat := StandardMaterial3D.new()
	mat.resource_name = "Oiled hide, faded wool and waxed thread"
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.89
	surface.set_material(mat)
	surface.index()
	surface.generate_normals()
	var mesh := surface.commit()
	mesh.resource_name = "Kael's field quiver"
	mesh.surface_set_name(0, "Leatherwork")
	quit(ResourceSaver.save(mesh, OUTPUT, ResourceSaver.FLAG_COMPRESS))

func body_radius(y: float) -> float:
	if y < -0.15:
		return lerpf(0.85, 0.90, inverse_lerp(-0.245, -0.15, y))
	if y < -0.025:
		return lerpf(0.90, 0.97, inverse_lerp(-0.15, -0.025, y))
	return lerpf(0.97, 1.01, clampf(inverse_lerp(-0.025, 0.22, y), 0, 1))

func rim(y: float, theta: float, radius: float) -> Vector3:
	var turn := smoothstep(-0.30, 0.30, y)
	var warp := 1.0 + 0.017 * sin(theta * 3.0 + y * 4.0) + 0.008 * cos(theta * 7.0)
	var width := lerpf(0.068, 0.082, turn)
	var depth := lerpf(0.059, 0.070, turn)
	var lip := smoothstep(0.23, 0.30, y) * (0.014 * cos(theta) + 0.005 * sin(2.0 * theta))
	return Vector3(cos(theta) * width * radius * warp + 0.006 * (1.0 - turn),
			y + lip, sin(theta) * depth * radius * warp)

func quad(corners: PackedVector3Array, tone: Color) -> void:
	for i in [0, 1, 2, 0, 2, 3]:
		surface.set_color(tone.srgb_to_linear())
		surface.add_vertex(corners[i])

func collar(low: float, high: float, radius: float, tone: Color) -> void:
	var profile := [Vector2(low, radius - 0.012), Vector2(low + 0.002, radius),
			Vector2(high - 0.002, radius), Vector2(high, radius - 0.012)]
	for row in profile.size() - 1:
		var a: Vector2 = profile[row]
		var b: Vector2 = profile[row + 1]
		for i in SEGMENTS:
			var theta := TAU * i / SEGMENTS
			var next := TAU * (i + 1) / SEGMENTS
			quad(PackedVector3Array([rim(a.x, theta, a.y), rim(a.x, next, a.y),
					rim(b.x, next, b.y), rim(b.x, theta, b.y)]), tone.darkened(0.09 if row == 0 else 0.0))

func lace(a: Vector3, b: Vector3, radius: float, tone: Color) -> void:
	cord(PackedVector3Array([a, b]), radius, tone)

func cord(path: PackedVector3Array, radius: float, tone: Color) -> void:
	var prior := PackedVector3Array()
	for i in path.size():
		var direction := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var u := direction.cross(Vector3.RIGHT).normalized()
		if u.length_squared() < 0.01:
			u = direction.cross(Vector3.FORWARD).normalized()
		var v := u.cross(direction)
		var ring := PackedVector3Array()
		for j in 6:
			var angle := TAU * j / 6
			ring.append(path[i] + (u * cos(angle) + v * sin(angle)) * radius)
		if i > 0:
			for j in 6:
				var k := (j + 1) % 6
				quad(PackedVector3Array([prior[j], prior[k], ring[k], ring[j]]), tone)
		prior = ring
