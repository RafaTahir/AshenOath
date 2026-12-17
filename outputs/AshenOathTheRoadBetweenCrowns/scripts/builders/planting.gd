extends RefCounted

## The plant mesh stays in its own small buffer. One instance stream per
## verge, with no tree colliders, navigation changes or simulation RNG draws.
const Foliage = preload("res://scripts/views/forest_finishes.gd")

static func clumps(parent:Node3D, patches:Array, tint:Color, cutoff:float=29.) -> void:
	var blades:=load("res://assets/grounded/buttercups.res") as ArrayMesh
	if blades==null: return
	var items:Array[Transform3D]=[]
	for strip:Array in patches:
		var a:Vector3=strip[0]
		var b:Vector3=strip[1]
		var across:Vector3=(b-a).cross(Vector3.UP).normalized()
		var count:=int(strip[2])
		for index in count:
			var t:=(float(index)+.5)/count
			var phase:=5.5*index+a.x*.27+a.z*.65
			var origin:=a.lerp(b,t)+across*(sin(phase)*.15+cos(phase*1.67)*.084)
			var scale_factor:float=float(strip[3])*(.74+.25*sin(phase*2.6))
			var basis:=Basis(Vector3.UP,phase)*Basis.from_scale(Vector3(1.36,.92+.28*cos(phase),1.18)*scale_factor)
			items.append(Transform3D(basis,origin))
	if items.is_empty():return
	var multi:=MultiMesh.new()
	multi.transform_format=MultiMesh.TRANSFORM_3D
	multi.mesh=blades
	multi.instance_count=items.size()
	for i in items.size(): multi.set_instance_transform(i,items[i])
	var patch:=MultiMeshInstance3D.new()
	patch.name="FloweringMargins"
	patch.multimesh=multi
	patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch.visibility_range_end=cutoff
	patch.visibility_range_end_margin=3.
	var finish:=ShaderMaterial.new()
	finish.shader=_shader()
	finish.set_shader_parameter("hue",tint)
	Foliage.cloth_or_tree(finish)
	patch.material_override=finish
	parent.add_child(patch)

static var _grass:Shader
static func _shader()->Shader:
	if _grass: return _grass
	_grass=Shader.new()
	_grass.code="""
shader_type spatial;
render_mode cull_disabled;
uniform float wind=1.0;
uniform vec3 hue:source_color;
void vertex(){
	vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float blade=max(VERTEX.y,0.0);
	VERTEX.x+=wind*blade*blade*(.31*sin(TIME*1.7+p.x*1.2+p.z)+.17*cos(TIME*3.7-p.x*2.7));
	NORMAL=normalize(mix(NORMAL,vec3(0.,1.,0.),.67));
}
void fragment(){
	ALBEDO=COLOR.rgb*hue;
	SPECULAR=.09;
	ROUGHNESS=.92;
}
"""
	return _grass

static func greyfen(layer:Node3D) -> void:
	var little:Array=[]
	for s:float in [-1.,1.]:
		little.append([Vector3(s*2.09,.011,-12.3),Vector3(s*2.05,.012,1.84),26,.98])
		little.append([Vector3(s*3.07,.012,7.2),Vector3(s*3.26,.01,13.2),12,.81])
		for dz:float in [2.38,6.69]:
			little.append([Vector3(s*3.12,.007,dz),Vector3(s*16.3,.004,dz),23,1.66])
		little.append([Vector3(5.6+s*2.38,.007,-2.61),Vector3(5.6+s*2.38,.007,.79),7,.95])
	little.append([Vector3(4.18,.007,-8.97),Vector3(8.63,.005,-9.203),12,1.52])
	little.append([Vector3(-6.68,.007,-5.2),Vector3(-7.57,.006,-1.25),11,1.17])
	little.append([Vector3(-2.52,.007,-4.7),Vector3(-2.863,.006,-1.29),8,1.24])
	clumps(layer,little,Color("bdc38e"),38.)
