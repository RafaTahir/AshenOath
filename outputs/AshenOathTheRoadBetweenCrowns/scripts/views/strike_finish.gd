extends RefCounted

## Local presentation only. All endpoints, the blade sample pair, collision
## normal and lifetime belong to the existing combat owners.
static func stream(cache:Dictionary, band:int) -> ShaderMaterial:
	if not cache.has(band):
		var material:=ShaderMaterial.new()
		if cache.is_empty():
			material.shader=Shader.new()
			material.shader.code=FIRE
		else:
			material.shader=cache[0].shader
		material.set_shader_parameter("band",band)
		preload("res://scripts/views/forest_finishes.gd").cloth_or_tree(material)
		cache[band]=material
	return cache[band]

static func still_stream() -> ShaderMaterial:
	var steady:=ShaderMaterial.new()
	steady.shader=Shader.new()
	steady.shader.code=FIRE
	steady.set_shader_parameter("band",3)
	steady.set_shader_parameter("wind",0.)
	steady.set_shader_parameter("envelope",0.)
	return steady

static func gather(hand:bool) -> ShaderMaterial:
	var gathered:=ShaderMaterial.new()
	gathered.shader=Shader.new()
	gathered.shader.code=GATHER
	gathered.set_shader_parameter("hand",hand)
	preload("res://scripts/views/forest_finishes.gd").cloth_or_tree(gathered)
	return gathered

const GATHER:="""
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, shadows_disabled;
uniform float wind=1.;
uniform bool hand=false;
uniform bool quiet=false;
void fragment(){
	float facing=clamp(dot(normalize(NORMAL),VIEW),0.,1.);
	float thrum=quiet ? 0. : wind*TIME;
	float wave=.5+.5*sin(UV.x*18.84956+sin(UV.y*12.5+thrum*4.5)*1.45+thrum*3.);
	float halo=facing*facing;
	ALBEDO=quiet ? vec3(.17,.41,.48) : mix(vec3(.08,.56,.83),vec3(.88,.99,1.),halo*halo);
	ALPHA=(hand?.64:.89)*mix(facing,halo,.38)*(.83+.17*wave);
}
"""

const FIRE:="""
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, shadows_disabled;
uniform int band;
uniform float envelope=1.;
uniform float wind=1.;
varying float along;
varying float cap;
void vertex(){
	along=VERTEX.y;
	cap=step(.9,abs(NORMAL.y));
}
void fragment(){
	float t=TIME*wind;
	float a=UV.x*6.2831853;
	float braid=.5+.5*cos(3.*a+along*5.1+1.1*sin(along*3.4+t*3.)+t*6.);
	float strand=.5+.5*sin(5.*a-along*3.2+t*3.1);
	float fire=braid*braid*(.49+strand*.51);
	float angle=abs(dot(normalize(NORMAL),VIEW));
	float rim=smoothstep(.05,.74,angle);
	// The three original surfaces read as a bright heart, strands of
	// blue flame and a thin turquoise veil. Preserve the clipped end.
	if (band==3) {
		ALBEDO=mix(vec3(.17,.42,.52),vec3(.38,.59,.61),rim*rim);
		ALPHA=envelope*(.07+.64*rim+.29*angle*angle);
	} else if (band==0) {
		ALBEDO=mix(vec3(.095,.61,.83),vec3(.85,1.,.99),fire);
		ALPHA=mix(.09,.46,rim)+fire*.4;
	} else if (band==1) {
		ALBEDO=mix(vec3(.11,.39,.65),vec3(.36,.97,.97),fire);
		ALPHA=(.08+.22*fire)*rim*(1.-cap);
	} else {
		ALBEDO=mix(vec3(.59,.93,1.),vec3(.99,1.,1.),braid);
		ALPHA=.39+.55*rim;
	}
	// The body of Godot's cylinder uses V=0..0.5. Feather the shell
	// before the two caps. The centre strand reaches the contact plane.
	float distance_to_end = clamp(1.0 - abs(UV.y * 4.0 - 1.0), 0.0, 1.0);
	float edge = smoothstep(0., band == 1 ? .34 : .19, distance_to_end);
	float grain = band == 3 ? .94 : (.5+.5*braid);
	float width = band == 2 ? .70 : .04;
	float softened = mix(width,1.,edge) * mix(grain,1.,rim * rim);
	ALPHA *= softened * (1.-cap) + cap * (band == 2 ? .3 : 0.);
	if (band != 2) {
		ALPHA *= .24+.76*rim*angle;
	}

}
"""

## An elongated double pyramid reads as a spark at a grazing angle too.
static func fleck(cache:Dictionary, key:String, width:float, length:float) -> ArrayMesh:
	if cache.has(key):return cache[key] as ArrayMesh
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		var a:=Vector3.RIGHT.rotated(Vector3.BACK,i*PI*.5)*width
		var b:=Vector3.RIGHT.rotated(Vector3.BACK,(i+1)*PI*.5)*width
		for p:Vector3 in [a,b,Vector3.FORWARD*length*.58,b,a,Vector3.BACK*length*.42]:
			surface.add_vertex(p)
	surface.generate_normals()
	var result:=surface.commit()
	cache[key]=result
	return result

static func sparks(shard:MeshInstance3D,index:int,count:int,heavy:bool) -> void:
	var phase:=TAU*index/count+.3*count
	var ray:=Vector3(cos(phase),.59+sin(index*4.7)*.78,sin(phase)).normalized()
	shard.position=ray*(.06+.056*absf(cos(phase*3.61)))
	shard.basis=Basis.looking_at(ray)
	shard.scale=Vector3(.89,.89,(.55+.46*absf(sin(index*7.+.34)))*(1.21 if heavy else 1.))
	shard.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## A single two-sided strip with a transparent trailing edge, sampled
