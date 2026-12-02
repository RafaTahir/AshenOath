extends SceneTree
## Paint a new face finish on Toma's retained UVs. His native skin has only
## an albedo map. The unused atlas margins can be spent on his actual face.

const SCENE := "res://assets_external/characters_prepared/opening/8b8833ae23bc1a88a28781a8.scn"
const FINISH := "res://assets/characters/toma_field_complexion.res"
var freckles: Array[Vector4] = []
var crop: Rect2i
var scale_factor: int

func _initialize() -> void:
	var actor := (load(SCENE) as PackedScene).instantiate()
	var body := actor.find_child("C06_MotionFittedAssembly", true, false) as MeshInstance3D
	var face := body.mesh.surface_get_arrays(0)
	var skin := body.get_active_material(0) as StandardMaterial3D
	var canvas := Image.load_from_file(ProjectSettings.globalize_path(skin.albedo_texture.resource_path))
	if canvas == null or canvas.is_empty():
		actor.free()
		quit(1)
		return
	canvas.convert(Image.FORMAT_RGBA8)
	var original_size := canvas.get_size()
	var uv: PackedVector2Array = face[Mesh.ARRAY_TEX_UV]
	crop = atlas_window(uv, original_size)
	scale_factor = clampi(floori(sqrt(float(original_size.x * original_size.y) / crop.get_area())), 1, 4)
	var painted := canvas.get_region(crop)
	painted.resize(crop.size.x * scale_factor, crop.size.y * scale_factor, Image.INTERPOLATE_CUBIC)
	place_freckles()
	paint_skin(painted, face, original_size)
	painted.generate_mipmaps()
	var tint := PortableCompressedTexture2D.new()
	tint.set_keep_compressed_buffer(true)
	tint.create_from_image(painted, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	var material := skin.duplicate(false) as StandardMaterial3D
	material.resource_name = "Toma – sun-worn cheeks and nose"
	material.albedo_texture = tint
	material.uv1_scale = Vector3(float(original_size.x) / crop.size.x, float(original_size.y) / crop.size.y, 1.0)
	material.uv1_offset = Vector3(-float(crop.position.x) / crop.size.x, -float(crop.position.y) / crop.size.y, 0.0)
	var result := ResourceSaver.save(material, FINISH, ResourceSaver.FLAG_COMPRESS)
	actor.free()
	quit(result)

func atlas_window(uv: PackedVector2Array, size: Vector2i) -> Rect2i:
	var low := Vector2.ONE
	var high := Vector2.ZERO
	for point in uv:
		low = low.min(point)
		high = high.max(point)
	var first := (Vector2i((low * Vector2(size)).floor()) - Vector2i(6, 6)).max(Vector2i.ZERO)
	var last := (Vector2i((high * Vector2(size)).ceil()) + Vector2i(6, 6)).min(size)
	return Rect2i(first, last - first)

func place_freckles() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 883165
	# The left cheek has a tighter cluster; the right carries more scattered marks.
	for lobe: Vector4 in [Vector4(-0.048, 1.677, 0.013, 0.007),
			Vector4(0.046, 1.680, 0.015, 0.008), Vector4(-0.001, 1.685, 0.012, 0.004)]:
		var count := 13 if absf(lobe.x) < 0.01 else 38
		for i in count:
			var x := rng.randfn(lobe.x, lobe.z)
			var y := rng.randfn(lobe.y, lobe.w)
			var radius := rng.randf_range(0.0008, 0.0020)
			freckles.append(Vector4(x, y, radius, rng.randf_range(0.18, 0.53)))
	freckles.append(Vector4(-0.043, 1.674, 0.0026, 0.55))
	freckles.append(Vector4(0.054, 1.681, 0.0022, 0.48))

func paint_skin(image: Image, arrays: Array, atlas_size: Vector2i) -> void:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	# Paint at texel centres; using a frozen base avoids overprinting at a triangle seam.
	var background := image.duplicate() as Image
	for i in range(0, indices.size(), 3):
		var ia := indices[i]
		var ib := indices[i + 1]
		var ic := indices[i + 2]
		var pa := vertices[ia]
		var pb := vertices[ib]
		var pc := vertices[ic]
		if maxf(pa.y, maxf(pb.y, pc.y)) < 1.637 or minf(pa.y, minf(pb.y, pc.y)) > 1.717:
			continue
		if maxf(pa.z, maxf(pb.z, pc.z)) < 0.035 or maxf(uvs[ia].y, maxf(uvs[ib].y, uvs[ic].y)) > 0.25:
			continue
		var a := (uvs[ia] * Vector2(atlas_size) - Vector2(crop.position)) * scale_factor
		var b := (uvs[ib] * Vector2(atlas_size) - Vector2(crop.position)) * scale_factor
		var c := (uvs[ic] * Vector2(atlas_size) - Vector2(crop.position)) * scale_factor
		var cross_uv := (b - a).cross(c - a)
		if absf(cross_uv) < 0.00001:
			continue
		var low := Vector2i(a.min(b).min(c).floor()).max(Vector2i.ZERO)
		var high := Vector2i(a.max(b).max(c).ceil()).min(image.get_size())
		for y in range(low.y, high.y):
			for x in range(low.x, high.x):
				var delta := Vector2(x + 0.5, y + 0.5) - a
				var v := delta.cross(c - a) / cross_uv
				var w := (b - a).cross(delta) / cross_uv
				if minf(v, minf(w, 1.0 - v - w)) < -0.00001:
					continue
				var p := pa + (pb - pa) * v + (pc - pa) * w
				image.set_pixel(x, y, weathered(background.get_pixel(x, y), p))

func weathered(base: Color, p: Vector3) -> Color:
	var lateral := absf(p.x)
	var front := smoothstep(0.038, 0.067, p.z)
	# Leave the lower lids, lips and nostrils in the original private face painting.
	var orbital := Vector2((lateral - 0.034) / 0.025, (p.y - 1.699) / 0.012).length()
	var clear := front * smoothstep(0.81, 1.20, orbital) * smoothstep(1.649, 1.659, p.y)
	var cheek := Vector2((lateral - 0.048) / 0.028, (p.y - 1.675) / 0.023).length_squared()
	var bridge := Vector2((p.x + 0.001) / 0.015, (p.y - 1.684) / 0.016).length_squared()
	var sun := clear * minf(1.0, exp(-cheek) + 0.65 * exp(-bridge))
	var pigment := 0.0
	for spot in freckles:
		var d := Vector2((p.x - spot.x) * 0.92, p.y - spot.y).length_squared() / (spot.z * spot.z)
		if d < 6.0:
			pigment = maxf(pigment, spot.w * exp(-1.55 * d))
	pigment *= clear
	var warm := Color(minf(base.r * 1.055, 1), base.g * 0.92, base.b * 0.88, base.a)
	var out := base.lerp(warm, sun)
	return Color(out.r * (1.0 - 0.53 * pigment), out.g * (1.0 - 0.76 * pigment), out.b * (1.0 - 0.80 * pigment), base.a)
