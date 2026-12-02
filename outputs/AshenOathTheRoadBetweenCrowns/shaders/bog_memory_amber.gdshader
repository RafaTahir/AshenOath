shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://shaders/monster_pigment_common.gdshaderinc"

uniform bool loose_stone = false;
uniform float exposure_light : hint_range(0.0, 1.0) = 0.0;
uniform vec4 resin : source_color = vec4(0.63, 0.36, 0.13, 1.0);
uniform vec4 honey : source_color = vec4(0.91, 0.66, 0.30, 1.0);
uniform vec4 peat : source_color = vec4(0.32, 0.21, 0.12, 1.0);
varying vec3 stone_position;

void vertex() {
	stone_position = VERTEX;
}

void fragment() {
	vec2 face;
	float front = 1.0;
	float native_shade = 1.0;
	if (loose_stone) {
		// The nine-sided dropped stone has a full back and a flattened face.
		face = vec2(-stone_position.x / 0.13, stone_position.y / 0.115);
		front = smoothstep(-0.055, 0.055, stone_position.z);
		ROUGHNESS = 0.56;
		SPECULAR = 0.48;
		METALLIC = 0.0;
		NORMAL_MAP = vec3(0.5, 0.5, 1.0);
		NORMAL_MAP_DEPTH = 1.0;
	} else {
		#include "res://shaders/monster_pigment_surface.gdshaderinc"
		// The chest piece occupies a 5% island inside the original skin atlas.
		face = (UV - vec2(0.12756, 0.45074)) / vec2(0.02514, 0.02164);
		native_shade = 0.83 + 0.31 * max(ALBEDO.r, max(ALBEDO.g, ALBEDO.b));
	}

	// A cloudy flow bed folds over once and pinches into a narrow clear lip.
	float fold = face.y + 0.28 * face.x - 0.20 * cos(3.0 * face.x + 0.35);
	float aa = clamp(fwidth(fold), 0.009, 0.18);
	float bed = smoothstep(-0.37 - aa, -0.11 + aa, fold)
			* (1.0 - smoothstep(0.035 - aa, 0.15 + aa, fold));
	float lip = 1.0 - smoothstep(0.025, 0.085 + aa, abs(fold - 0.12));
	float rind = smoothstep(0.66, 1.18, length(face * vec2(0.90, 0.96)));
	vec3 tone = mix(resin.rgb, peat.rgb, 0.46 * rind);
	tone = mix(tone, honey.rgb, 0.44 * bed + 0.53 * lip);

	// Two unequal splinters of peat interrupt the flow on its front face.
	vec2 sliver = face - vec2(0.23, -0.10);
	float long_axis = dot(sliver, vec2(0.84, 0.54));
	float short_axis = dot(sliver, vec2(-0.54, 0.84));
	float shard = abs(long_axis) / 0.23 + abs(short_axis + 0.4 * long_axis * long_axis) / 0.064;
	vec2 flake = face - vec2(-0.14, -0.29);
	float chip = abs(flake.x) / 0.074 + abs(flake.y - 0.36 * flake.x) / 0.043;
	float inclusion = front * (1.0 - smoothstep(0.69, 1.10 + 3.0 * aa, min(shard, chip)));
	ALBEDO = mix(tone, peat.rgb, 0.89 * inclusion) * native_shade;
	// Exposure lights the clear lip without washing the dark flecks out.
	EMISSION = mix(resin.rgb, honey.rgb, lip) * exposure_light
			* (0.43 + 0.41 * bed + 0.38 * lip) * (1.0 - 0.87 * inclusion);
}
