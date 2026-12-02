extends SceneTree
## Paint the existing cambered wing chart. All four wings use the same chart:
## its long axis runs from the hinge to the tip and its raised spars are at
## one sixth, one half and five sixths of the chord.

const ACTOR := "glassmoth|res://assets_external/design_pack_v1/creatures/M11_Glassmoth.glb"
const WING := "M11_BoundedWingMembrane"
const OUT := "res://assets/characters/glassmoth_wing_windows.res"
const WIDTH := 256
const HEIGHT := 512

# Bare patches between the radial veins, split by a crooked transverse vein.
# The coastal and trailing bays have different lengths; neither is an eyespot.
const BAYS := [
	[Vector2(0.186,0.304), Vector2(0.294,0.194), Vector2(0.444,0.232), Vector2(0.475,0.334), Vector2(0.476,0.531), Vector2(0.195,0.442)],
	[Vector2(0.196,0.480), Vector2(0.475,0.563), Vector2(0.463,0.786), Vector2(0.369,0.868), Vector2(0.243,0.806), Vector2(0.189,0.661)],
	[Vector2(0.527,0.304), Vector2(0.590,0.209), Vector2(0.772,0.291), Vector2(0.811,0.397), Vector2(0.801,0.539), Vector2(0.526,0.592)],
	[Vector2(0.530,0.628), Vector2(0.806,0.570), Vector2(0.806,0.733), Vector2(0.691,0.850), Vector2(0.591,0.892), Vector2(0.534,0.827)],
]
const BRANCHES := [
	[Vector2(0.1667,0.453), Vector2(0.50,0.548), 0.0135],
	[Vector2(0.50,0.611), Vector2(0.8333,0.550), 0.0125],
	[Vector2(0.1667,0.628), Vector2(0.044,0.756), 0.0095],
	[Vector2(0.8333,0.443), Vector2(0.960,0.650), 0.0090],
	[Vector2(0.1667,0.225), Vector2(0.058,0.392), 0.0075],
]

func _initialize() -> void:
	var records: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var actor: Node = load(str(records[ACTOR].path)).instantiate()
	var body := actor.find_child("M11_RuntimeAssembly", true, false) as MeshInstance3D
	var error := ERR_DOES_NOT_EXIST
	if body != null:
		for surface in body.mesh.get_surface_count():
			var membrane := body.get_active_material(surface) as BaseMaterial3D
			if membrane == null or membrane.resource_name != WING: continue
			var arrays := body.mesh.surface_get_arrays(surface)
			error = _bake(membrane, arrays[Mesh.ARRAY_TEX_UV])
			break
	actor.free()
	if error != OK: push_error("Cannot author the Glassmoth's native membrane: " + error_string(error))
	quit(error)


func _bake(native: BaseMaterial3D, coords: PackedVector2Array) -> Error:
	var source := native.albedo_texture.get_image()
	if source == null or source.is_empty() or coords.is_empty(): return ERR_FILE_CORRUPT
	if source.is_compressed():
		var error := source.decompress()
		if error != OK: return error
	var low := coords[0]
	var high := coords[0]
	for vertex: Vector2 in coords:
		low = low.min(vertex)
		high = high.max(vertex)
	var span := high - low
	var image := Image.create_empty(WIDTH, HEIGHT, false, Image.FORMAT_RGBA8)
	var grain := FastNoiseLite.new()
	grain.seed = 1941
	grain.frequency = 1.0
	for y in HEIGHT:
		for x in WIDTH:
			var uv := Vector2((x + 0.5) / WIDTH, (y + 0.5) / HEIGHT)
			var at := (low + uv * span) * Vector2(source.get_size())
			var old := source.get_pixel(clampi(int(at.x), 0, source.get_width()-1), clampi(int(at.y), 0, source.get_height()-1))
			image.set_pixel(x, y, _pigment(Vector2(uv.x, 1.0-uv.y), old, grain, native.albedo_color.a))
	image.generate_mipmaps()
	var texture := ImageTexture.create_from_image(image)
	texture.resource_name = "Smoky pearl, charcoal binding veins and clear bays"
	# Carry the actual native culling, blend, PBR and depth parameters. Only
	# the albedo chart has changed; opacity is now painted within that chart.
	var material := native.duplicate(false) as BaseMaterial3D
	var scale_atlas := native.uv1_scale
	var offset_atlas := native.uv1_offset
	material.uv1_scale = Vector3(scale_atlas.x / span.x, scale_atlas.y / span.y, scale_atlas.z)
	material.uv1_offset = Vector3((offset_atlas.x - low.x) / span.x, (offset_atlas.y - low.y) / span.y, offset_atlas.z)
	material.texture_repeat = false
	var tint := native.albedo_color
	tint.a = 1.0
	material.albedo_color = tint
	material.albedo_texture = texture
	material.resource_name = WING
	return ResourceSaver.save(material, OUT, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)


