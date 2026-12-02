extends SceneTree

## Cut both overgarments over the shared C05 ferry donor. The native shoulder
## wrap becomes their short yoke; the free sleeves retain the siblings' grips.
const PASSENGER := "villager_female_human|res://assets_external/design_pack_v1/humans/C05_Widow_Elna.glb"
const OLDER := "res://assets/characters/bera_older_smock.res"
const YOUNGER := "res://assets/characters/bera_younger_smock.res"
const AXIS_Z := -0.028
const SECTIONS := 96
const ROWS := [0.0, 0.010, 0.025, 0.044, 0.063, 0.078, 0.098, 0.112, 0.16, 0.24,
		0.34, 0.45, 0.55, 0.62, 0.68, 0.74, 0.81, 0.88, 0.95, 1.0]

class Face:
	var index: Vector3i
	var a: Vector3
	var ab: Vector3
	var ac: Vector3
	var surface: int

class Seat:
	var radius: float
	var joints := PackedInt32Array()
	var weights := PackedFloat32Array()

var body_arrays: Array[Array] = []
var levels := {}
var shoulder_sections := {}
var weave: PortableCompressedTexture2D
var missing_seat := false

func _initialize() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var donor: Node3D = load(str(catalog[PASSENGER].path)).instantiate()
	var original := donor.find_child("C05_MotionFittedAssembly", true, false) as MeshInstance3D
	_index_body(original.mesh)
	var worn := original.get_active_material(1) as BaseMaterial3D
	var old_yoke := worn.albedo_texture.get_image()
	if old_yoke.is_compressed():
		old_yoke.decompress()
	donor.free()
	weave = _plain_weave()
	var older := _cut(true, old_yoke)
	var younger := _cut(false, old_yoke)
	if missing_seat:
		quit(1)
		return
	var flags := ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES
	var result := ResourceSaver.save(older, OLDER, flags)
	if result == OK:
		result = ResourceSaver.save(younger, YOUNGER, flags)
	if result != OK:
		push_error(error_string(result))
	quit(result)


func _index_body(mesh: Mesh) -> void:
	for i in mesh.get_surface_count():
		body_arrays.append(mesh.surface_get_arrays(i))
		if i == 0:
			continue
		var arrays := body_arrays[i]
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		for j in range(0, indices.size(), 3):
			var idx := Vector3i(indices[j], indices[j + 1], indices[j + 2])
			if i == 1 and (int(uv[idx.x].x * 4) != 2 or uv[idx.x].y < 0.5):
				continue
			var a := points[idx.x]
			var b := points[idx.y]
			var c := points[idx.z]
			var low := a.min(b).min(c)
			var high := a.max(b).max(c)
			# The armhole stops well inside the shoulder. No sleeve or hand
			# triangles may supply a torso contact or any of its bindings.
			if low.y > 1.51 or high.y < 0.70 or maxf(absf(low.x), absf(high.x)) > 0.30:
				continue
			var face := Face.new()
			face.index = idx
			face.a = a
			face.ab = b - a
			face.ac = c - a
			face.surface = i
			if i != 1:
				for band in range(floori(low.y * 50), floori(high.y * 50) + 1):
					if not levels.has(band):
						levels[band] = []
					levels[band].append(face)
			if high.y > 1.23:
				for x_band in range(floori(low.x * 50), floori(high.x * 50) + 1):
					if not shoulder_sections.has(x_band):
						shoulder_sections[x_band] = []
					shoulder_sections[x_band].append(face)


func _seat(a: float, y: float) -> Seat:
	var spoke := Vector3(sin(a), 0, cos(a))
	var crosswise := Vector3(cos(a), 0, -sin(a))
	var axis := Vector3(0, y, AXIS_Z)
	var radius := 0.0
	var face: Face
	var bary := Vector3.ZERO
	for f: Face in levels.get(floori(y * 50), []):
		var run := crosswise.dot(f.ab)
		var rise := crosswise.dot(f.ac)
		var area := run * f.ac.y - rise * f.ab.y
		if absf(area) < 0.00000001:
			continue
		var dx := crosswise.dot(axis - f.a)
		var dy := y - f.a.y
		var u := (dx * f.ac.y - dy * rise) / area
		var v := (run * dy - f.ab.y * dx) / area
		if minf(minf(u, v), 1 - u - v) < -0.00001:
			continue
		var d := spoke.dot(f.a + u * f.ab + v * f.ac - axis)
		if d > radius:
			radius = d
			face = f
			bary = Vector3(1 - u - v, u, v)
	return _seated(face, bary, radius)


