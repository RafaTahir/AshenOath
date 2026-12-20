extends RefCounted

## Kept separate from the diagnostic mesh and its material fingerprint.
## All world loads use the same original leaf silhouette and the native timber.
static var _still:=false
static var _winds:Array[WeakRef]=[]

# The opening pack's two imported leaf atlases both contain cutouts. Detecting
# alpha via CompressedTexture2D.get_image() stalls the entire WebGL command
# queue while it copies up to 16 MiB back from the GPU. This is part of the
# authored asset contract, independent of the graphics preset.
const LEAF_ATLASES := {
	"res://assets_external/environment/forest/Leaves.png": 2048,
	"res://assets_external/environment/forest/Leaves_TwistedTree_C.png": 1024,
}

static func has_leaf_cutout(texture: Texture2D) -> bool:
	if texture is CompressedTexture2D:
		var side := int(LEAF_ATLASES.get(texture.resource_path, 0))
		if side > 0 and texture.get_width() == side and texture.get_height() == side:
			return true
	# Keep the original inspection for unrecognised, generated or resized
	# textures. has_alpha() can return false even for a retained RGBA import.
	var image := texture.get_image()
	if image != null and image.is_compressed():
		image.decompress()
	return image != null and image.detect_alpha() != Image.ALPHA_NONE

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
	// Thin only the leaves directly through the follow camera's eyepiece.
	// The far canopy and the outline of the thicket retain their density.
	float margin=length((SCREEN_UV-.5)*vec2(1.4,1.));
	float proximity=smoothstep(.24,1.95,-VERTEX.z+margin*margin*3.8);
	float cover=cluster.a*proximity;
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

## Only decorative roles pass through this stage. Story herbs and
## survey markers retain their own silhouettes and colour cues.
static func environment(node:Node3D, role:String, cache:Dictionary) -> Node3D:
	if node==null or role not in ["forest_bush","forest_rock"]:
		return node
	var pieces:=node.find_children("*","MeshInstance3D",true,false)
	if node is MeshInstance3D: pieces.append(node)
	for child in pieces:
		var item:=child as MeshInstance3D
		if item.mesh==null:continue
		for i in item.mesh.get_surface_count():
			var imported:=item.get_active_material(i) as StandardMaterial3D
			if imported==null or imported.albedo_texture==null:continue
			if not item.mesh is ArrayMesh:continue
			var label:=(item.mesh as ArrayMesh).surface_get_name(i)
			if label not in ["Leaves_TwistedTree","Rocks"]:continue
			var key:="forest_floor/"+label
			if not cache.has(key):
				if label=="Leaves_TwistedTree":
					var leaf:=dress("Shrub",imported) as ShaderMaterial
					leaf.set_shader_parameter("spring",Color("738044"))
					leaf.set_shader_parameter("shade",Color("343e1f"))
					leaf.set_shader_parameter("twig",imported.albedo_texture)
					cache[key]=leaf
				else:
					var boulder:=ShaderMaterial.new()
					boulder.shader=Shader.new()
					boulder.shader.code=STONE
					boulder.set_shader_parameter("grain",imported.albedo_texture)
					cache[key]=boulder
			item.set_surface_override_material(i,cache[key])
	return node

const STONE:="""
shader_type spatial;
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 ridge;
varying float crown;
void vertex() {
	ridge=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	crown=clamp((MODEL_NORMAL_MATRIX*NORMAL).y,0.,1.);
}
void fragment(){
	vec3 granite=texture(grain,UV).rgb;
	float strata=texture(grain,ridge.xz*.44+ridge.y*.65).g;
	float moss=smoothstep(.42,.94,crown+strata*.76-.35);
	float foot=mix(.65,1.,smoothstep(-.10,.49,ridge.y));
	vec3 tint=mix(vec3(.74,.68,.61),vec3(.48,.52,.37),moss*.59);
	ALBEDO=granite*tint*foot*(.85+strata*.36);
	ROUGHNESS=.93;
	SPECULAR=.13;
}
"""

## Keep the old charcoal and ghost light in the trunk alone. A single
## override on the entire tree obliterates the alpha cutout on every twig.
static func witness(tree:Node, bark:StandardMaterial3D) -> void:
	var parts:=tree.find_children("*","MeshInstance3D",true,false)
	if tree is MeshInstance3D:parts.append(tree)
	var twigs:=dress("TwistedTree",StandardMaterial3D.new()) as ShaderMaterial
	twigs.set_shader_parameter("spring",Color("445941"))
	twigs.set_shader_parameter("shade",Color("162821"))
	bark.albedo_texture=load("res://assets_external/textures/runtime/timber_albedo.jpg")
	bark.albedo_color=Color("514d43")
	bark.uv1_scale=Vector3(.79,.42,1.)
	for piece:MeshInstance3D in parts:
		var mesh:=piece.mesh as ArrayMesh
		if mesh==null:continue
		piece.material_override=null
		for i in mesh.get_surface_count():
			var name_on_mesh:=mesh.surface_get_name(i)
			if name_on_mesh.begins_with("Leaves_"):
				piece.set_surface_override_material(i,twigs)
			elif name_on_mesh.begins_with("Bark_"):
				piece.set_surface_override_material(i,bark)

static func copse(mesh:ArrayMesh,tone:Color) -> void:
	var leaf:=dress("NormalTree",StandardMaterial3D.new()) as ShaderMaterial
	leaf.set_shader_parameter("spring",tone.lightened(.085))
	leaf.set_shader_parameter("shade",tone.darkened(.41))
	for i in mesh.get_surface_count():mesh.surface_set_material(i,leaf)

static func valley(ground:MeshInstance3D,mesh:ArrayMesh,context:ZoneBuildContext) -> void:
	var slope:=mesh.surface_get_material(0).duplicate(false) as StandardMaterial3D
	slope.albedo_color=Color("626f4b")
	slope.metallic=0.
	slope.metallic_specular=.12
	slope.roughness=.96
	ground.set_surface_override_material(0,slope)
	# The original four road quads follow the terrain to the distant hills.
	# Preserve their mud grain, varying the wheel wear across their width.
	var track:=context.make_world_material("wet_mud",Color("967d60")).duplicate() as StandardMaterial3D
	var baked:=preload("res://scripts/views/sheltered_ground.gd").bind("greyfen",track,true)
	ground.set_surface_override_material(1,baked)
	ground.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func has_authored_color(mesh: Mesh, surface_index: int, material: Material) -> bool:
	if not material is StandardMaterial3D or not (material as StandardMaterial3D).vertex_color_use_as_albedo:
		return false
	# A colourless array cannot supply painted albedo. Checking its format
	# avoids reading the geometry back just to discover the empty channel.
	if mesh is ArrayMesh and ((mesh as ArrayMesh).surface_get_format(surface_index) & Mesh.ARRAY_FORMAT_COLOR) == 0:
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