func _pigment(p: Vector2, old: Color, grain: FastNoiseLite, native_alpha: float) -> Color:
	var fleck := grain.get_noise_2d(p.x * 112.0, p.y * 170.0)
	var scale_rows := grain.get_noise_2d(p.x * 54.0 + 0.45 * sin(p.y * 150.0), p.y * 86.0)
	var smoke := grain.get_noise_2d(p.x * 4.0, p.y * 6.5)
	var warped := p + Vector2(0.0030 * scale_rows, 0.0027 * fleck)
	var window := 0.0
	var lip := 0.0
	for bay: Array in BAYS:
		var d := _cell_distance(warped, bay)
		window = maxf(window, smoothstep(-0.003, 0.022, d))
		lip = maxf(lip, (1.0-smoothstep(0.006, 0.020, absf(d))) * 0.65)
	var veins := 0.0
	var collar := 0.0
	for center: float in [1.0/6.0, 0.5, 5.0/6.0]:
		var width := lerpf(0.020,0.0055,p.y) * (1.30 if center == 0.5 else 1.0)
		var gap := absf(p.x - center)
		veins = maxf(veins, 1.0-smoothstep(width * 0.44, width, gap))
		collar = maxf(collar, 1.0-smoothstep(width, width * 2.3, gap))
	for branch: Array in BRANCHES:
		var a: Vector2 = branch[0]
		var b: Vector2 = branch[1]
		var line := b - a
		var distance_along := clampf((warped - a).dot(line) / line.length_squared(), 0.0, 1.0)
		var gap := warped.distance_to(a + line * distance_along)
		var width := float(branch[2]) * lerpf(1.0,0.57,distance_along)
		veins = maxf(veins, 1.0-smoothstep(width * 0.40, width, gap))
		collar = maxf(collar, 1.0-smoothstep(width, width * 1.7, gap))
	var margin := 1.0 - smoothstep(0.010, 0.091, minf(p.x, 1.0-p.x))
	margin = maxf(margin, smoothstep(0.90, 0.985, p.y))
	var smoky := Color("#a5aaa4").lerp(Color("#e3ddc6"), clampf(0.50 + 0.34 * smoke + 0.18 * scale_rows, 0.0, 1.0))
	var dust := old.lerp(smoky, 0.77 - 0.22 * margin)
	var glass := Color("#c5cfca").lerp(Color("#e0ddce"), 0.49 + 0.29 * smoke)
	var color := dust.lerp(glass, window)
	color = color.lerp(Color("#a09880"), maxf(collar * 0.46, lip))
	var rib := Color("#4b4843").lerp(Color("#79715b"), clampf(0.38 + 0.32 * scale_rows + 0.24 * smoke, 0.0, 1.0))
	color = color.lerp(rib, veins)
	var grain_value := 1.0 + (0.018 + 0.035 * margin) * fleck * (1.0-window)
	color.r *= grain_value
	color.g *= grain_value
	color.b *= grain_value
	var powdered := native_alpha + 0.086 * margin + 0.042 * scale_rows
	color.a = lerpf(lerpf(powdered, 0.093 + 0.032 * smoke, window), 0.915, veins)
	return color


func _cell_distance(p: Vector2, polygon: Array) -> float:
	# Positive on the unscaled side of all the binding lines.
	var distance := INF
	for i in polygon.size():
		var a: Vector2 = polygon[i]
		var b: Vector2 = polygon[(i + 1) % polygon.size()]
		var side := b - a
		distance = minf(distance, side.cross(p - a) / side.length())
	return distance
