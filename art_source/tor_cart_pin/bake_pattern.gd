extends SceneTree

## The spent linchpin Tor keeps beside the other tools on his rack.
const TARGET := "res://assets/narrative_props/greyfen/tor_bent_linchpin.res"
const EYE := Vector3(.003, .023, 0)
const NICK := Vector3(.008, -.088, .008)
const IRON := Color("#67645b")
const SCALE := Color("#434941")
const RUBBED := Color("#9b9788")
const RING_STEPS := 36
const CROSS_STEPS := 8

var faces := SurfaceTool.new()

func _initialize() -> void:
	faces.begin(Mesh.PRIMITIVE_TRIANGLES)
	_eye()
	_shank()
	faces.generate_normals()
	faces.index()
	var mesh := faces.commit()
	var material := StandardMaterial3D.new()
	material.resource_name = "Worn forged cart iron"
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = .63
	material.metallic = .55
	mesh.surface_set_material(0, material)
	mesh.set_meta("eye", EYE)
	mesh.set_meta("nick", NICK)
	var result := ResourceSaver.save(mesh, TARGET, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Baked Tor's bent linchpin: ", error_string(result))
	quit(result)

func _triangle(a: Vector3, b: Vector3, c: Vector3, outward: Vector3, tint: Color) -> void:
	faces.set_smooth_group(-1)
	faces.set_color(tint)
	faces.add_vertex(a)
	if (c - a).cross(b - a).dot(outward) >= 0.0:
		faces.add_vertex(b)
		faces.add_vertex(c)
	else:
		faces.add_vertex(c)
		faces.add_vertex(b)

func _eye_section(angle: float, phi: float) -> Vector3:
	var radial := Vector3(cos(angle), sin(angle), 0)
	var radius := .0167 + .00065 * cos(3 * angle + .6)
	var stock := .0042 + .0005 * sin(2 * angle - .3)
	return EYE + Vector3(radial.x * radius, radial.y * radius * 1.04, .0008 * sin(angle)) + radial * stock * cos(phi) + Vector3.BACK * .0045 * sin(phi)

func _eye() -> void:
	for i in RING_STEPS:
		var angle := TAU * i / RING_STEPS
		var next_angle := TAU * (i + 1) / RING_STEPS
		for j in CROSS_STEPS:
			var phi := TAU * j / CROSS_STEPS
			var next_phi := TAU * (j + 1) / CROSS_STEPS
			var a := _eye_section(angle, phi)
			var b := _eye_section(next_angle, phi)
			var c := _eye_section(next_angle, next_phi)
			var d := _eye_section(angle, next_phi)
			var mid := (angle + next_angle) * .5
			var outward := Vector3(cos(mid) * cos((phi + next_phi) * .5), sin(mid) * cos((phi + next_phi) * .5), sin((phi + next_phi) * .5))
			# The inside of the eye polishes where it hangs on the peg.
			var peg_wear := smoothstep(.60, .97, sin(mid)) * smoothstep(.1, .85, -cos((phi + next_phi) * .5))
			var tint := IRON.lerp(SCALE, .20 + .14 * sin(7 * angle + j)).lerp(RUBBED, peg_wear * .88)
			_triangle(a, b, c, outward, tint)
			_triangle(a, c, d, outward, tint)

func _shank() -> void:
	# Include two fine sections at the fault. The front face folds into the
	# actual bar; its silhouette on the far side is continuous.
	var levels := [
		Vector3(.003, .011, .0051), Vector3(.002, .003, .0080),
		Vector3(.0005, -.022, .0083), Vector3(.003, -.053, .0081),
		Vector3(.005, -.077, .0078), Vector3(.0073, -.0864, .0077),
		Vector3(.008, -.0881, .0077), Vector3(.009, -.0897, .0076),
		Vector3(.012, -.099, .0075), Vector3(.022, -.124, .0065),
		Vector3(.034, -.147, .0044), Vector3(.0355, -.150, .0035)]
	var perimeter := [Vector2(-.72, 1), Vector2(.72, 1), Vector2(1, .65),
		Vector2(1, -.65), Vector2(.72, -1), Vector2(-.72, -1), Vector2(-1, -.65), Vector2(-1, .65)]
	var previous := PackedVector3Array()
	for i in levels.size():
		var level: Vector3 = levels[i]
		var points := PackedVector3Array()
		for edge: Vector2 in perimeter:
			var z := edge.y * level.z
			var y := level.y
			if i in [5, 6, 7] and edge.y > 0:
				y += edge.x * .0019
				if i == 6: z -= .0028 * maxf(0, edge.y)
			points.append(Vector3(level.x + edge.x * level.z, y, z + .0014 * smoothstep(.08, .13, -level.y)))
		for j in points.size():
			var k := (j + 1) % points.size()
			var side: Vector2 = (perimeter[j] as Vector2) + (perimeter[k] as Vector2)
			var outward := Vector3(side.x, 0, side.y)
			if previous.is_empty() or i == levels.size() - 1:
				var cap_face := Vector3.UP if previous.is_empty() else Vector3.DOWN
				_triangle(Vector3(level.x, level.y, .001 if i > 0 else 0.), points[j], points[k], cap_face, SCALE)
			if previous.is_empty(): continue
			var tint := IRON.lerp(SCALE, .21 + .13 * cos(j * 2 + i * 1.8))
			if side.y > 1.:
				if i == 6: tint = RUBBED.darkened(.075)
				if i == 7: tint = SCALE.darkened(.52)
			if i >= 10: tint = tint.lerp(RUBBED, .24)
			_triangle(previous[j], previous[k], points[k], outward, tint)
			_triangle(previous[j], points[k], points[j], outward, tint)
		previous = points
