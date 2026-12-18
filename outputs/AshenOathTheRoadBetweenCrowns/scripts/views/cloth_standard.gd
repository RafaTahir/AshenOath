extends RefCounted

static func make(dye:Color) -> ShaderMaterial:
	var shader:=Shader.new()
	shader.code="""
shader_type spatial;
render_mode cull_disabled;
uniform vec4 tint : source_color=vec4(1.);
uniform float wind=1.0;
varying vec3 dye;
void vertex(){
	vec3 pivot=MODEL_MATRIX[3].xyz;
	float phase=dot(pivot.xz,vec2(.46,.78));
	float slack=UV.y*UV.y;
	float swell=phase-TIME*1.35+UV.y*5.1+UV.x*3.75;
	VERTEX.z+=wind*(sin(swell)*.115+sin(swell*1.7+.6)*.038)*slack;
	VERTEX.x+=.065*wind*sin(phase-TIME*.98+UV.y*3.8)*slack;
	VERTEX.y+=wind*(.013+.019*cos(swell))*slack;
	dye=COLOR.rgb*tint.rgb;
}
void fragment(){
	ALBEDO=dye;
	BACKLIGHT=ALBEDO*.09;
	ROUGHNESS=.92;
	SPECULAR=.14;
}
"""
	var mat:=ShaderMaterial.new()
	mat.shader=shader
	mat.set_shader_parameter("tint",dye)
	preload("res://scripts/views/forest_finishes.gd").cloth_or_tree(mat)
	return mat
