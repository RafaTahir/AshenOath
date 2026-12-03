extends SceneTree
## Bake the Broken Cart Ghoulkin's narrow, lap-riveted iron wristband in its
## native bind space. The original model and its existing shroud are untouched.

const ACTOR := "res://assets_external/characters_prepared/monsters/167225684a08f30a29e2ea17.scn"
const OUTPUT := "res://assets/characters/wychwood_hunters/m01_wrist_iron.res"
const BODY := "M01_Connected_Anatomy_SkinnedAssembly"
const WIDTH := 0.038
const WALL := 0.0034
const SEAM_ANGLE := 0.46
const LAP := 0.57
const ANGLE_STEPS := 78
# Across the strip, from the hammered lower edge over the face and back along
# the inside. X grows toward the elbow. The last point returns to the first.
const PROFILE := [
	Vector4(-1.0, 0.26, -1.0, 0.0), Vector4(-0.94, 0.85, -0.54, 0.84),
	Vector4(-0.80, 1.00, -0.10, 0.99), Vector4(-0.35, 1.02, 0.0, 1.0),
	Vector4(0.23, 1.035, 0.0, 1.0), Vector4(0.80, 1.00, 0.1, 0.99),
	Vector4(0.95, 0.81, 0.58, 0.81), Vector4(1.0, 0.23, 1.0, 0.0),
	Vector4(0.94, -0.03, 0.51, -0.86), Vector4(0.35, -0.04, 0.0, -1.0),
	Vector4(-0.40, -0.04, 0.0, -1.0), Vector4(-0.94, -0.02, -0.51, -0.86)
]

var source_points := PackedVector3Array()
var source_bones := PackedInt32Array()
var source_weights := PackedFloat32Array()
var crosses: Array[Vector3i] = []
var weights_per_vertex := 4
var wrist: Vector3
var seed := FastNoiseLite.new()
var points := PackedVector3Array()
var normals := PackedVector3Array()
var tangents := PackedFloat32Array()
var colours := PackedColorArray()
var uvs := PackedVector2Array()
var bone_ids := PackedInt32Array()
var weights := PackedFloat32Array()
var indices := PackedInt32Array()
var fit_error := false

