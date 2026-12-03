shader_type spatial;
render_mode cull_disabled;

uniform sampler2D weave : source_color, repeat_enable, filter_linear_mipmap;
uniform vec4 wool : source_color = vec4(1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.96;
uniform vec3 hem;
uniform vec3 reach;
uniform float stretch : hint_range(0.0, 1.0) = 0.0;

// Only the outer corner of Pell's existing lap quilt answers her ankle.
// Its woven stripe, edge and original colour travel with the same vertices.
float ankle(vec3 p) {
	float side = smoothstep(hem.x - 0.22, hem.x, p.x);
	float along = (p.z - hem.z) / 0.116;
	return side * exp(-along * along) * smoothstep(0.4, 0.57, p.z);
}

void vertex() {
	float weight = ankle(VERTEX);
	float e = 0.0005;
	vec3 gradient = vec3(ankle(VERTEX + vec3(e,0.0,0.0))-ankle(VERTEX-vec3(e,0.0,0.0)),0.0,
		ankle(VERTEX+vec3(0.0,0.0,e))-ankle(VERTEX-vec3(0.0,0.0,e))) / (2.0*e);
	vec3 rise = vec3(0.0, 0.041, 0.0);
	// The heel lifts the body of the blanket. Its hem comes down onto the jaw.
	VERTEX += stretch * (reach * weight + rise * weight * (1.0-weight));
	vec3 slope = stretch * (reach + rise * (1.0 - 2.0*weight));
	mat3 jacobian = mat3(vec3(1.0,0.0,0.0)+slope*gradient.x, vec3(0.0,1.0,0.0), vec3(0.0,0.0,1.0)+slope*gradient.z);
	NORMAL = normalize(transpose(inverse(jacobian)) * NORMAL);
}

void fragment() {
	ALBEDO = wool.rgb * texture(weave, UV).rgb;
	ROUGHNESS = roughness;
	SPECULAR = 0.24;
}
