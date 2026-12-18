extends RefCounted

## One narrow, camera-facing strip per hot flue. Distance and roof depth
## still occlude the plume. No simulated particles or per-frame callbacks.
static var _plumes:Dictionary={}

static func flue(parent:Node3D,point:Vector3,forge:bool=false) -> void:
	var strip:=MeshInstance3D.new()
	var sheet:QuadMesh=_plumes[forge].get_ref() if _plumes.has(forge) else null
	if sheet==null:
		var mat:=ShaderMaterial.new()
		mat.shader=Shader.new()
		mat.shader.code=DRAFT
		mat.set_shader_parameter("forge",forge)
		preload("res://scripts/views/forest_finishes.gd").cloth_or_tree(mat)
		sheet=QuadMesh.new()
		sheet.material=mat
		sheet.size=Vector2(1.72,2.65) if forge else Vector2(1.55,2.16)
		sheet.center_offset=Vector3(0,sheet.size.y*.5,0)
		_plumes[forge]=weakref(sheet)
	strip.mesh=sheet
	strip.name="HearthDraft"
	strip.position=point
	strip.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	strip.extra_cull_margin=1.78
	strip.visibility_range_end=39.
	strip.visibility_range_end_margin=3.
	parent.add_child(strip)

const DRAFT:="""
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float wind=1.;
uniform bool forge=false;
varying float phase;
varying float across;
varying float distance_from_eye;
void vertex(){
	vec3 top=MODEL_MATRIX[3].xyz;
	float high=1.-UV.y;
	vec3 right=INV_VIEW_MATRIX[0].xyz;
	phase=dot(top.xz,vec2(.96,1.72));
	across=high;
	distance_from_eye=length(top-CAMERA_POSITION_WORLD);
	// Always travel towards the same side of the valley, including on
	// the return trip when the camera-right vector has reversed.
	vec3 lift=vec3(.98,0.,.56)*high*high;
	vec3 p=top+lift+right*VERTEX.x+vec3(0.,VERTEX.y,0.);
	POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(p,1.);
}
void fragment(){
	float t=phase+wind*TIME;
	float y=across;
	float billow=sin(y*8.-t*1.28)+.45*sin(y*21.-t*3.03+UV.x*2.);
	float x=UV.x-.5+y*.073*billow;
	float edge=.057+y*(.31+.047*billow);
	float veil=1.-smoothstep(0.,edge,abs(x));
	float pull=.84+.16*sin(t*1.9-y*13.+UV.x*6.);
	float plume=smoothstep(0.,.047,y)*(1.-smoothstep(.014,.991,y));
	ALBEDO=forge?vec3(.31,.28,.25):vec3(.77,.76,.72);
	ALPHA=veil*plume*pull*smoothstep(1.4,3.,distance_from_eye)*(forge?.33:.21);
}
"""
