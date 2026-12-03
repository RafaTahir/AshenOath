shader_type spatial;
render_mode cull_disabled;

// On his back the eight shafts share one draw per surface. In his hand the
// same feather takes its colour and wear directly from the carried arrow.
uniform bool in_hand = false;
uniform vec4 hand_dye : source_color = vec4(1.0);
uniform float hand_wear = 0.0;
varying vec3 feather_colour;
varying float worn;

void vertex() {
	worn = in_hand ? hand_wear : INSTANCE_CUSTOM.r;
	feather_colour = in_hand ? hand_dye.rgb : COLOR.rgb;
	float variant = step(0.75,worn);
	float vane = UV2.x;
	float edge = smoothstep(0.12,1.0,UV.y);
	float nick = 1.0 - smoothstep(0.004,0.070,abs(UV.x-(0.30+0.20*variant+0.035*vane)));
	float split = 1.0 - smoothstep(0.003,0.047,abs(UV.x-(0.68-0.05*vane+0.10*variant)));
	float wear = step(0.25,worn)*smoothstep(0.02,0.17,UV.x)*(1.0-smoothstep(0.83,0.99,UV.x));
	// Rubbed-down barbs and two parted places close only the outer vane.
	// The rachis and its two waxed bindings retain their original shape.
	vec2 radial = normalize(VERTEX.xz);
	VERTEX.xz -= radial*edge*wear*(0.003+0.019*nick+0.012*split);
	VERTEX.y += edge*wear*split*0.003;
}

void fragment() {
	float fringe = sin(6.28318*(UV.x*16.0-UV.y*0.57+UV2.x*0.21));
	float detail = 1.0-smoothstep(0.012,0.055,fwidth(UV.x));
	float quill = 1.0-smoothstep(0.0,0.12,UV.y);
	float shade = 0.82+0.14*UV.y+0.043*fringe*detail;
	vec3 vane = feather_colour*shade;
	vane = mix(vane,feather_colour*1.13,0.18*step(0.25,worn)*UV.y);
	ALBEDO = mix(vane,feather_colour*0.66,quill*0.65);
	ROUGHNESS = 0.93;
}
