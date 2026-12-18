extends RefCounted

## Motion belongs to the real wheel. No TIME uniform, timer or new story flags.
## The wet bed stays visible when the saved decision closes the watercourse.
static func fit(context:ZoneBuildContext,house:Node3D) -> void:
	var pivot:=house.get_node_or_null("AshMillWaterwheel") as MeshInstance3D
	if pivot==null:
		push_error("Missing waterwheel pivot")
		return
	context.dress_structure(pivot,"mill_pinions")
	var race:=MeshInstance3D.new()
	race.name="MillRace"
	var water:=PlaneMesh.new()
	water.size=Vector2(.95,4.13)
	race.mesh=water
	race.position=Vector3(-4.758,.085,1.78)
	race.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	race.material_override=_water()
	house.add_child(race)
	context.make_collision_box("WestWheelRace",Vector3(-10.07,.69,-3.45),Vector3(1.38,1.39,4.34))
	context.make_collision_box("WheelBearing",Vector3(-10.51,1.46,-3.45),Vector3(.28,.71,.59))

static func _water() -> ShaderMaterial:
	var material:=ShaderMaterial.new()
	var shader:=Shader.new()
	shader.code="""
shader_type spatial;
uniform float shaft=0.;
uniform float sluice=0.;
void fragment(){
	vec2 p=UV*vec2(7.4,27.0);
	float streak=sin(p.y-shaft*8.0+sin(p.x*1.45));
	float weir=sin(p.y*1.73-shaft*12.0+cos(p.x*3.14));
	float foam=smoothstep(.62,1.,abs(streak*weir))*smoothstep(.66,.85,UV.y);
	vec3 reed=vec3(.074,.146,.12);
	ALBEDO=mix(vec3(.045,.045,.033),reed+vec3(.04*(streak+weir)+.3*foam),sluice);
	ROUGHNESS=.46-.23*sluice;
	SPECULAR=.24+.19*sluice;
}
"""
	material.shader=shader
	return material

static func flow(pivot:Node3D,active:bool) -> void:
	var water:=pivot.get_node_or_null("../MillRace") as MeshInstance3D
	if water!=null and water.material_override is ShaderMaterial:
		(water.material_override as ShaderMaterial).set_shader_parameter("sluice",1. if active else 0.)

static func turn(pivot:Node3D,angle:float) -> void:
	var water:=pivot.get_node_or_null("../MillRace") as MeshInstance3D
	if water!=null and water.material_override is ShaderMaterial:
		(water.material_override as ShaderMaterial).set_shader_parameter("shaft",angle)