func _initialize() -> void:
	var actor := (load(ACTOR) as PackedScene).instantiate()
	var body := actor.find_child(BODY, true, false) as MeshInstance3D
	if body == null or body.skin == null:
		push_error("The M01 connected anatomy is unavailable.")
		actor.free()
		quit(1)
		return
	var wrist_bind := -1
	for i in body.skin.get_bind_count():
		if body.skin.get_bind_name(i) == &"hand_r":
			wrist_bind = i
			break
	if wrist_bind < 0:
		push_error("The retained M01 right hand is unavailable.")
		actor.free()
		quit(1)
		return
	wrist = body.skin.get_bind_pose(wrist_bind).affine_inverse().origin
	var arrays := body.mesh.surface_get_arrays(0)
	source_points = arrays[Mesh.ARRAY_VERTEX]
	source_bones = arrays[Mesh.ARRAY_BONES]
	source_weights = arrays[Mesh.ARRAY_WEIGHTS]
	weights_per_vertex = source_bones.size() / source_points.size()
	var source_indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in range(0, source_indices.size(), 3):
		var tri := Vector3i(source_indices[i], source_indices[i + 1], source_indices[i + 2])
		var a := source_points[tri.x]
		var b := source_points[tri.y]
		var c := source_points[tri.z]
		if maxf(a.x, maxf(b.x, c.x)) >= wrist.x - 0.014 and minf(a.x, minf(b.x, c.x)) <= wrist.x + 0.052:
			crosses.append(tri)
	seed.seed = 10281
	seed.frequency = 1.0
	_wrap()
	_rivet()
	actor.free()
	if fit_error:
		push_error("A section of the iron could not be fitted to the real right wrist.")
		quit(1)
		return
	var mesh := ArrayMesh.new()
	arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_BONES] = bone_ids
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_name(0, "Lapped strip and peened iron fastener")
	mesh.surface_set_material(0, _iron())
	mesh.resource_name = "Broken Cart Ghoulkin's rusted wrist iron"
	var error := ResourceSaver.save(mesh, OUTPUT, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if error == OK:
		print("Baked ", OUTPUT, " vertices=", points.size(), " triangles=", indices.size() / 3, " bounds=", mesh.get_aabb())
	else:
		push_error(error_string(error))
	quit(error)

func _at_skin(x: float, angle: float) -> Dictionary:
	# The bind's origin lies high on the wrist. The centers below merely
	# launch a ray inside its narrow cross-section; the surface sets the fit.
	var origin := wrist + Vector3(x - wrist.x, -0.04 - (x - wrist.x) * 0.1, -(x - wrist.x) * 0.29)
	var out := Vector3(0.0, cos(angle), sin(angle))
	var outside := origin + out * 0.22
	var nearest := INF
	var face := Vector3i.ZERO
	var hit := Vector3.ZERO
	for tri in crosses:
		var a := source_points[tri.x]
		var b := source_points[tri.y]
		var c := source_points[tri.z]
		if x < minf(a.x, minf(b.x, c.x)) or x > maxf(a.x, maxf(b.x, c.x)):
			continue
		var sample = Geometry3D.ray_intersects_triangle(outside, -out, a, b, c)
		if sample is Vector3:
			var distance := outside.distance_squared_to(sample)
			if distance < nearest:
				hit = sample
				nearest = distance
				face = tri
	if nearest == INF:
		fit_error = true
		return {"p": origin, "w": {0: 1.0}}
	var bary := Geometry3D.get_triangle_barycentric_coords(hit, source_points[face.x], source_points[face.y], source_points[face.z])
	var binding := {}
	for corner in 3:
		var index := face[corner] * weights_per_vertex
		for slot in weights_per_vertex:
			var w := source_weights[index + slot] * maxf(0.0, bary[corner])
			if w > 0.0:
				var bone := source_bones[index + slot]
				binding[bone] = float(binding.get(bone, 0.0)) + w
	return {"p": hit, "w": binding}

func _point(p: Vector3, n: Vector3, tangent: Vector3, uv: Vector2, shade: float, binding: Dictionary) -> int:
	var id := points.size()
	points.append(p)
	n = n.normalized()
	normals.append(n)
	tangent = tangent.slide(n).normalized()
	tangents.append_array(PackedFloat32Array([tangent.x, tangent.y, tangent.z, 1.0]))
	colours.append(Color(shade, shade, shade, 1.0))
	uvs.append(uv)
	var ranked := binding.keys()
	ranked.sort_custom(func(a: int, b: int) -> bool: return float(binding[a]) > float(binding[b]))
	var total := 0.0
	for i in mini(4, ranked.size()):
		total += float(binding[ranked[i]])
	for i in 4:
		bone_ids.append(int(ranked[i]) if i < ranked.size() else 0)
		weights.append(float(binding[ranked[i]]) / total if i < ranked.size() else 0.0)
	return id

func _triangle(a: int, b: int, c: int) -> void:
	var cross := (points[b] - points[a]).cross(points[c] - points[a])
	if cross.length_squared() < 1.e-22:
		return
	indices.append(a)
	if cross.dot(normals[a] + normals[b] + normals[c]) < 0.0:
		indices.append_array(PackedInt32Array([b, c]))
	else:
		indices.append_array(PackedInt32Array([c, b]))

func _face(a: int, b: int, c: int, d: int) -> void:
	_triangle(a, b, c)
	_triangle(a, c, d)

func _radial(angle: float) -> Vector3:
	return Vector3(0.0, cos(angle), sin(angle))

func _metal_point(t: float, section: Vector4) -> Dictionary:
	var span := TAU + LAP
	var angle := SEAM_ANGLE + span * t
	var edge_noise := 0.00075 * sin(5.0 * angle + section.x) + 0.00046 * sin(13.0 * angle - 2.5 * section.x)
	# The second lap is a cut, clipped tongue, not a second circle of metal.
	var end_taper := smoothstep(1.0 - 0.32 / span, 1.0, t)
	var half_width := WIDTH * (0.50 - 0.105 * end_taper)
	var x := wrist.x + 0.019 + section.x * (half_width + edge_noise) + 0.00135 * sin(angle - 0.3)
	var fit := _at_skin(x, angle)
	var out := _radial(angle)
	var tangent := Vector3(0.0, -sin(angle), cos(angle))
	var second_layer := smoothstep(TAU - 0.23, TAU + 0.06, span * t) * (WALL + 0.0005)
	var hammer := 0.00052 * sin(8.0 * angle + section.x) + 0.00024 * sin(19.0 * angle - section.x)
	var normal := (out * section.w + Vector3.RIGHT * section.z).normalized()
	var p: Vector3 = fit.p + out * (0.0018 + second_layer + WALL * section.y + hammer)
	var uv := Vector2(span * t / TAU, 0.5 + section.x * 0.478)
	var shade := 0.72 if section.w < -0.2 else 1.0
	return {"p": p, "n": normal, "t": tangent, "uv": uv, "w": fit.w, "shade": shade}

func _wrap() -> void:
	var previous := PackedInt32Array()
	for i in ANGLE_STEPS + 1:
		var t := float(i) / ANGLE_STEPS
		var ring := PackedInt32Array()
		var section_points: Array[Dictionary] = []
		for section: Vector4 in PROFILE:
			var v := _metal_point(t, section)
			ring.append(_point(v.p, v.n, v.t, v.uv, v.shade, v.w))
			section_points.append(v)
		if not previous.is_empty():
			for j in PROFILE.size():
				var k := (j + 1) % PROFILE.size()
				_face(previous[j], ring[j], ring[k], previous[k])
		if i == 0 or i == ANGLE_STEPS:
			# The end grain of the strip faces outward past the little rivet.
			var centers := PackedInt32Array()
			var n: Vector3 = section_points[0].t * (-1.0 if i == 0 else 1.0)
			for v in section_points:
				centers.append(_point(v.p, n, Vector3.RIGHT, v.uv, 0.79, v.w))
			for j in range(1, centers.size() - 1):
				_triangle(centers[0], centers[j], centers[j + 1])
		previous = ring

func _rivet() -> void:
	# Single shallow, hand-set rivet on the outer lap. Its skewed head has
	# a collar, a hammered shoulder and a small flat crown.
	var t := (TAU + LAP - 0.219) / (TAU + LAP)
	var anchor := _metal_point(t, Vector4(0.08, 1.04, 0.0, 1.0))
	var out: Vector3 = anchor.n
	var rim: Vector3 = anchor.t
	var origin: Vector3 = anchor.p - out * 0.0018
	var previous := PackedInt32Array()
	var sides := 14
	for profile: Vector2 in [Vector2(0.0064, 0.0000), Vector2(0.0066, 0.0027), Vector2(0.0054, 0.0044), Vector2(0.0035, 0.0053)]:
		var ring := PackedInt32Array()
		for i in sides:
			var a := TAU * i / sides
			var axis := (Vector3.RIGHT * cos(a) + rim * sin(a) * 0.92).normalized()
			var p := origin + axis * profile.x * (1.0 + 0.061 * cos(3.0 * a + 0.4)) + out * profile.y
			var normal := (axis * (1.15 - profile.y * 140.0) + out * (0.25 + profile.y * 200.0)).normalized()
			ring.append(_point(p, normal, rim, Vector2(0.07 + cos(a) * profile.x, 0.08 + sin(a) * profile.x * 6.0), 1.025, anchor.w))
		if not previous.is_empty():
			for i in sides:
				var j := (i + 1) % sides
				_face(previous[i], ring[i], ring[j], previous[j])
		previous = ring
	var top := _point(origin + out * 0.0057 + rim * 0.00025, out, rim, Vector2(0.07, 0.08), 1.07, anchor.w)
	for i in sides:
		_triangle(previous[i], top, previous[(i + 1) % sides])

func _iron() -> StandardMaterial3D:
	# Circumferential corrosion is periodic (the metal turns through its own
	# UV origin at the overlap). Rust breaks up into flakes and darker pits.
	const W := 320
	const H := 64
	var diffuse := Image.create_empty(W, H, false, Image.FORMAT_RGB8)
	var channels := Image.create_empty(W, H, false, Image.FORMAT_RGB8)
	var bump := Image.create_empty(W, H, false, Image.FORMAT_RGB8)
	var elevation := PackedFloat32Array()
	elevation.resize(W * H)
	for y in H:
		var width := float(y) / float(H - 1)
		var lip := 1.0 - smoothstep(0.02, 0.14, minf(width, 1.0 - width))
		for x in W:
			var angle := TAU * x / W
			var r := Vector2(cos(angle), sin(angle))
			var bloom := 0.55 + 0.70 * seed.get_noise_3d(r.x * 3.6, r.y * 3.6, width * 3.4)
			var scale := seed.get_noise_3d(r.x * 15.0, r.y * 15.0, width * 11.0)
			var grit := seed.get_noise_3d(r.x * 47.0, r.y * 47.0, width * 29.0)
			var rust := smoothstep(0.37, 0.67, bloom + scale * 0.25 + grit * 0.07 - lip * 0.17)
			var pit := smoothstep(0.29, 0.54, -grit) * rust
			var color := Color("#555149").lerp(Color("#3b2a22"), 0.23 + 0.32 * scale)
			var oxide := Color("#583829").lerp(Color("#a05b37"), clampf(0.42 + scale * 0.8 + grit * 0.33, 0.0, 1.0))
			color = color.lerp(oxide, rust).darkened(0.18 * pit)
			color = color.lerp(Color("#777369"), lip * (1.0 - rust) * (0.28 + 0.15 * scale))
			diffuse.set_pixel(x, y, color)
			var rough := clampf(0.70 + rust * 0.22 + pit * 0.06 - lip * 0.09, 0.58, 0.99)
			channels.set_pixel(x, y, Color(1.0, rough, 0.72 * (1.0 - rust) + 0.045 * rust))
			elevation[y * W + x] = scale * 0.06 + grit * 0.032 + rust * 0.10 - pit * 0.09
	for y in H:
		for x in W:
			var dx := elevation[y * W + (x + W - 1) % W] - elevation[y * W + (x + 1) % W]
			var dy := elevation[maxi(y - 1, 0) * W + x] - elevation[mini(y + 1, H - 1) * W + x]
			var n := Vector3(dx * 1.45, dy * 1.45, 1.0).normalized()
			bump.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))
	var material := StandardMaterial3D.new()
	material.resource_name = "Pitted iron under matte peat-red oxide"
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = _texture(diffuse)
	material.metallic = 1.0
	material.roughness = 1.0
	material.roughness_texture = _texture(channels)
	material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	material.metallic_texture = material.roughness_texture
	material.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	material.normal_enabled = true
	material.normal_scale = 0.72
	material.normal_texture = _texture(bump, true)
	return material

func _texture(image: Image, normal_map := false) -> PortableCompressedTexture2D:
	image.generate_mipmaps(normal_map)
	var result := PortableCompressedTexture2D.new()
	result.set_keep_compressed_buffer(true)
	result.create_from_image(image, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS, normal_map)
	return result
