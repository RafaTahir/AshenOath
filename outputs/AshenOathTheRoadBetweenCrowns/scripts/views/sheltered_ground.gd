extends RefCounted

## The casting survey and the vertex coordinates are both in LOCAL district
## metres. Bind the baked field to each surface, never to the current game.
## This also keeps a prepared neighbour from acquiring the active world's sky.
const SECTORS := [
	"greyfen","wychwood","ruins","deep_wood","old_mill","burned_farmstead",
	"bandit_road","marsh_crossing","hart_glade","vargan_approach","vargan_court",
	"record_hall","undercroft","lantern_reach","hearthward"
]
static var programs:Dictionary={}

## Packed roughness multiplies the base. Use softer, broader highlights
## on dry porous surfaces. Keep the wet profiles and metals separate.
static func grain(material:StandardMaterial3D,profile:Dictionary,key:String,wet:float) -> void:
	material.roughness=lerpf(float(profile.roughness),.40,wet)
	if profile.stem=="" or profile.get("kind","pbr")=="water":return
	var dry:=.17 if key in ["roof_tiles","cobblestone","plaster"] else .103
	material.metallic_specular=lerpf(dry,.34,wet)
	if material.roughness_texture!=null:
		material.roughness=minf(1.,material.roughness+.095)

static func district(zone:String,kind:String,material:StandardMaterial3D,campaign_landscape:bool=false) -> Material:
	if campaign_landscape and kind=="wet_mud" and zone in ["deep_wood","burned_farmstead","bandit_road"]:
		return cartway(zone,material)
	return bind(zone,material) if kind in ["forest_ground","wet_mud","cobblestone"] else material

# Only path surfaces are cut back. Ground, pools, timber, support and
# encounter floors keep their original full extents.
static func cartway(zone:String, source:Material) -> Material:
	return bind(zone,source,true,2 if zone=="bandit_road" else 1)

static func bind(zone:String,source:Material,track:bool=false,lane:int=0) -> Material:
	var old:=source as StandardMaterial3D
	if old==null or old.albedo_texture==null or zone not in SECTORS:
		return source
	var eaves:=load("res://assets/grounded/shade_%s.res"%zone) as Texture2D
	if eaves==null:
		push_error("Missing ground lighting for "+zone)
		return source
	var detail:=old.normal_enabled and old.normal_texture!=null and old.roughness_texture!=null
	var key:=int(detail)+2*int(track)
	if not programs.has(key):
		var shader:=Shader.new()
		shader.code=("#define WITH_GRAIN\n" if detail else "")+("#define TRACK\n" if track else "")+CODE
		programs[key]=shader
	var finish:=ShaderMaterial.new()
	finish.shader=programs[key]
	finish.resource_name=old.resource_name if old.resource_name!="" else "ShelteredGround"
	if track:finish.set_shader_parameter("lane",lane)
	finish.set_shader_parameter("cover",eaves)
	finish.set_shader_parameter("earth",old.albedo_texture)
	finish.set_shader_parameter("wash",old.albedo_color)
	finish.set_shader_parameter("metres",old.uv1_scale.x)
	finish.set_shader_parameter("damp",clampf((.85-old.roughness)*2.45,.0,1.))
	finish.set_shader_parameter("tint_mesh",old.vertex_color_use_as_albedo)
	finish.set_shader_parameter("project",track or old.uv1_world_triplanar)
	finish.set_shader_parameter("embers",old.emission*old.emission_energy_multiplier if old.emission_enabled else Color.BLACK)
	if detail:
		finish.set_shader_parameter("relief",old.normal_texture)
		finish.set_shader_parameter("mineral",old.roughness_texture)
		finish.set_shader_parameter("grain",old.normal_scale)
	return finish

