extends RefCounted

## Kept separate from the diagnostic mesh and its material fingerprint.
## All world loads use the same original leaf silhouette and the native timber.
static var _still:=false
static var _winds:Array[WeakRef]=[]

static func motion(reduce_motion:bool) -> void:
	_still=reduce_motion
	for i in range(_winds.size()-1,-1,-1):
		var mat:=_winds[i].get_ref() as ShaderMaterial
		if mat==null:
			_winds.remove_at(i)
		else:
			mat.set_shader_parameter("wind",0. if _still else 1.)

static func cloth_or_tree(material:ShaderMaterial) -> void:
	material.set_shader_parameter("wind",0. if _still else 1.)
	_winds.append(weakref(material))

static func dress(surface:String, base:StandardMaterial3D) -> Material:
	if surface.begins_with("Bark_"):
		base.albedo_texture=load("res://assets_external/textures/runtime/timber_albedo.jpg")
		base.albedo_color=Color("b6ada0")
		base.uv1_scale=Vector3(.79,.42,1.)
		base.roughness=.95
		return base
	var shader:=Shader.new()
	shader.code="""
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D twig: source_color, repeat_enable, filter_linear_mipmap;
uniform vec3 spring : source_color;
uniform vec3 shade : source_color;
uniform float wind = 1.0;
varying float sunward;
void vertex() {
	vec3 place=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	float mass=sin(place.x*1.92+place.z*1.27)*.5+.5;
	float phase=dot(place.xz,vec2(.37,.46));
	float h=clamp(VERTEX.y*.10,0.,1.);
	sunward=.57*mass+.18*sin(phase)+.31*h;
	VERTEX.x+=wind*h*(sin(TIME*.84+phase)*.086+sin(TIME*2.03+mass*3.1)*.025);
	VERTEX.z+=wind*h*cos(TIME*.95+phase)*.038;
}
void fragment() {
	// Silhouette uses the source alpha only. The TwistedTree atlas is red
	// throughout, so its luminance enriches the region's own leaf colours.
	vec4 cluster=texture(twig,UV);
	float cover=cluster.a;
	ALPHA=cover;
	ALPHA_SCISSOR_THRESHOLD=.315;
	ALBEDO=mix(shade,spring,clamp(sunward,.0,1.0))*(.86+cluster.r*.56);
	ROUGHNESS=.88;
	SPECULAR=.18;
	BACKLIGHT=ALBEDO*.12;
}
"""
	var leaf:=ShaderMaterial.new()
	leaf.shader=shader
	leaf.set_shader_parameter("twig",load("res://assets_external/environment/forest/Leaves_TwistedTree_C.png"))
	leaf.set_shader_parameter("spring",Color("4f612e") if "NormalTree" in surface else Color("466138"))
	leaf.set_shader_parameter("shade",Color("243721") if "NormalTree" in surface else Color("203128"))
	cloth_or_tree(leaf)
	return leaf

static func copse(mesh:ArrayMesh,tone:Color) -> void:
	var leaf:=dress("NormalTree",StandardMaterial3D.new()) as ShaderMaterial
	leaf.set_shader_parameter("spring",tone.lightened(.085))
	leaf.set_shader_parameter("shade",tone.darkened(.41))
	for i in mesh.get_surface_count():mesh.surface_set_material(i,leaf)

static func valley(ground: MeshInstance3D, mesh: ArrayMesh) -> void:
	# This is part of the same wooded valley visible behind the roofs. Its
	# original UVs already wrap, independently of the village road's UVs.
	for index in 2:
		var layer_mat:=mesh.surface_get_material(index).duplicate(false) as StandardMaterial3D
		layer_mat.albedo_color=Color("626f4b") if index==0 else Color("84725e")
		layer_mat.metallic=0.0
		layer_mat.metallic_specular=.12
		layer_mat.roughness=.96
		ground.set_surface_override_material(index,layer_mat)
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func has_authored_color(mesh: Mesh, surface_index: int, material: Material) -> bool:
	if not material is StandardMaterial3D or not (material as StandardMaterial3D).vertex_color_use_as_albedo:
		return false
	var arrays: Variant = mesh.surface_get_arrays(surface_index)
	if not arrays[Mesh.ARRAY_COLOR] is PackedColorArray:
		return false
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	if colors.size() != (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
		return false
	for color in colors:
		if color.r <= 0.85 or color.g <= 0.85 or color.b <= 0.85:
			return true
	return false
