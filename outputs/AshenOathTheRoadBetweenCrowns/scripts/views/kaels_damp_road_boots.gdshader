shader_type spatial;
render_mode depth_draw_never, cull_back;

uniform sampler2D leather : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec2 leather_scale = vec2(1.0);
uniform vec2 leather_offset = vec2(0.0);
uniform float original_roughness = 0.88;

void fragment() {
	float side = step(0.5, UV2.x);
	float lengthwise = UV2.x - side;
	float height = UV2.y;
	float grain = sin(31.0 * lengthwise + 1.3 * side)
	        + 0.33 * sin(93.0 * lengthwise - 2.1 * side);
	float line = mix(0.064, 0.084, 1.0 - smoothstep(-0.10, 0.05, lengthwise))
	        + grain * 0.011 + side * 0.006;
	float soaked = 1.0 - smoothstep(line - 0.020, line + 0.013, height);
	soaked *= smoothstep(0.006, 0.019, height);
	if (soaked < 0.012) discard;
	vec3 hide = texture(leather, UV * leather_scale + leather_offset).rgb * tint.rgb;
	ALBEDO = hide * mix(0.93, 0.51, soaked);
	ROUGHNESS = mix(original_roughness, max(0.40, original_roughness * 0.62), soaked);
	SPECULAR = 0.34;
	ALPHA = soaked * 0.90;
}
