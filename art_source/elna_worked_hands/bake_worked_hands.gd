extends SceneTree

## Compile Elna's cropped, UV-fitted paint into a single actor-pack resource.
const OUT := "res://assets/characters/elna_worked_hands.res"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		quit(1)
		return
	var image := Image.load_from_file(args[0])
	if image == null or image.is_empty():
		quit(1)
		return
	image.generate_mipmaps()
	var texture := PortableCompressedTexture2D.new()
	texture.set_keep_compressed_buffer(true)
	texture.create_from_image(image, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	texture.resource_name = "Elna — dorsal knuckle folds, tendons and sun spots"
	var program := Shader.new()
	program.code = """
shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled, fog_disabled;
uniform sampler2D ink : filter_linear_mipmap, repeat_disable;
varying flat float chart;

void vertex() {
	chart = step(0.0, dot(cross(NORMAL, TANGENT), BINORMAL));
}

void fragment() {
	vec2 page = (UV - vec2(0.435, 0.070)) / vec2(0.345, 0.140);
	if (any(lessThan(page, vec2(0.0))) || any(greaterThan(page, vec2(1.0)))) {
		discard;
	}
	vec3 stain = texture(ink, vec2((page.x + chart) * 0.5, page.y)).rgb;
	if (min(stain.r, min(stain.g, stain.b)) > 0.997) {
		discard;
	}
	ALBEDO = stain;
	ALPHA = 1.0;
}
"""
	var finish := ShaderMaterial.new()
	finish.resource_name = "Elna — weathered hands"
	finish.shader = program
	finish.set_shader_parameter("ink", texture)
	var error := ResourceSaver.save(finish, OUT, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if error != OK:
		push_error(error_string(error))
	quit(0 if error == OK else 1)