func _seated(face: Face, bary: Vector3, radius: float) -> Seat:
	if face == null: return null
	var seat := Seat.new()
	seat.radius = radius
	var arrays := body_arrays[face.surface]
	var joints: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var stride := joints.size() / (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var influence := {}
	for corner in 3:
		for k in stride:
			var slot := face.index[corner] * stride + k
			var weight := weights[slot] * bary[corner]
			if weight > 0.00001:
				influence[joints[slot]] = float(influence.get(joints[slot], 0.0)) + weight
	var keys := influence.keys()
	keys.sort_custom(func(x, z): return influence[x] > influence[z])
	var total := 0.0
	for k in 4:
		seat.joints.append(int(keys[k]) if k < keys.size() else 0)
		var amount := float(influence[keys[k]]) if k < keys.size() else 0.0
		seat.weights.append(amount)
		total += amount
	if total == 0.0:
		return null
	for k in 4:
		seat.weights[k] /= total
	return seat


func _cut(older: bool, old_yoke: Image) -> ArrayMesh:
	var sheet := SurfaceTool.new()
	sheet.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dye := Color("#506972") if older else Color("#987758")
	for col in SECTIONS + 1:
		var a := lerpf(-PI, PI, float(col) / SECTIONS)
		var spoke := Vector3(sin(a), 0, cos(a))
		var side := absf(absf(a) - PI * 0.5)
		var vent := maxf(0.0, 1.0 - side / 0.19)
		var hem := 0.815 + 0.077 * vent if older else 0.734 + 0.005 * cos(a * 2 + 0.3)
		var shoulder := 1.328 - 0.047 * pow(absf(sin(a)), 3) + 0.006 * cos(a)
		var lower := _seat(a, hem)
		var upper := _seat(a, shoulder)
		for j in ROWS.size():
			var t: float = ROWS[j]
			var y := lerpf(hem, shoulder, t)
			var seat := _seat(a, y)
			if seat == null:
				# An open seam in a donor panel still has its two sewn edges.
				# The resulting piece inherits the nearer edge's native binds.
				var left := _seat(a - 0.025, y)
				var right := _seat(a + 0.025, y)
				if left != null and right != null:
					seat = left
					seat.radius = maxf(left.radius, right.radius)
			if seat == null or lower == null or upper == null:
				if not missing_seat:
					push_error("No native smock support at angle %0.3f, height %0.3f." % [a, y])
					missing_seat = true
				return ArrayMesh.new()
			# Bridge the adult donor's fitted waist with a straight or flared
			# child's cut. The real inner clothing sets a minimum at every seat.
			var bridge := lerpf(lower.radius, upper.radius, t)
			var fullness := (0.012 if older else 0.020) * (1.0 - smoothstep(0.42, 0.96, t))
			var line := maxf(seat.radius, bridge) + 0.006
			var pleat := 0.0
			for fold: float in [-2.64, -0.71, 0.58, 2.51]:
				var distance := wrapf(a - fold - 0.08 * t * signf(fold), -PI, PI)
				pleat += exp(-pow(distance / 0.105, 2))
			var tuck := pleat * (0.004 if older else 0.016) * (1 - smoothstep(0.45, 0.88, t))
			if not older:
				fullness += 0.025 * pow(1 - t, 1.4)
			var lip := 0.0027 * exp(-pow((t - (0.025 if older else 0.098)) / 0.016, 2))
			var pos := Vector3(0, y, AXIS_Z) + spoke * (line + fullness + tuck + lip)
			var tone := dye.darkened(0.078 * pleat + 0.065 * exp(-pow(side / 0.048, 2)))
			if older:
				if t < 0.044:
					tone = tone.lerp(Color("#728184"), 0.49)
				tone = tone.darkened(0.19 * exp(-pow((t - 0.044) / 0.010, 2)))
			else:
				if t < 0.098:
					tone = tone.lerp(Color("#b59a76"), 0.64)
				tone = tone.darkened(0.16 * exp(-pow((t - 0.112) / 0.010, 2)))
			sheet.set_bones(seat.joints)
			sheet.set_weights(seat.weights)
			sheet.set_color(tone)
			sheet.set_uv(Vector2(float(col) / SECTIONS * 19, t * 9))
			sheet.add_vertex(pos)
			if col and j:
				var idx := col * ROWS.size() + j
				for v in [idx - ROWS.size() - 1, idx, idx - 1, idx - ROWS.size() - 1, idx - ROWS.size(), idx]:
					sheet.add_index(v)
	var first := (SECTIONS + 1) * ROWS.size()
	for side: float in [-1, 1]:
		first = _shoulder(sheet, first, side, dye)
	sheet.generate_normals()
	var cloth := StandardMaterial3D.new()
	cloth.resource_name = "Washed river-blue twill" if older else "Soft nut-brown twill"
	cloth.vertex_color_use_as_albedo = true
	cloth.vertex_color_is_srgb = true
	cloth.albedo_texture = weave
	cloth.roughness = 0.94
	cloth.metallic_specular = 0.16
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	sheet.set_material(cloth)
	var mesh := sheet.commit()
	mesh.resource_name = "Older grandchild — short vented smock" if older else "Younger grandchild — roomy smock with growth hem"
	mesh.set_meta("shoulder_yoke", _shoulder_finish(dye, old_yoke))
	return mesh


func _shoulder(sheet: SurfaceTool, first: int, side: float, colour: Color) -> int:
	# Broad panels rise from the upper body, narrow between neck and arm,
	# turn over the actual shoulder and broaden again down the back. Where
	# the native yoke crosses them they tuck underneath its existing pleats.
	const LENGTH := 30
	const WIDTH := 8
	for row in LENGTH + 1:
		var t := float(row) / LENGTH
		var angle := lerpf(-0.13, PI + 0.13, t)
		var arch := pow(maxf(0.0, sin(t * PI)), 1.7)
		var spoke := Vector3(0, sin(angle), cos(angle))
		var crosswise := Vector3(0, cos(angle), -sin(angle))
		for j in WIDTH + 1:
			var w := float(j) / WIDTH
			var x := side * lerpf(lerpf(0.004, 0.084, arch), lerpf(0.099, 0.145, arch), w)
			var origin := Vector3(x, 1.294, AXIS_Z)
			var farthest := 0.0
			var best: Face
			var bary := Vector3.ZERO
			var shawl_radius := 0.0
			var shawl: Face
			var shawl_bary := Vector3.ZERO
			for f: Face in shoulder_sections.get(floori(x * 50), []):
				var ab := crosswise.dot(f.ab)
				var ac := crosswise.dot(f.ac)
				var det := f.ab.x * ac - f.ac.x * ab
				if absf(det) < 1.0e-8: continue
				var dx := x - f.a.x
				var dy := (origin - f.a).dot(crosswise)
				var u := (dx * ac - f.ac.x * dy) / det
				var v := (f.ab.x * dy - dx * ab) / det
				if minf(minf(u, v), 1 - u - v) < -0.00001: continue
				var dist := spoke.dot(f.a + f.ab * u + f.ac * v - origin)
				if f.surface == 1:
					if dist > shawl_radius:
						shawl_radius = dist
						shawl = f
						shawl_bary = Vector3(1 - u - v, u, v)
				elif dist > farthest:
					farthest = dist
					best = f
					bary = Vector3(1 - u - v, u, v)
			var seat := _seated(best, bary, farthest)
			# Some panel seams have no underlying blouse geometry. There the
			# tab lies just under the folded yoke, with its exact skin binds.
			if seat == null and shawl != null:
				seat = _seated(shawl, shawl_bary, shawl_radius - 0.006)
			if seat == null:
				if not missing_seat:
					missing_seat = true
					push_error("Lost native shoulder support at %0.3f, %0.3f." % [x,angle])
				return first
			var p := origin + spoke * (seat.radius + 0.004 + 0.0020 * sin(PI * w))
			sheet.set_bones(seat.joints)
			sheet.set_weights(seat.weights)
			sheet.set_color(colour.darkened(0.07 if j == 0 or j == WIDTH else 0.0))
			sheet.set_uv(Vector2(w * 3, t * 9))
			sheet.add_vertex(p)
			if row and j:
				var i := first + row * (WIDTH + 1) + j
				var strip := [i - WIDTH - 2, i - 1, i, i - WIDTH - 2, i, i - WIDTH - 1]
				if side < 0: strip.reverse()
				for k: int in strip: sheet.add_index(k)
	return first + (LENGTH + 1) * (WIDTH + 1)


func _shoulder_finish(dye: Color, original: Image) -> StandardMaterial3D:
	# Only tile 6 is the actual garment. Preserve the brows and hair on tile
	# 1 and retain the source's texture variation across the dyed yoke.
	const SIZE := 256
	var mask := Image.create(SIZE, SIZE, false, Image.FORMAT_L8)
	var paint := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y in range(SIZE / 2, SIZE):
		for x in range(SIZE / 2, 3 * SIZE / 4):
			var sx := mini(original.get_width() - 1, floori((x + 0.5) * original.get_width() / SIZE))
			var sy := mini(original.get_height() - 1, floori((y + 0.5) * original.get_height() / SIZE))
			var worn := original.get_pixel(sx, sy).get_luminance()
			var colour := dye.lerp(Color("#a89d83"), 0.13) * (0.82 + 0.52 * worn)
			colour.a = 1
			mask.set_pixel(x, y, Color.WHITE)
			paint.set_pixel(x, y, colour)
	var yoke := StandardMaterial3D.new()
	yoke.detail_enabled = true
	yoke.detail_mask = _texture(mask)
	yoke.detail_albedo = _texture(paint)
	return yoke


func _plain_weave() -> PortableCompressedTexture2D:
	var pattern := Image.create(48, 48, false, Image.FORMAT_RGB8)
	for y in 48:
		for x in 48:
			var crossed := float((x + y * 2) % 6) < 3.0
			var k := 0.943 + (0.022 if crossed else -0.021) + 0.015 * sin(TAU * x / 16) * sin(TAU * y / 24)
			pattern.set_pixel(x, y, Color(k, k, k))
	return _texture(pattern)


func _texture(image: Image) -> PortableCompressedTexture2D:
	image.generate_mipmaps()
	var texture := PortableCompressedTexture2D.new()
	texture.set_keep_compressed_buffer(true)
	texture.create_from_image(image, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	return texture
