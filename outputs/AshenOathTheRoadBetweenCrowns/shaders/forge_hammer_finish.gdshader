shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D finish_atlas : source_color, filter_linear_mipmap, repeat_disable;
// Haft, leather winding, iron head, iron collar.
uniform int part = 0;
varying vec3 fitted_point;
varying vec3 fitted_normal;

void vertex() {
	fitted_point = VERTEX;
	fitted_normal = NORMAL;
}

void fragment() {
	vec2 cell = vec2(0.0);
	vec2 point = vec2(UV.x, fitted_point.y / 0.34 + 0.5);
	if (part == 1) {
		cell = vec2(1.0, 0.0);
		point.y = fitted_point.y / 0.13 + 0.5;
	} else if (part == 2) {
		// Project along the flat forged planes, including their chamfers.
		vec3 face = abs(normalize(fitted_normal));
		vec3 p = fitted_point / vec3(0.17, 0.07, 0.065);
		if (face.x >= max(face.y, face.z)) {
			cell = vec2(0.0, 1.0);
			point = vec2(p.z * sign(fitted_normal.x), p.y) + 0.5;
		} else {
			cell = vec2(1.0);
			point = vec2(p.x, face.y > face.z ? p.z : p.y) + 0.5;
		}
	} else if (part == 3) {
		cell = vec2(1.0);
		point.y = fitted_point.y / 0.025 + 0.5;
	}
	vec2 atlas_uv = (cell * 256.0 + 4.5 + clamp(point, vec2(0.0), vec2(1.0)) * 247.0) / 512.0;
	vec4 finish = texture(finish_atlas, atlas_uv);
	ALBEDO = finish.rgb;
	ROUGHNESS = finish.a;
	METALLIC = part >= 2 ? 0.72 : 0.0;
}
