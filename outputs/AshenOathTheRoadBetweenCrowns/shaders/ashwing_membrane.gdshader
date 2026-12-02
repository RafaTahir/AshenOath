shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://shaders/monster_pigment_common.gdshaderinc"

uniform vec4 healed_hide : source_color = vec4(0.59, 0.42, 0.33, 1.0);
uniform vec4 fold_shadow : source_color = vec4(0.25, 0.19, 0.16, 1.0);

void fragment() {
	#include "res://shaders/monster_pigment_surface.gdshaderinc"
	// The shared throat tile also falls here, but only the distal membrane
	// has points along either healed cut. An unmodified rig has zero UV2.
	if (authored_uv.x >= 0.5 && authored_uv.x < 0.75 && authored_uv.y < 0.5 && UV2.x > 0.001) {
		vec2 skin = UV2 * vec2(9.0, 4.0) - vec2(4.5, 2.0);
		bool long_tear = skin.x > 0.0;
		float travel = long_tear ? (skin.y + 1.42) / 0.94 : (skin.y + 1.63) / 0.57;
		float t = clamp(travel, 0.0, 1.0);
		// One long, pulled repair crosses a flight panel. The opposite wing
		// has a shorter, older split with a rounded dogleg near its edge.
		float path = long_tear ? 2.70 + 0.28 * t - 0.071 * sin(6.4 * t)
				: -2.46 - 0.16 * t + 0.039 * sin(5.0 * t);
		float across = skin.x - path;
		float aa = clamp(fwidth(across), 0.002, 0.050);
		float width = mix(long_tear ? 0.066 : 0.042, 0.008, t);
		float length_mask = smoothstep(-0.035, 0.035, travel)
				* (1.0 - smoothstep(0.82, 1.0, travel));
		float bank = 1.0 - smoothstep(0.15 * width, width + aa, abs(across));
		float lip = 1.0 - smoothstep(0.0, width * 0.43 + aa, abs(across - width * 0.34));
		float crease = 1.0 - smoothstep(0.0, width * 0.40 + aa, abs(across + width * 0.20));
		float pleats = 0.5 + 0.5 * cos(38.0 * t + 17.0 * abs(across) + 1.5 * sin(7.0 * t));
		float drawn = (1.0 - smoothstep(0.015, width * 2.9 + aa, abs(across)))
				* bank * pleats * length_mask;
		ALBEDO = mix(ALBEDO, healed_hide.rgb, length_mask * (0.53 * bank + 0.24 * lip));
		ALBEDO = mix(ALBEDO, fold_shadow.rgb, length_mask * 0.36 * crease);
		ALBEDO *= 1.0 - 0.11 * drawn;
		ROUGHNESS = mix(ROUGHNESS, 0.58, length_mask * bank * 0.72);
	}
}
