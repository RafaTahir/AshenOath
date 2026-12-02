extends SceneTree

## Repaint just the existing FittedWorkApron UV island in Nessa's C11 clothing
## atlas. Godot/glTF UVs run top to bottom. The braid uses a different row.
const SOURCE := "res://assets_external/design_pack_v1/humans/textures/color_79538f82019fcf2377ff900ba856822f4c67fce9760d470f3a5d64a4ec8e7c4e.png"
const FINISHED := "res://assets/characters/nessa_flour_canvas.res"
const OAT := Color("#bfaf8c")
const FLOUR := Color("#eee3ca")
const INDIGO := Color("#485867")
const FADED_BLUE := Color("#819098")
const SELVEDGE := Color("#d1bf99")
const FINGER_LENGTHS := [0.125, 0.165, 0.145, 0.097]
var fibres := FastNoiseLite.new()


func _initialize() -> void:
	var atlas := Image.load_from_file(ProjectSettings.globalize_path(SOURCE))
	if atlas == null or atlas.is_empty():
		push_error("Nessa's authored clothing atlas is missing.")
		quit(1)
		return
	fibres.seed = 12577
	fibres.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fibres.frequency = 1.0
	fibres.fractal_type = FastNoiseLite.FRACTAL_NONE
	var width := atlas.get_width()
	var height := atlas.get_height()
	# The last two percent on each side of the tile is its mip-safe gutter.
	for y in range(height / 2, height):
		for x in range(width / 4, width / 2):
			var u := clampf(((float(x) + 0.5) / width - 0.255) / 0.240, 0, 1)
			var v := clampf(((float(y) + 0.5) / height - 0.510) / 0.480, 0, 1)
			atlas.set_pixel(x, y, paint(u, v, atlas.get_pixel(x, y)))
	if atlas.generate_mipmaps() != OK:
		push_error("Could not bake Nessa's apron mip levels.")
		quit(1)
		return
	var texture := PortableCompressedTexture2D.new()
	texture.set_keep_compressed_buffer(true)
	texture.create_from_image(atlas, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	texture.resource_name = "Nessa • flour-wiped canvas and indigo binding"
	var err := ResourceSaver.save(texture, FINISHED, ResourceSaver.FLAG_COMPRESS)
	if err != OK: push_error("Could not save Nessa's flour canvas, " + error_string(err))
	quit(0 if err == OK else 1)


func paint(u: float, v: float, original: Color) -> Color:
	var span := lerpf(0.270, 0.410, smoothstep(0.0, 0.42, v))
	var at := Vector2((u - 0.5) * span, v * 1.09)
	var mottling := fibres.get_noise_2dv(at * 37.0)
	var fleck := fibres.get_noise_2dv(at * 441.0 + Vector2(18,38))
	var loom := sin(TAU * at.x / 0.0071) * cos(TAU * at.y / 0.008)
	var canvas := original.lerp(OAT, 0.70)
	var value := 0.98 + 0.13 * (original.get_luminance() - 0.45) + mottling * 0.048 + loom * 0.023
	canvas = canvas * value

	# Worn indigo tablet tape turns around the actual bib and both long edges.
	# Running herringbone threads reverse sides regularly along the tape.
	var side := minf(u, 1.0-u) * span
	var lower := (1.0-v) * 1.09
	var top := v * 1.09
	var edge := minf(side, minf(top, lower))
	var along := at.y if side < minf(top, lower) else u * span
	var tape_width := 0.013 + 0.0005 * mottling
	var ink := 1.0 - smoothstep(tape_width-0.0007, tape_width+0.0007, edge)
	if ink > 0.0:
		var two_rails := 1.0 - smoothstep(0.0005, 0.0014, minf(absf(edge-0.0022), absf(edge-0.0104)))
		var inner := smoothstep(0.0028, 0.0045, edge) * (1.0-smoothstep(0.0085,0.0100,edge))
		var weave := pow(clampf(0.5+0.5*cos(TAU*along/0.0105 + absf(edge-0.0068)*660.0),0,1), 5.0)
		var tape := INDIGO.lerp(FADED_BLUE, 0.15 + 0.24*(1.0+mottling)/2.0)
		tape = tape.lerp(SELVEDGE, 0.58*two_rails + 0.39*weave*inner)
		canvas = canvas.lerp(tape, ink)
	var fold_line := 1.0 - smoothstep(0.0008, 0.0020, absf(edge - 0.018))
	canvas = canvas.darkened(0.105 * fold_line)

	# Two distinct contacts, not a pair of printed hand silhouettes. At the
	# apron flank one hand dragged downward, the other made a shorter wipe.
	var first := wipe(at - Vector2(-0.098, 0.435), -0.22, 1.0, 1.0)
	var second := wipe(at - Vector2(0.109, 0.319), 0.50, -1.0, 0.72)
	var dust := maxf(first, second * 0.83)
	# A low broken sifting haze collects in the weave below the older wipes.
	var falloff := exp(-pow((at.x+0.048)/0.145, 2.0) - pow((at.y-0.56)/0.15, 2.0))
	var grit := smoothstep(-0.03,0.45,fleck) * smoothstep(-0.19,0.34,mottling)
	dust += falloff*(0.055 + 0.085*grit)
	var transfer := clampf(dust * (0.80 + 0.27*fleck + 0.21*mottling + 0.065*loom), 0, 0.96)
	canvas = canvas.lerp(FLOUR, transfer)
	canvas.a = original.a
	return canvas


func wipe(offset: Vector2, angle: float, handed: float, size: float) -> float:
	var p := offset.rotated(angle)/size
	if absf(p.x)>0.104 or p.y < -0.082 or p.y > 0.214: return 0.0
	p.x *= handed
	var heel := exp(-pow((p.x+0.012-0.11*p.y)/0.038, 2.0)-pow((p.y+0.009)/0.039, 2.0))
	var heel_edge := exp(-pow((p.x+0.030+0.08*p.y)/0.013, 2.0)-pow((p.y-0.004)/0.031, 2.0))
	var dust := 0.66*heel + 0.17*heel_edge
	var thumb := segment_transfer(p, Vector2(-0.043,0.004), Vector2(-0.063,0.068), 0.011, 0.005)
	dust = maxf(dust, 0.58*thumb)
	for i in 4:
		var spread := (float(i)-1.5) * 0.017
		var start := Vector2(spread, 0.012 + 0.004*absf(i-1.5))
		var end := Vector2(spread*1.35 + 0.017, FINGER_LENGTHS[i])
		var trail := segment_transfer(p,start,end,0.0105-i*0.0005,0.0035)
		dust = maxf(dust, trail * (0.83 - 0.09 * i))
	return dust


func segment_transfer(p: Vector2, a: Vector2, b: Vector2, start_width: float, finish_width: float) -> float:
	var axis := b-a
	var t := clampf((p-a).dot(axis)/axis.length_squared(),0,1)
	var center := a.lerp(b,t)
	center.x += 0.008*sin(PI*t)
	var radius := lerpf(start_width,finish_width,t)
	var soft := exp(-0.75 * p.distance_squared_to(center)/(radius*radius))
	return soft * (1.0-smoothstep(0.48,1.0,t))
