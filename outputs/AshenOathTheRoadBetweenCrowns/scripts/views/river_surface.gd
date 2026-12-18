extends RefCounted

static func material_for(wychwood: bool) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	var shader := Shader.new()
	var memory_define := "#define WYCHWOOD_WATER\n" if wychwood else ""
	shader.code = "shader_type spatial;\n" + memory_define + """
render_mode blend_mix, depth_draw_opaque, cull_back;
uniform vec4 deep_color : source_color = vec4(0.018, 0.075, 0.100, 0.96);
uniform vec4 shallow_color : source_color = vec4(0.045, 0.180, 0.215, 0.92);
uniform vec4 foam_color : source_color = vec4(0.32, 0.58, 0.52, 0.64);
uniform float flow_speed = 0.62;
uniform float river_time = 0.0;
#ifdef WYCHWOOD_WATER
uniform sampler2D boy_in_water : filter_linear_mipmap, repeat_disable;
uniform vec2 memory_centre = vec2(0.0);
uniform vec2 memory_size = vec2(1.0);
uniform float memory_light = 0.0;
uniform bool quiet_water = false;
#endif
varying vec2 river_position;

void vertex() {
	river_position = VERTEX.xz;
	float flow = river_time * flow_speed;
	float wave_a = sin((VERTEX.x - flow) * 0.44 + sin(VERTEX.z * 3.2) * 0.7);
	float wave_b = sin((VERTEX.x - flow) * 1.08 + VERTEX.z * 4.0);
	VERTEX.y += wave_a * 0.020 + wave_b * 0.009;
}

void fragment() {
	vec2 flow_uv = river_position - vec2(river_time * flow_speed, 0.0);
	float bank_distance = min(UV.y, 1.0 - UV.y);
	float shore = 1.0 - smoothstep(0.0, 0.22, bank_distance);
	float depth = smoothstep(0.0, 0.48, bank_distance);
	float current_a = sin(flow_uv.x * 3.2 + sin(flow_uv.y * 4.0) * 0.8) * 0.5 + 0.5;
	float current_b = sin(flow_uv.x * 7.4 + flow_uv.y * 6.0 + sin(flow_uv.y * 2.5) * 1.4) * 0.5 + 0.5;
	float crossflow = sin(flow_uv.x*12.3+cos(flow_uv.y*16.3)+sin(flow_uv.x*4.2-flow_uv.y*9.0)*2.1);
	float riffle = sin(flow_uv.y*38.0 + crossflow*1.4 + sin(flow_uv.x*9.0));
	float current = mix(current_a, current_b, 0.47)*.66 + crossflow*.16 + riffle*.045;
	float broken_ripple = sin(flow_uv.x * 5.8 + flow_uv.y * 7.0 + sin(flow_uv.x * 1.7 + flow_uv.y * 4.0) * 2.0);
	float ripple = smoothstep(0.78, 0.98, broken_ripple * 0.5 + 0.5);
	float foam = shore * smoothstep(0.62, 0.90, current);
	vec3 water = mix(shallow_color.rgb, deep_color.rgb, depth * 0.88);
	water = mix(water,vec3(.050,.123,.092),.32);
	water += current*vec3(.015,.029,.019) + ripple*max(0.0,riffle+.13)*vec3(.039,.055,.044);
	float shade=1.0-smoothstep(2.34,3.94,abs(river_position.x));
	water *= (1.0-.32*shade-.14*shore);
#ifdef WYCHWOOD_WATER
	if (memory_light > 0.0) {
		vec2 portrait = vec2(0.5) - (river_position - memory_centre) / memory_size;
		if (all(greaterThan(portrait, vec2(0.0))) && all(lessThan(portrait, vec2(1.0)))) {
			float phase = quiet_water ? 0.65 : river_time * 0.58;
			float bend = sin(portrait.y * 29.0 + phase) + 0.31 * sin(portrait.y * 78.0 - phase);
			portrait.x += bend * 0.015;
			vec4 impression = texture(boy_in_water, portrait);
			float light = dot(impression.rgb, vec3(0.24, 0.61, 0.15));
			float wave = sin(portrait.y * 62.0 + phase + 1.4 * sin(portrait.x * 6.0));
			float breaks = 0.47 + 0.53 * smoothstep(-0.76, 0.43, wave);
			vec3 glint = mix(water * 0.46, vec3(0.33, 0.42, 0.38), light);
			water = mix(water, glint, impression.a * memory_light * breaks);
		}
	}
#endif
	ALBEDO = mix(water, foam_color.rgb, foam * 0.32);
	ROUGHNESS = mix(0.44, 0.26, depth);
	METALLIC = 0.02;
	ALPHA = mix(shallow_color.a, deep_color.a, depth);
	vec3 ripple_normal = normalize(vec3((current_a - 0.5) * 0.111 + crossflow*.049, (current_b - 0.5) * 0.083 + riffle*.057, 1.0));
	NORMAL_MAP = ripple_normal * 0.5 + 0.5;
}
"""
	material.shader = shader
	return material
