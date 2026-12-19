vec2 authored_uv = UV * authored_uv_scale + authored_uv_offset;
vec4 texel = texture(authored_atlas, authored_uv) * authored_tint;
if (vertex_color_enabled) {
	texel *= COLOR;
}
ALBEDO = hand_painted_albedo ? texel.rgb : monster_pigment(texel.rgb);
if (anatomy_detail != 0 && pigment_strength > 0.0) {
	vec2 detail_uv = fract(authored_uv);
	if (anatomy_detail == 1) {
		ALBEDO = ghoulkin_hide_detail(ALBEDO, detail_uv);
	} else if (anatomy_detail == 2) {
		ALBEDO = stalker_hide_detail(ALBEDO, detail_uv);
	} else if (anatomy_detail == 3) {
		ALBEDO = raider_cord(ALBEDO, authored_uv);
	} else if (anatomy_detail == 4) {
		ALBEDO = brute_tusk(ALBEDO, authored_uv);
	} else if (anatomy_detail == 5) {
		ALBEDO = raider_woad_detail(ALBEDO, detail_uv);
	} else if (anatomy_detail == 6) {
		ALBEDO = brute_scar_detail(ALBEDO, detail_uv);
	}
}
ROUGHNESS = authored_roughness;
METALLIC = authored_metallic;
SPECULAR = authored_specular;
if (roughness_textured) {
	ROUGHNESS *= dot(texture(authored_roughness_map, authored_uv), roughness_channel);
}
if (metallic_textured) {
	METALLIC *= dot(texture(authored_metallic_map, authored_uv), metallic_channel);
}
if (!FRONT_FACING) {
	NORMAL = -NORMAL;
}
NORMAL_MAP = vec3(0.5, 0.5, 1.0);
NORMAL_MAP_DEPTH = 1.0;
if (normal_enabled) {
	NORMAL_MAP = texture(authored_normal, authored_uv).rgb;
	NORMAL_MAP_DEPTH = authored_normal_scale;
}
if (cuticle.z > 0.0) {
	// The lower half of these recovery atlases is cut into four strips.
	// The tiny lid, tooth and iris charts must keep their original finish.
	vec2 fine_uv = authored_uv * cuticle.xy;
	// The throat charts are narrower than the body chart. Their original
	// UVs, including the atlas boundaries, still select the same pigment.
	if (plate_layout > 0 && authored_uv.x >= 0.25 && authored_uv.x < 0.50 && authored_uv.y > 0.50) {
		fine_uv *= plate_layout == 1 ? vec2(.91, .54) : vec2(.63, .24);
	}
	if (plate_layout == 3 && authored_uv.y < 0.5) {
		fine_uv *= vec2(0.65, 3.0);
	}
	vec4 grain = texture(relief_tile, fine_uv);
	vec4 drift = texture(relief_tile, mat2(vec2(0.293, 0.125), vec2(-0.125, 0.293)) * fine_uv + vec2(0.31, 0.17));
	float coverage = 1.0;
	float outer = 1.0;
	if (plate_layout != 0) {
		if (authored_uv.y >= 0.50 && authored_uv.x >= 0.5) {
			coverage = 0.0;
		}
		if (plate_layout == 1 && authored_uv.x >= 0.25) {
			coverage *= 0.39;
		}
		if (plate_layout == 2 && authored_uv.y < 0.5) {
			outer = 0.38;
		}
	}
	float crest = (grain.b - 0.5) * 1.18 + (drift.b - 0.5) * 0.52;
	float flecks = smoothstep(0.50, 0.87, grain.a * 0.44 + drift.a * 0.56);
	float chalk = flecks * cuticle.w * outer * coverage;
	float wet = (0.5 - drift.a) * 0.21 + (grain.a - 0.5) * 0.13;
	float dye = cuticle.w * coverage;
	vec3 reflectance = mix(vec3(1.0), dust_tint.rgb, chalk);
	ALBEDO *= reflectance * max(0.30, 1.0 + (crest - 0.073) * dye);
	ROUGHNESS = clamp(mix(ROUGHNESS, dust_tint.w, coverage * 0.66) + wet * dye + chalk * 0.17, 0.03, 1.0);
	// Preserve the native normal in the character's tangent frame. Avoid
	// amplifying it at glancing angles or feeding invalid lengths to GLES.
	vec2 slope = (grain.rg - 0.5) + 0.53 * (drift.rg - 0.5);
	vec2 native_xy = (NORMAL_MAP.xy - 0.5);
	vec2 detail = native_xy + slope * cuticle.z * coverage / max(NORMAL_MAP_DEPTH, 0.08);
	NORMAL_MAP.xy = 0.5 + detail * inversesqrt(max(1.0, dot(detail, detail) * 4.02));
}