const CODE:="""
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D earth: source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cover: filter_linear_mipmap, repeat_disable;
uniform vec3 wash:source_color;
uniform vec3 embers:source_color;
uniform float metres;
uniform float damp;
uniform bool project;
uniform bool tint_mesh;
#ifdef TRACK
uniform int lane = 0;
#endif
#ifdef WITH_GRAIN
uniform sampler2D relief:hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mineral: filter_linear_mipmap_anisotropic, repeat_enable;
uniform float grain;
#endif
varying vec3 site;
varying vec3 patina;
void vertex() {
	site=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	UV=metres*(project ? site.xz : UV);
	patina=wash*(tint_mesh ? COLOR.rgb : vec3(1.0));
}
void fragment() {
	vec3 surface=texture(earth,UV).rgb;
	// Broad mineral seams run across, rather than parallel to, the ruts.
	vec2 sheet=mat2(vec2(.049,.021),vec2(-.021,.049))*site.xz+vec2(.271,.413);
	float second=dot(texture(earth,sheet).rgb,vec3(.26,.55,.19));
	float under=texture(cover,site.xz/56.+.5).r;
	under*=1.-smoothstep(.26,1.98,abs(site.y));
	vec3 mottling=mix(vec3(.855,.88,.86),vec3(1.09,1.057,1.045),smoothstep(.16,.68,second));
	vec3 residue=surface*mottling*patina;
#ifdef TRACK
	if(lane == 0){
		// Lateral distance from the four knots baked in GreyfenFrontier.
		float z=-site.z;
		float centre=-2.5*clamp((z-23.)/8.,0.,1.)-2.5*clamp((z-31.)/9.,0.,1.)+3.*clamp((z-40.)/11.,0.,1.);
		float stripe=abs(site.x-centre+.037*sin(z*1.55));
		float churn=texture(earth,site.xz*.81+vec2(.67,1.24)).g;
		float eddy=.043*sin(z*3.37)+.07*cos(site.x*5.93+z*2.36)+.26*(churn-.48);
		float scar=smoothstep(.058,.241,abs(stripe-.79)+eddy*.51);
		float edge=smoothstep(.67,1.52,stripe+eddy);
		if(stripe+eddy>1.23 || z+eddy<17.14){discard;}
		residue*=mix(vec3(.59,.54,.46),vec3(.89,.94,.79),scar)*(.58+churn*.83);
		residue=mix(residue,vec3(.161,.156,.09),edge*.79);
	} else {
		// Follow the surveyed road. Wheel centres meander together. The
		// finer variation is sampled in metres from the existing mud map.
		bool diagonal=lane==2;
		float z=site.z;
		float centre=diagonal ? -z*(7./16.5)+.18*sin(z*.19) : .095*sin(z*.59)+.066*sin(z*1.22);
		float dirt=texture(earth,site.xz*.91+vec2(.127,.52)).g;
		float grit_edge=.064*sin(z*4.6+site.x*3.9)+.42*(dirt-.47)+.22*(second-.45);
		float side=abs(site.x-centre+.031*sin(z*2.13));
		float shoulder=side+grit_edge;
		float run_out=abs(z)-(diagonal ? 16.85 : 12.84);
		float loss=max(0.,run_out)*(.96+.28*cos(site.x*6.1));
		float edge=shoulder+loss;
		float gauge=diagonal?1.17:.79;
		float yoke=abs(side-gauge);
		if(edge>1.44 || run_out+grit_edge>.67+.24*sin(site.x*8.) || (diagonal && site.y>.0435 && yoke+.38*grit_edge>.135)){discard;}
		float wear=1.-smoothstep(.047,.196,yoke+grit_edge*.43);
		float bank=smoothstep(.96,1.44,edge);
		vec3 trail=diagonal ? vec3(.98,.995,.97) : vec3(.64,.55,.49);
		residue*=trail*mix(.72,1.17,smoothstep(.23,.79,dirt*.65+second*.35));
		residue*=mix(vec3(1.),diagonal?vec3(.88,.86,.83):vec3(.58,.54,.51),wear);
		residue*=mix(vec3(1.),vec3(.73,.81,.64),bank);
	}
#endif
	ALBEDO=residue*(vec3(1.)-under*vec3(.625,.574,.501));
	EMISSION=embers*(1.-under);
	float cavity=1.;
	float grit=.82;
#ifdef WITH_GRAIN
	vec2 stone=texture(mineral,UV).rg;
	cavity=stone.r;
	grit=stone.g;
	vec3 n=texture(relief,UV).xyz*2.-1.;
	// All ground layers share XZ orientation in their source meshes. Several
	// have no tangents, so rotate the recovered detail to the view directly.
	vec3 grad=mat3(VIEW_MATRIX)*vec3(n.x,0.,n.y);
	grad-=NORMAL*dot(grad,NORMAL);
	NORMAL=normalize(NORMAL+grad*grain);
#endif
	AO=cavity*(1.-under*.36);
	ROUGHNESS=clamp(.72+.24*grit-.18*damp,.53,.98);
	SPECULAR=.096+.106*damp;
}
"""
