shader_type spatial;
render_mode cull_disabled;

uniform vec4 pigment : source_color;
uniform float surface_roughness = 0.25;
uniform vec2 tilt = vec2(0.0);

void vertex() {
	// Apply the same plane to the water and its narrow line on the staves.
	VERTEX.y += dot(VERTEX.xz, tilt);
	NORMAL = normalize(vec3(NORMAL.x - NORMAL.y * tilt.x, NORMAL.y, NORMAL.z - NORMAL.y * tilt.y));
}

void fragment() {
	ALBEDO = pigment.rgb;
	ROUGHNESS = surface_roughness;
}
