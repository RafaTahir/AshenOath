shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform float charge = 0.0;
uniform float drift = 0.0;
varying float curl;
varying float plane;

void vertex() {
	float tail = UV.y;
	curl = UV2.x;
	plane = UV2.y;
	float side = curl < 0.5 ? -1.0 : 1.0;
	VERTEX *= mix(0.35, 1.0, charge);
	VERTEX.x += side * 0.018 * tail * sin(8.0 * tail - 2.9 * drift + curl);
	VERTEX.z += 0.018 * tail * sin(9.0 * tail - 4.2 * drift + 3.0 * curl);
}

void fragment() {
	float t = UV.y;
	float fold = sin(9.0*t - 3.2*drift + 3.7*curl);
	float cross_section = abs(2.0*UV.x - 1.0 + 0.28*fold*t);
	float rim = 1.0 - smoothstep(0.18, 0.99, cross_section);
	float tip = 1.0 - smoothstep(0.47, 1.0, t);
	float soot = 0.5 + 0.5*sin(12.0*t + 1.4*fold - 4.1*drift + curl);
	ALBEDO = mix(vec3(0.105, 0.086, 0.071), vec3(0.39, 0.35, 0.29), 0.29 + 0.40*t + 0.19*soot);
	ALPHA = rim * tip * smoothstep(0.0, 0.045, t) * mix(0.26, 0.51, soot)
			* smoothstep(0.15, 0.78, charge) * mix(1.0, 0.73, plane);
}
