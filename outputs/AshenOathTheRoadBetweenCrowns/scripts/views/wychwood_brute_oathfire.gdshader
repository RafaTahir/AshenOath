shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform float extent = 0.0;
uniform float heat = 0.0;
uniform float opacity = 0.0;

void fragment() {
	float edge = 1.0 - smoothstep(0.40, 1.0, abs(UV.y * 2.0 - 1.0));
	float revealed = 1.0 - smoothstep(extent - 0.04, extent, UV.x);
	float tip = smoothstep(extent - 0.20, extent - 0.04, UV.x);
	vec3 charred = vec3(0.082, 0.045, 0.027);
	vec3 fire = mix(vec3(0.055, 0.40, 0.78), vec3(0.44, 0.82, 0.97), tip * edge);
	ALBEDO = mix(charred, fire, heat);
	ALPHA = edge * revealed * opacity;
}
