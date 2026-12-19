shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Rest-space charts go through skinning and shape-key playback unchanged.
// A single pass serves the fitted coats, veils and creature additions.
uniform sampler2D authored_atlas : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform sampler2D relief_tile : filter_linear_mipmap, repeat_enable;
uniform vec4 ground : source_color = vec4(1.0);
uniform vec4 wear = vec4(1.0,1.0,0.4,0.4);
uniform vec3 surface = vec3(0.74,0.28,0.);
uniform bool textured = true;
uniform bool has_colour = true;
uniform bool colour_is_srgb = true;
uniform bool fibre = false;
varying vec3 dye;

void vertex() {
	dye = ground.rgb;
	if (has_colour) {
		vec3 c = COLOR.rgb;
		if (colour_is_srgb && !OUTPUT_IS_SRGB) {
			c = mix(c / 12.92, pow((c + 0.055) / 1.055,vec3(2.4)), step(vec3(0.04045), c));
		}
		dye *= c;
	}
}

void fragment() {
	vec2 chart = UV * wear.xy;
	vec4 grain = texture(relief_tile, chart);
	vec4 patches = texture(relief_tile, mat2(vec2(.41,.16),vec2(-.16,.41)) * chart);
	vec3 original = dye;
	if (textured) {
		original *= texture(authored_atlas, UV).rgb;
	}
	vec2 micro = grain.rg - .5 + .54 * (patches.rg - .5);
	float worn = (grain.b - .5) * 1.14 + (patches.b - .5) * .64;
	float bloom = smoothstep(.43,.81,.52 * grain.a + .48 * patches.a);
	float finish = .1 * (patches.b - grain.a) + .14 * bloom;
	vec3 patina = vec3(1.12,1.09,.98);
	worn *= fibre ? .50 : .68;
	if (fibre) {
		// Paired diagonal threads die away before the weave goes subpixel.
		vec2 thread = chart * vec2(69.,72.);
		float clear = 1.0-smoothstep(.15,.48,max(fwidth(thread.x),fwidth(thread.y)));
		vec2 twill = sin(thread * 6.283185 + vec2(thread.y*.48, -thread.x*.37));
		worn += clear*.39*twill.x*twill.y;
		micro += twill * .095 * clear;
		patina = vec3(1.09,1.06,1.035);
	}
	ALBEDO = original * max(.32,1.0+(worn-.065)*wear.w) * mix(vec3(1.), patina, bloom*wear.w);
	ROUGHNESS = clamp(surface.x+finish*wear.w,.08,1.);
	SPECULAR = surface.y;
	METALLIC = surface.z;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	// Added forms do not store tangents. Recover them from the original
	// chart, suppressing the perturbation where a binding has zero area.
	vec3 dx=dFdx(VERTEX);
	vec3 dy=dFdy(VERTEX);
	vec3 across=cross(dy,NORMAL);
	vec3 down=cross(NORMAL,dx);
	vec2 u=dFdx(chart);
	vec2 v=dFdy(chart);
	vec3 tx=across*u.x+down*v.x;
	vec3 ty=across*u.y+down*v.y;
	float strength=wear.z*inversesqrt(max(max(dot(tx,tx),dot(ty,ty)),1.0e-12));
	NORMAL=normalize(NORMAL + (micro.x*tx-micro.y*ty)*strength);
}
