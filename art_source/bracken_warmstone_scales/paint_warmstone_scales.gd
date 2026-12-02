extends SceneTree

## Bracken's prepared body has one native surface. Eye, skin, horn, socket and
## plate islands each reuse a particular tile of the existing recovery atlas.
const SOURCE := "res://assets_external/design_pack_v1/creatures/textures/color_2351fb05d815755187e1a70726f00e6e7acbee0bf59aa636016bb11b4b7cf453.png"
const OUTPUT := "res://assets/companions/bracken_warmstone_scales.res"

const SLATE := Color("#484a45")
const PLATE_CROWN := Color("#66665a")
const WORN_EDGE := Color("#a49b83")
const UMBER := Color("#74553e")
const FIRED_CLAY := Color("#ab754f")
const SOFT_SCALE := Color("#bb9269")
const HORN := Color("#b6a383")
const SOCKET := Color("#312b24")
const LIMBUS := Color("#785024")
const IRIS := Color("#ce9d4b")
const HONEY := Color("#edc980")

var grain := FastNoiseLite.new()


func _initialize() -> void:
	var atlas := Image.load_from_file(ProjectSettings.globalize_path(SOURCE))
	if atlas == null or atlas.is_empty():
		push_error("Bracken requires the Hearthscale recovery atlas.")
		quit(1)
		return
	grain.seed = 2279
	grain.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	grain.fractal_type = FastNoiseLite.FRACTAL_NONE
	grain.frequency = 1.0
	var width := atlas.get_width() / 4
	var height := atlas.get_height() / 2
	for tile in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1)]:
		for row in height:
			var v := clampf(((row + 0.5) / height - 0.02) / 0.96, 0.0, 1.0)
			for col in width:
				var u := clampf(((col + 0.5) / width - 0.02) / 0.96, 0.0, 1.0)
				var x: int = tile.x * width + col
				var y: int = tile.y * height + row
				var original := atlas.get_pixel(x, y)
				var paint: Color
				if tile.y == 0:
					paint = _plate(u, v)
				else:
					match tile.x:
						0: paint = _skin(u, v)
						1: paint = HORN.lerp(original, 0.58)
						2: paint = _iris(u, v)
						3: paint = SOCKET.lerp(original, 0.22).darkened(0.16)
				# Keep the source relief and its existing alpha as the underpaint.
				paint *= 0.94 + 0.12 * original.get_luminance()
				paint.a = original.a
				atlas.set_pixel(x, y, paint)

	var polish := Image.create(128, 128, false, Image.FORMAT_RGB8)
	polish.fill(Color.WHITE)
	for y in 128:
		for x in 128:
			var tile := Vector2i(x / 32, y / 64)
			var weight := 1.0
			if tile == Vector2i(2, 1):
				weight = 0.40
			elif tile == Vector2i(3, 1):
				weight = 0.72
			elif tile == Vector2i(0, 0):
				weight = 0.89 + 0.09 * grain.get_noise_2d(x * 0.22, y * 0.22)
			polish.set_pixel(x, y, Color(weight, weight, weight))
	var finish := StandardMaterial3D.new()
	finish.resource_name = "Bracken — brown-gold irises, fired clay and worn mineral scales"
	finish.albedo_texture = _bake(atlas)
	finish.roughness_texture = _bake(polish)
	finish.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	var error := ResourceSaver.save(finish, OUTPUT, ResourceSaver.FLAG_COMPRESS)
	if error != OK:
		push_error(error_string(error))
	quit(0 if error == OK else 1)


func _bake(image: Image) -> PortableCompressedTexture2D:
	image.generate_mipmaps()
	var baked := PortableCompressedTexture2D.new()
	baked.set_keep_compressed_buffer(true)
	baked.create_from_image(image, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	return baked


func _plate(u: float, v: float) -> Color:
	# In the plate island v runs from the tailward overlap to the raised front
	# rim. The cutoff follows the physical rounded end of each existing plate.
	var p := Vector2(u, v) * 1.9 - Vector2(0.94, 0.98)
	var bed := grain.get_noise_2d(p.x * 4.7, p.y * 4.7)
	var grit := grain.get_noise_2d(p.x * 60.0, p.y * 60.0)
	var rim := p.length() + bed * 0.038 + grit * 0.012
	var crown := SLATE.lerp(PLATE_CROWN, clampf(0.38 + 0.36 * bed + 0.18 * v, 0.0, 1.0))
	var layer := 1.0 - smoothstep(0.012, 0.051, absf(rim - 0.77))
	var scuff := smoothstep(0.76, 0.88, rim) * (1.0 - smoothstep(0.91, 1.0, rim))
	var leading := smoothstep(-0.30, 0.66, p.y)
	var wear := (0.11 * layer + scuff * (0.21 + 0.32 * leading)) * (0.75 + 0.28 * grit)
	var stone := crown.lerp(WORN_EDGE, clampf(wear, 0.0, 0.68))
	stone *= 0.99 + 0.065 * grit - 0.17 * smoothstep(0.95, 1.09, rim)
	return stone


func _skin(u: float, v: float) -> Color:
	# Draw small rounded scutes in the soft skin between its larger native
	# plates. A periodic U keeps the rows joined around each limb and lid.
	var angle := TAU * u
	var broad := grain.get_noise_3d(2.4 * cos(angle), 2.4 * sin(angle), v * 6.8)
	var grit := grain.get_noise_3d(19.0 * cos(angle), 19.0 * sin(angle), v * 51.0)
	var row := v * 19.0 + broad * 0.20
	var column := u * 23.0 + 0.5 * posmod(floori(row), 2) + broad * 0.19
	var from_center := Vector2(fract_unit(column), fract_unit(row))
	var border := pow(absf(from_center.x), 2.7) + pow(absf(from_center.y), 2.25)
	var scale_top := 1.0 - smoothstep(0.73, 1.10, border)
	var lip := (1.0 - smoothstep(0.07, 0.32, absf(border - 0.71))) * smoothstep(-0.13, 0.76, from_center.y)
	var pigment := clampf(0.42 + 0.44 * broad + 0.16 * sin(TAU * (v * 2.1 + 0.12 * sin(angle))), 0.0, 1.0)
	var clay := UMBER.lerp(FIRED_CLAY, pigment)
	clay = clay.lerp(SOFT_SCALE, (0.095 + 0.06 * grit) * scale_top + 0.10 * lip)
	clay *= 0.95 + 0.08 * scale_top + 0.04 * grit
	return clay


func fract_unit(value: float) -> float:
	return 2.0 * fposmod(value, 1.0) - 1.0


func _iris(u: float, v: float) -> Color:
	# Each built-in iris is a lens. Its longitude wraps around the pupil;
	# V=.5 is the limbus, increasing V crosses the face under the real pupil.
	var a := TAU * u
	var facing := smoothstep(0.43, 0.81, v)
	var fibres := sin(27.0 * a + 4.0 * sin(3.0 * a) + 1.4 * sin(v * 7.5))
	var spokes := smoothstep(0.04, 0.93, fibres) * (0.77 + 0.23 * cos(7.0 * a))
	var warmth := clampf(0.46 + 0.35 * facing + 0.13 * sin(5.0 * a) + 0.07 * fibres, 0.0, 1.0)
	var color := LIMBUS.lerp(IRIS, warmth)
	return color.lerp(HONEY, facing * (0.23 + 0.34 * spokes))
