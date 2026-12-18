extends RefCounted

const Wind = preload("res://scripts/views/forest_finishes.gd")

static func leaves(tint:Color) -> ShaderMaterial:
	var source:=Shader.new()
	source.code="""
shader_type spatial;
render_mode cull_disabled;
uniform vec4 tone : source_color = vec4(1.0);
uniform sampler2D cluster : source_color, repeat_disable, filter_linear_mipmap;
uniform float wind=1.0;
varying vec3 face;
void vertex(){
	vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float swell=dot(p.xz,vec2(.42,.51));
	float crown=clamp(VERTEX.y*.11,.06,1.);
	VERTEX.x+=wind*(sin(swell+TIME*.79)+.22*cos(swell*2.+TIME*1.8))*.14*crown;
	VERTEX.y+=wind*sin(swell*1.5+TIME*1.28)*.044*crown;
	// Spatial vertex colour arrives in linear on Forward+, in sRGB on
	// Compatibility. These are untagged vertex samples on the Web target.
	face=COLOR.rgb*tone.rgb*(.78+.14*sin(swell)+.09*crown);
	if (OUTPUT_IS_SRGB) { face*=vec3(.70,.75,.79); }
}
void fragment(){
	vec4 leaf=texture(cluster,UV);
	ALBEDO=face*(.82+leaf.r*.68);
	ALPHA=leaf.a;
	ALPHA_SCISSOR_THRESHOLD=.31;
	BACKLIGHT=ALBEDO*.16;
	ROUGHNESS=.94;
	SPECULAR=.1;
}
"""
	var result:=ShaderMaterial.new()
	result.shader=source
	result.set_shader_parameter("cluster",load("res://assets_external/environment/forest/Leaves_TwistedTree_C.png"))
	result.set_shader_parameter("tone",tint)
	Wind.cloth_or_tree(result)
	return result

static func pool(tint: Color) -> ShaderMaterial:
	var source:=Shader.new()
	source.code="""
shader_type spatial;
render_mode unshaded,depth_draw_never,cull_disabled,blend_mix;
uniform vec4 tone: source_color;
uniform float wind=1.;
varying vec2 here;
void vertex() {
	here=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}
void fragment() {
	float flow=sin(here.x*1.17+TIME*.25*wind)+.51*sin(here.y*.89+here.x*2.1-TIME*.52*wind);
	vec2 w=UV*2.-1.;
	w.y+=flow*.13;
	float veil=1.-smoothstep(.02,.99,dot(w,w));
	ALBEDO=mix(tone.rgb,vec3(.32,.37,.36),.37);
	ALPHA=tone.a*veil*clamp(.59+flow*.32,.17,.96);
}
"""
	var result:=ShaderMaterial.new()
	result.shader=source
	result.set_shader_parameter("tone",tint)
	Wind.cloth_or_tree(result)
	return result
