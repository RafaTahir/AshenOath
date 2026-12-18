extends RefCounted

static func make(color: Color) -> ShaderMaterial:
	# The original three sculpted cloud forms carry their own height shading.
	# Fray their silhouette in object space to keep the skyline quiet when
	# the camera pans, with no screen-space pass or per-cloud noise texture.
	var shader:=Shader.new()
	shader.code="""
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back;
uniform vec4 weather : source_color = vec4(1.0);
varying vec3 puff;
void vertex() {
	puff=VERTEX;
}
float mote(vec2 cell) {
	vec3 q=fract(cell.xyx*vec3(.1031,.1013,.0973));
	q+=dot(q,q.yzx+29.81);
	return fract((q.x+q.y)*q.z);
}
float veil(vec2 p){
	vec2 z=floor(p);
	vec2 a=fract(p);
	a=a*a*(3.0-2.0*a);
	return mix(mix(mote(z),mote(z+vec2(1.,0.)),a.x),
		mix(mote(z+vec2(0.,1.)),mote(z+vec2(1.)),a.x),a.y);
}
void fragment() {
	vec2 p=vec2(puff.x+.35*puff.z,puff.y*1.3+.47*puff.z);
	float n=.59*veil(.98*p)+.27*veil(2.37*p)+.14*veil(6.22*p);
	float face=smoothstep(.02,.64,dot(normalize(NORMAL),VIEW));
	ALBEDO=weather.rgb*mix(vec3(.68,.76,.84),vec3(1.06,1.04,.99),COLOR.r*.8+n*.2);
	ALPHA=face*.56*smoothstep(.23,.78,n)*weather.a;
}
"""
	var material:=ShaderMaterial.new()
	material.shader=shader
	material.set_shader_parameter("weather",color)
	return material
