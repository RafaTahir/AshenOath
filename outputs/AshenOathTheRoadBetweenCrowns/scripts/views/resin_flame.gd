extends RefCounted

## The post and the iron basket are fixed. Only the fuel bed belongs to
## the world prop's moving part, so extinguishing it also hides its light.
static func basket(library:Node) -> MeshInstance3D:
	const KEY:="torch/resin"
	if not library.material_cache.has(KEY):
		var shader:=Shader.new()
		shader.code=CODE
		var material:=ShaderMaterial.new()
		material.shader=shader
		preload("res://scripts/views/forest_finishes.gd").cloth_or_tree(material)
		library.material_cache[KEY]=material
	var flame:=MeshInstance3D.new()
	flame.mesh=load("res://assets/grounded/rush_flame.res") as Mesh
	flame.material_override=library.material_cache[KEY]
	flame.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flame.visibility_range_end=42.
	flame.extra_cull_margin=.12
	return flame

const CODE:="""
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform float wind=1.;
varying float height;
void vertex() {
	vec3 anchor=MODEL_MATRIX[3].xyz;
	float phase=dot(anchor.xz,vec2(.84,.94));
	float t=TIME*5.2+phase;
	height=smoothstep(-.02,.315,VERTEX.y);
	float pulse=.64*sin(t*1.67+VERTEX.x*16.)+.36*sin(t);
	VERTEX.xz+=wind*height*vec2(.063*pulse,.037*sin(t*.93));
	VERTEX.y+=wind*height*(.042*sin(t*.92)+.027*sin(t*2.+VERTEX.z*15.));
}
void fragment() {
	ALBEDO=mix(vec3(1.,.81,.45),COLOR.rgb, .55+.45*height);
	ALBEDO=mix(ALBEDO,vec3(.90,.30,.067),height*height*.74);
}
"""
