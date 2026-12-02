extends SceneTree

## Fit Bera's tied square to the actual rescue-passenger donor in native bind
## space, then store it in Head-local coordinates for the sampled ferry pose.
const DONOR := "villager_female_human|res://assets_external/design_pack_v1/humans/C05_Widow_Elna.glb"
const OUT := "res://assets/characters/bera_pale_headcloth.res"
const ORIGIN := Vector3(0, 1.666, -0.013)
const SECTORS := 80
const KNOT_ANGLE := -2.56
const LINEN := Color("#d1c8b2")
const WASHED := Color("#dad3c0")
const TURNED := Color("#b5aa91")
const PANELS := [0.0, 0.045, 0.098, 0.16, 0.225, 0.30, 0.38, 0.46, 0.55, 0.64, 0.73, 0.82, 0.89, 0.95]
const HEM := [0.0, 0.012, 0.032, 0.060, 0.084, 0.102]

var scalp := PackedVector3Array()
var drape := PackedVector3Array()
var to_head: Transform3D
var surface := SurfaceTool.new()
var positions := PackedVector3Array()
var missing_support := false

func _initialize() -> void:
	var cast: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var donor: Node3D = load(str(cast[DONOR].path)).instantiate()
	var native := donor.find_child("C05_MotionFittedAssembly", true, false) as MeshInstance3D
	var rig := native.get_node(native.skeleton) as Skeleton3D
	var head := rig.find_bone("Head")
	var bind := -1
	for i in native.skin.get_bind_count():
		if native.skin.get_bind_name(i) == &"Head" or (head >= 0 and native.skin.get_bind_bone(i) == head):
			bind = i
			break
	if bind < 0:
		push_error("Bera's ferry donor needs a native Head binding for the headcloth.")
		donor.free()
		quit(1)
		return
	to_head = native.skin.get_bind_pose(bind)
	for i in native.mesh.get_surface_count():
		_collect(native.mesh.surface_get_arrays(i), i)
	donor.free()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_crown()
	_turned_hem()
	_tie()
	if missing_support:
		push_error("The cut cloth lost its supporting scalp or groom.")
		quit(1)
		return
	surface.generate_normals()
	surface.set_material(_linen())
	var cloth := surface.commit()
	cloth.resource_name = "Bera — washed headcloth tied beside the nape"
	var result := ResourceSaver.save(cloth, OUT, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if result != OK:
		push_error(error_string(result))
	quit(result)


func _collect(arrays: Array, number: int) -> void:
	var p: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var ix: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in range(0, ix.size(), 3):
		var a := ix[i]
		var b := ix[i + 1]
		var c := ix[i + 2]
		var lo := minf(p[a].y, minf(p[b].y, p[c].y))
		var hi := maxf(p[a].y, maxf(p[b].y, p[c].y))
		var knot_clearance := lo < 1.67 and hi > 1.48
		var hair := number == 1 and int(uv[a].x * 4) == 1 and uv[a].y < 0.5
		var crown_support := (number == 0 or hair) and hi > 1.586
		if crown_support:
			scalp.append_array(PackedVector3Array([p[a], p[b], p[c]]))
		if knot_clearance:
			drape.append_array(PackedVector3Array([p[a], p[b], p[c]]))


func _radius(origin: Vector3, direction: Vector3, shell: PackedVector3Array) -> float:
	var outside := origin + direction * 0.37
	var furthest := 0.0
	for i in range(0, shell.size(), 3):
		var point: Variant = Geometry3D.segment_intersects_triangle(outside, origin, shell[i], shell[i + 1], shell[i + 2])
		if point is Vector3:
			furthest = maxf(furthest, direction.dot(point - origin))
	return furthest


func _edge_angle(a: float) -> float:
	# The edge clears the brow, covers the crown, then turns under the low
	# coil at the back. It sits slightly lower on the side carrying the knot.
	return -0.48 + 0.875 * smoothstep(-0.89, 0.94, cos(a)) + 0.030 * sin(a)


func _folds(a: float, level: float) -> float:
	# Radial folds converge on the knot. Keep the front broad enough to read
	# in flat daylight and leave the middle of the crown rounded.
	var ridges := 0.0
	for cut in [Vector3(-2.54, 0.95, 0.0056), Vector3(-2.10, 1.40, 0.0045),
			Vector3(2.90, -0.82, 0.0044), Vector3(2.10, -0.63, 0.0038),
			Vector3(-1.25, 0.58, 0.0023), Vector3(1.12, -0.71, 0.0026)]:
		var delta := wrapf(a - cut.x - cut.y * level, -PI, PI)
		ridges += cut.z * exp(-pow(delta / (0.09 + 0.09 * level), 2))
	return ridges * (0.65 + 0.35 * sin(PI * level)) * (1.0 - smoothstep(0.62, 1.0, level))


func _crown_point(a: float, level: float, extra: float = 0.0) -> Vector3:
	var slope := lerpf(_edge_angle(a), PI * 0.5, level)
	var direction := Vector3(sin(a) * cos(slope), sin(slope), cos(a) * cos(slope)).normalized()
	var radius := _radius(ORIGIN, direction, scalp)
	if radius <= 0.0:
		# The donor groom and crown contain open UV seams. Bridge only from
		# nearby native fragments, as cloth would over a narrow parting.
		var tangent := Vector3(cos(a), 0, -sin(a))
		var rise := direction.cross(tangent).normalized()
		for gap: float in [0.018, 0.045, 0.09]:
			var samples := PackedFloat32Array()
			for shift: Vector3 in [tangent, -tangent, rise, -rise]:
				var neighbour := _radius(ORIGIN, (direction + shift * gap).normalized(), scalp)
				if neighbour > 0:
					samples.append(neighbour)
			if samples.size() >= 2:
				samples.sort()
				radius = (samples[(samples.size() - 1) / 2] + samples[samples.size() / 2]) * 0.5
				break
		if radius <= 0 and not missing_support:
			missing_support = true
			push_error("Missing native support at cloth angle %0.3f, row %0.3f." % [a, level])
	return ORIGIN + direction * (radius + 0.0034 + 0.0026 * sin(level * PI) + _folds(a, level) + extra)


func _crown() -> void:
	var first := positions.size()
	for i in SECTORS + 1:
		var u := float(i) / SECTORS
		var a := lerpf(-PI, PI, u)
		for j in PANELS.size():
			var t: float = PANELS[j]
			var p := _crown_point(a, t)
			var colour := LINEN.lerp(WASHED, 0.08 + 0.27 * t + 0.12 * sin(a + 0.5))
			colour = colour.darkened(0.15 * _folds(a - 0.11, t) / 0.007)
			var idx := _vertex(p, Vector2(u * 11, t * 3.6), colour)
			if i and j:
				_quad(idx - PANELS.size() - 1, idx - 1, idx, idx - PANELS.size(), p - ORIGIN)
	var top := _vertex(_crown_point(0, 1), Vector2(5.5, 3.7), WASHED)
	for i in SECTORS:
		var from := first + i * PANELS.size() + PANELS.size() - 1
		_tri(from, from + PANELS.size(), top, Vector3.UP)


func _turned_hem() -> void:
	var welt := [0.0008, 0.0035, 0.0045, 0.0040, 0.0034, 0.0013]
	for i in SECTORS + 1:
		var u := float(i) / SECTORS
		var a := lerpf(-PI, PI, u)
		for j in HEM.size():
			var t: float = HEM[j]
			var p := _crown_point(a, t, welt[j])
			var tone := TURNED.lerp(WASHED, [0.35, 0.75, 0.90, 0.73, 0.59, 0.30][j])
			var idx := _vertex(p, Vector2(u * 11, t * 3.6), tone)
			if i and j:
				_quad(idx - HEM.size() - 1, idx - 1, idx, idx - HEM.size(), p - ORIGIN)


func _tie() -> void:
	var outward := Vector3(sin(KNOT_ANGLE), 0, cos(KNOT_ANGLE))
	var across := Vector3(cos(KNOT_ANGLE), 0, -sin(KNOT_ANGLE))
	var origin := _crown_point(KNOT_ANGLE, 0.032, 0.002)
	var axis := (across + Vector3.UP * 0.35).normalized()
	var rise := outward.cross(axis).normalized()
	if rise.y < 0:
		rise = -rise
	# Two compressed rolls and a shallow pinch make a tied knot about 4 cm
	# across. The ends emerge from underneath it at different angles.
	const RINGS := 11
	const SIDES := 14
	for step in RINGS:
		var u := float(step) / (RINGS - 1)
		var bulge := pow(maxf(sin(PI * u), 0), 0.60)
		var pinch := 1.0 - 0.21 * exp(-pow((u - 0.52) / 0.12, 2))
		var center := origin + axis * ((u - 0.5) * 0.039) + outward * (0.002 + 0.007 * bulge)
		for side in SIDES + 1:
			var v := float(side) / SIDES
			var angle := TAU * v + u * 0.9
			var normal := rise * cos(angle) + outward * sin(angle)
			var radius := (0.0012 + 0.0135 * bulge) * pinch
			var p := center + (rise * cos(angle) + outward * sin(angle) * 0.74) * radius
			var tone := TURNED.lerp(WASHED, 0.39 + 0.32 * bulge + 0.13 * cos(angle - u * 4.9))
			var idx := _vertex(p, Vector2(u * 1.1, v * 1.6), tone)
			if step and side:
				_quad(idx - SIDES - 2, idx - 1, idx, idx - SIDES - 1, normal)
	_tail(origin, -1.0, 0.091, 0.015)
	_tail(origin, 1.0, 0.067, 0.013)


func _tail(origin: Vector3, side: float, length: float, half: float) -> void:
	var knot_radius := Vector2(origin.x, origin.z - ORIGIN.z).length()
	const ACROSS := [-1.0, -0.89, -0.43, 0.08, 0.57, 0.88, 1.0]
	for row in 14:
		var t := float(row) / 13
		for j in ACROSS.size():
			var w: float = ACROSS[j]
			var spread := 0.31 + 0.69 * smoothstep(0, 0.52, t)
			var a := KNOT_ANGLE + side * (0.024 + 0.31 * t) + w * half * spread / knot_radius
			var y := origin.y - length * t + (w * side * 0.006 + absf(w) * 0.0025) * pow(t, 3)
			var lift := 0.003 + 0.004 * sin(PI * t) + 0.0029 * cos(w * 2.9 - side * t * 2.1)
			var out := Vector3(sin(a), 0, cos(a))
			var mid := Vector3(0, y, ORIGIN.z)
			var support := _radius(mid, out, drape) + 0.002
			var free_radius := knot_radius - 0.005 * t + 0.006 * sin(PI * t * 0.82)
			var p := mid + out * (maxf(free_radius, support) + lift)
			var tone := LINEN.lerp(TURNED, 0.22 + 0.23 * (1 - cos(w * 2.9 - side * t)) + 0.10 * t)
			if j == 1 or j == ACROSS.size() - 2:
				tone = WASHED
			var idx := _vertex(p, Vector2(w * 0.48 + 0.5, t * 2.1), tone)
			if row and j:
				_quad(idx - ACROSS.size() - 1, idx - 1, idx, idx - ACROSS.size(), out)


func _vertex(p: Vector3, uv: Vector2, shade: Color) -> int:
	var idx := positions.size()
	positions.append(p)
	surface.set_uv(uv)
	surface.set_color(shade)
	surface.add_vertex(to_head * p)
	return idx


func _tri(a: int, b: int, c: int, out: Vector3) -> void:
	var clockwise := (positions[b] - positions[a]).cross(positions[c] - positions[a]).dot(out) < 0
	surface.add_index(a)
	surface.add_index(b if clockwise else c)
	surface.add_index(c if clockwise else b)


func _quad(a: int, b: int, c: int, d: int, out: Vector3) -> void:
	_tri(a, b, c, out)
	_tri(a, c, d, out)


func _linen() -> StandardMaterial3D:
	var weave := Image.create(72, 72, false, Image.FORMAT_RGB8)
	for y in 72:
		for x in 72:
			var warp := 0.019 * cos(TAU * (x + 0.24 * sin(TAU * y / 36.0)) / 4.0)
			var weft := 0.015 * cos(TAU * (y + 0.34 * sin(TAU * x / 24.0)) / 6.0)
			var slub := 0.014 * cos(TAU * y / 18.0) * cos(TAU * x / 72.0)
			var grain := 0.941 + warp + weft + slub
			weave.set_pixel(x, y, Color(grain, grain, grain))
	weave.generate_mipmaps()
	var thread := PortableCompressedTexture2D.new()
	thread.set_keep_compressed_buffer(true)
	thread.create_from_image(weave, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	var material := StandardMaterial3D.new()
	material.resource_name = "Bera — washed pale linen, plain turned hems"
	material.albedo_texture = thread
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.97
	material.metallic_specular = 0.15
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material