## from both sword segments. Never stretch it past the measured blade tip.
static func sweep(ribbon:MeshInstance3D,cache:Dictionary,color:Color,heavy:bool,
		previous_base:Vector3,previous_tip:Vector3,base:Vector3,tip:Vector3) -> void:
	ribbon.material_override=trail_material(cache)
	ribbon.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ribbon.mesh=blade_strip(ribbon.mesh as ImmediateMesh, color, heavy,
		ribbon.to_local(previous_base),ribbon.to_local(previous_tip),ribbon.to_local(base),ribbon.to_local(tip),.27)

static func trail_material(cache:Dictionary) -> ShaderMaterial:
	const KEY:="blade/sweep"
	if not cache.has(KEY):
		var mat:=ShaderMaterial.new()
		mat.shader=Shader.new()
		mat.shader.code="""
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
void fragment() {
	// UV follows hand to tip and the two successive physics samples.
	// Only the last thin edge catches direct light. Never draw a solid fan.
	float weight = smoothstep(.25,.90,UV.x) * (1.-smoothstep(.976,1.,UV.x));
	float wake = UV.y*UV.y;
	float skim = .52*smoothstep(.92,1.,UV.x) * (1.-smoothstep(.95,1.,UV.y));
	ALBEDO = mix(COLOR.rgb,vec3(1.,.92,.71),skim);
	ALPHA = COLOR.a*weight*(.38*wake+skim)*smoothstep(.06,.30,UV.y);
}
"""
		cache[KEY]=mat
	return cache[KEY] as ShaderMaterial

# The live swing and the contact burst own different transforms. Both use
# one feathered strip in their own space, drawn from the same two samples.
static func blade_strip(sheet:ImmediateMesh,color:Color,heavy:bool,
		previous_base:Vector3,previous_tip:Vector3,base:Vector3,tip:Vector3,inner:float) -> ImmediateMesh:
	if sheet==null:
		sheet=ImmediateMesh.new()
	else:
		sheet.clear_surfaces()
	sheet.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for t:float in [0.,.48,.81,.93,.976,1.]:
		var radius:=lerpf(inner,1.,t)
		var glint:=color.lightened(t*.23)
		glint.a=color.a*(.87 if heavy else .64)
		sheet.surface_set_color(glint)
		sheet.surface_set_uv(Vector2(t,0.))
		sheet.surface_add_vertex(previous_base.lerp(previous_tip,radius))
		sheet.surface_set_uv(Vector2(t,1.))
		sheet.surface_add_vertex(base.lerp(tip,radius))
	sheet.surface_end()
	return sheet

static var surface_meshes:Dictionary={}

static func chip_mesh(surface: String, shared_mesh:SphereMesh) -> Mesh:
	if surface == "flesh":
		return shared_mesh
	if surface_meshes.has(surface):
		return surface_meshes[surface]
	var chip := PrismMesh.new()
	# Low-poly fragments share a mesh per surface and retain the existing
	# 12-instance burst budget. Long axis follows the particle's actual velocity.
	match surface:
		"metal": chip.size = Vector3(0.007, 0.033, 0.006)
		"wood": chip.size = Vector3(0.013, 0.029, 0.008)
		"foliage": chip.size = Vector3(0.024, 0.017, 0.004)
		_: chip.size = Vector3(0.019, 0.016, 0.014)
	surface_meshes[surface] = chip
	return chip

## A single band fades to both edges. The centre and the contact itself
## stay readable. The ring uses the existing pool and never casts a shadow.
static func wake(cache:Dictionary) -> ArrayMesh:
	const KEY := "ground_wake"
	if cache.has(KEY):return cache[KEY] as ArrayMesh
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const BAND := [Vector2(.21,0.),Vector2(.389,.17),Vector2(.45,.74),Vector2(.5,0.)]
	for edge in 28:
		var a:=Vector3.RIGHT.rotated(Vector3.UP,edge*TAU/28.)
		var b:=Vector3.RIGHT.rotated(Vector3.UP,(edge+1)*TAU/28.)
		for i in 3:
			for j:int in [0,2,1,2,3,1]:
				var profile:Vector2=BAND[i+j%2]
				surface.set_color(Color(1.,1.,1.,profile.y))
				surface.add_vertex((a if j<2 else b)*profile.x)
	surface.index()
	var mesh:=surface.commit()
	cache[KEY]=mesh
	return mesh

static func wash(cache:Dictionary,tint:Color) -> StandardMaterial3D:
	var key:="wake:"+tint.to_html()
	if cache.has(key):return cache[key] as StandardMaterial3D
	var surface:=StandardMaterial3D.new()
	surface.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	surface.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	surface.cull_mode=BaseMaterial3D.CULL_DISABLED
	surface.albedo_color=tint
	surface.vertex_color_use_as_albedo=true
	cache[key]=surface
	return surface

## Some cues originate at a raised hand, others at a foot. Sample once
## at the event, including on elevated bridges. Never snap to a character.
static func footing(parent:Node3D,contact:Vector3) -> Transform3D:
	var origin:=contact
	var normal:=Vector3.UP
	if parent.is_inside_tree() and parent.get_world_3d()!=null:
		var space:=parent.get_world_3d().direct_space_state
		if space!=null:
			var query:=PhysicsRayQueryParameters3D.create(contact+Vector3.UP*.24,contact-Vector3.UP*2.48,1)
			if parent is CollisionObject3D:query.exclude=[(parent as CollisionObject3D).get_rid()]
			var hit:=space.intersect_ray(query)
			if not hit.is_empty() and not hit.collider is CharacterBody3D and hit.normal.y>.57:
				origin=hit.position
				normal=hit.normal
	return Transform3D(Basis(Quaternion(Vector3.UP,normal)),origin+normal*.025)
