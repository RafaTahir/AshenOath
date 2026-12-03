extends SceneTree

## Separate only Ashwing's existing gular island. Its 726 original facets have
## the wing's atlas address but are bound to Neck, under the jaw. All remaining
## geometry, including the previous wing-fitting UV2 and LODs, stays untouched.
const ACTOR := "ashwing_boss|res://assets_external/design_pack_v1/creatures/M07_Ashwing_Carrion_Drake.glb"
const WINGS := "res://assets/characters/ashwing_membranes.res"
const OUTPUT := "res://assets/characters/ashwings_breath_pouch.res"
const CENTER := Vector3(.000,3.470,.842)
const RADIUS := Vector3(.222,.374,.200)
const STEPS := 4
const LEVELS := [0., .44, 1.]
const FINISH := """shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/monster_pigment_common.gdshaderinc"
uniform sampler2D throat_hide : filter_linear_mipmap, repeat_enable;
uniform float intake = 0.0;
void fragment(){
	#include "res://shaders/monster_pigment_surface.gdshaderinc"
	vec3 nap = texture(throat_hide,UV2).rgb;
	float shadow = nap.r * (1.0-.70*intake);
	ALBEDO *= .97-.175*shadow + .083*nap.g + .054*(nap.b-.5);
	ROUGHNESS = clamp(ROUGHNESS+.062*shadow-.085*intake*nap.g,.46,1.);
}
"""

var position: PackedVector3Array
var normal: PackedVector3Array
var uv: PackedVector2Array
var tangent: PackedFloat32Array
var index: PackedInt32Array
var neck := -1
var selected := PackedByteArray()
var found := 0
var seen := {}
var shape_p := [PackedVector3Array(),PackedVector3Array(),PackedVector3Array()]
var shape_n := [PackedVector3Array(),PackedVector3Array(),PackedVector3Array()]
var shape_t := [PackedFloat32Array(),PackedFloat32Array(),PackedFloat32Array()]
var coords := PackedVector2Array()
var chart := PackedVector2Array()
var bones := PackedInt32Array()
var weights := PackedFloat32Array()
var faces := [PackedInt32Array(),PackedInt32Array(),PackedInt32Array()]

func _initialize() -> void:
	var cast: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var actor: Node=(load(str(cast[ACTOR].path)) as PackedScene).instantiate()
	var body:=actor.find_child("M07_CompiledPrivateBody",true,false) as MeshInstance3D
	var rig:=body.get_node_or_null(body.skeleton) as Skeleton3D
	var native:=load(WINGS) as ArrayMesh
	var bind:=rig.find_bone(&"Neck")
	for k in body.skin.get_bind_count():
		if body.skin.get_bind_name(k)==&"Neck" or (bind>=0 and body.skin.get_bind_bone(k)==bind):
			neck=k
			break
	actor.free()
	if native==null or neck<0 or native.get_surface_count()!=1:
		push_error("Ashwing's native Neck bind and the fitted flight membrane must be available")
		quit(1)
		return
	var a:=native.surface_get_arrays(0)
	position=a[Mesh.ARRAY_VERTEX]
	normal=a[Mesh.ARRAY_NORMAL]
	uv=a[Mesh.ARRAY_TEX_UV]
	if a[Mesh.ARRAY_TANGENT]!=null: tangent=a[Mesh.ARRAY_TANGENT]
	index=a[Mesh.ARRAY_INDEX]
	var b: PackedInt32Array=a[Mesh.ARRAY_BONES]
	var w: PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
	var stride:=b.size()/position.size()
	selected.resize(position.size())
	for i in position.size():
		var p:=position[i]
		if absf(p.x)>.25 or p.y<3.07 or p.y>3.87 or p.z<.62 or p.z>1.06: continue
		if uv[i].x<.5 or uv[i].x>=.75 or uv[i].y>=.5: continue
		var influence:=0.
		for j in stride:
			if b[i*stride+j]==neck: influence+=w[i*stride+j]
		if influence>.9999:selected[i]=1
	for i in range(0,index.size(),3):
		var t:=index.slice(i,i+3)
		var count:=selected[t[0]]+selected[t[1]]+selected[t[2]]
		if count==0: continue
		if count!=3:
			push_error("The throat must be a complete, separate native island")
			quit(1)
			return
		_cut(t)
		found+=1
	if found<600 or found>850:
		push_error("Unrecognized native M07 throat: "+str(found)+" faces")
		quit(1)
		return
	var mesh:=ArrayMesh.new()
	mesh.resource_name="Ashwing’s bare throat, folded to full intake"
	mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_blend_shape(&"Gather")
	mesh.add_blend_shape(&"BreathHeld")
	var shapes: Array[Array]=[]
	var base: Array=[]
	for i in LEVELS.size():
		var result:=[]
		result.resize(Mesh.ARRAY_MAX)
		result[Mesh.ARRAY_VERTEX]=shape_p[i]
		result[Mesh.ARRAY_NORMAL]=shape_n[i]
		result[Mesh.ARRAY_TANGENT]=shape_t[i]
		if i==0: base=result
		else: shapes.append(result)
	base[Mesh.ARRAY_INDEX]=faces[0]
	base[Mesh.ARRAY_TEX_UV]=coords
	base[Mesh.ARRAY_TEX_UV2]=chart
	base[Mesh.ARRAY_BONES]=bones
	base[Mesh.ARRAY_WEIGHTS]=weights
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,base,shapes,{.021:faces[1],.069:faces[2]})
	mesh.surface_set_name(0,"Gular skin of the Old Mill drake")
	mesh.surface_set_material(0,_skin())
	var raw: Dictionary=native.get("_surfaces")[0]
	var width:=int(raw.index_data.size()/int(raw.index_count))
	if width not in [2,4]:
		push_error("Unknown index format on the flight membrane")
		quit(1)
		return
	var cuts: Array[Dictionary]=[_cut_ranges(raw.index_data,width)]
	var levels: Array=raw.get("lods",[])
	for i in range(1,levels.size(),2):cuts.append(_cut_ranges(levels[i],width))
	mesh.set_meta(&"body_index_cuts",cuts)
	mesh.set_meta(&"source_vertex_count",int(raw.vertex_count))
	var err:=ResourceSaver.save(mesh,OUTPUT,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("M07 Neck pouch ",found," source faces, ",faces[0].size()/3," shaped facets; ",cuts.size()," original index planes. Relaxed vs full: ",_bounds(shape_p[0])," / ",_bounds(shape_p[2]),". ", error_string(err))
	quit(err)

func _bounds(vertices: PackedVector3Array) -> AABB:
	var b:=AABB(vertices[0],Vector3.ZERO)
	for p in vertices:b=b.expand(p)
	return b

## Encode exact byte spans to keep. No second copy of the flying body ships.
func _cut_ranges(raw: PackedByteArray,width: int) -> Dictionary:
	var spans:=PackedInt32Array()
	var begin:=0
	var triangle_bytes:=3*width
	for i in range(0,raw.size(),triangle_bytes):
		var removed:=0
		for k in 3:
			var j:=raw.decode_u16(i+k*width) if width==2 else raw.decode_u32(i+k*width)
			removed+=selected[j]
		if removed<2:continue
		if i>begin:spans.append_array(PackedInt32Array([begin,i]))
		begin=i+triangle_bytes
	if begin<raw.size():spans.append_array(PackedInt32Array([begin,raw.size()]))
	return {"bytes":raw.size(),"checksum":hash(raw),"keep":spans}

func _coordinates(p: Vector3) -> Vector2:
	var local:=(p-CENTER)/RADIUS
	return Vector2(atan2(local.x,local.z),.5+.5*local.y)

func _fold(theta: float,t: float) -> Vector2:
	# Four broken, overlapping leather bellies. They turn under the jaw and
	# die out on alternate flanks instead of forming uniform rings.
	var side:=sin(theta)
	var front:=smoothstep(-.83,.52,cos(theta))
	var ridge:=0.
	var groove:=0.
	for i in 4:
		var origin:=.164+.165*i
		var line:=origin+.084*side*side+.023*sin(2.*theta+.78*i)+.016*side*(1. if i%2==0 else -1.)
		var end:=front*(.46+.54*smoothstep(-.91,.60,cos(theta-(.45 if i%2==0 else -.37))))
		var dy:=t-line
		groove+=exp(-pow(dy/.022,2.))*end
		ridge+=exp(-pow((dy+.033)/.029,2.))*end
	return Vector2(groove,ridge)

func _form(p: Vector3,fill: float) -> Vector3:
	var q:=(p-CENTER)/RADIUS
	var s:=_coordinates(p)
	var v:=clampf(s.y,0.,1.)
	var anterior:=smoothstep(-.77,.68,cos(s.x))
	var free:=pow(maxf(0.,sin(PI*v)),.83)
	var under_jaw:=1.-smoothstep(.65,.965,v)
	var exposed:=anterior*free*under_jaw
	var pleat:=_fold(s.x,v)
	var old_rim:=(.0145*pleat.y-.012*pleat.x)*free*(1.-.79*fill)
	var radial:=Vector3(q.x*.96,(v-.54)*.35,q.z).normalized()
	var skin_tension:=smoothstep(.0,1.,fill)
	var outward:=skin_tension*exposed
	var reach:=Vector3(.155*q.x, -.091*(.72+.28*(1.-v)), .207*(.55+.45*maxf(0.,q.z)))
	return p+radial*old_rim+reach*outward

func _mapping(p: Vector3,fill: float) -> Basis:
	const H:=.00042
	return Basis((_form(p+Vector3.RIGHT*H,fill)-_form(p-Vector3.RIGHT*H,fill))/(2.*H),
		(_form(p+Vector3.UP*H,fill)-_form(p-Vector3.UP*H,fill))/(2.*H),
		(_form(p+Vector3.BACK*H,fill)-_form(p-Vector3.BACK*H,fill))/(2.*H))

func _cut(t: PackedInt32Array) -> void:
	var grid:={}
	var pole:=false
	var min_u:=INF
	var max_u:=-INF
	for id in t:
		var az:=_coordinates(position[id]).x/TAU+.5
		min_u=minf(min_u,az)
		max_u=maxf(max_u,az)
	pole=max_u-min_u>.5
	for y in range(STEPS+1):
		for x in range(STEPS+1-y):
			var bary:=Vector3(STEPS-x-y,x,y)/float(STEPS)
			grid[Vector2i(x,y)]=_vertex(t,bary,pole)
	for k in 3:
		var skip:=1<<k
		for y in range(0,STEPS,skip):
			for x in range(0,STEPS-y,skip):
				var a: int=grid[Vector2i(x,y)]
				var b: int=grid[Vector2i(x+skip,y)]
				var c: int=grid[Vector2i(x,y+skip)]
				faces[k].append_array(PackedInt32Array([a,b,c]))
				if x+y<STEPS-skip:
					faces[k].append_array(PackedInt32Array([b,grid[Vector2i(x+skip,y+skip)],c]))

func _vertex(t: PackedInt32Array,b: Vector3,wrap: bool) -> int:
	var p:=position[t[0]]*b.x+position[t[1]]*b.y+position[t[2]]*b.z
	var u:=uv[t[0]]*b.x+uv[t[1]]*b.y+uv[t[2]]*b.z
	var s:=_coordinates(p)
	var az:=s.x/TAU+.5
	if wrap and az<.5:az+=1.
	var key:=str(p.snappedf(.000012),"/",u.snappedf(.000012),"/",roundi(az*4096.))
	if seen.has(key):return int(seen[key])
	var i:=coords.size()
	seen[key]=i
	coords.append(u)
	chart.append(Vector2(az,s.y))
	bones.append_array(PackedInt32Array([neck,0,0,0]))
	weights.append_array(PackedFloat32Array([1.,0.,0.,0.]))
	var n:=(normal[t[0]]*b.x+normal[t[1]]*b.y+normal[t[2]]*b.z).normalized()
	var axis:=Vector3.RIGHT.slide(n).normalized()
	var hand:=1.
	if not tangent.is_empty():
		var tmp:=Vector3.ZERO
		for j in 3:tmp+=Vector3(tangent[4*t[j]],tangent[4*t[j]+1],tangent[4*t[j]+2])*b[j]
		if tmp.slide(n).length_squared()>.0001:axis=tmp.slide(n).normalized()
		hand=tangent[4*t[0]+3]
	if axis.length_squared()<.5:axis=Vector3.UP.slide(n).normalized()
	for j in LEVELS.size():
		var map:=_mapping(p,float(LEVELS[j]))
		var out:=(map.inverse().transposed()*n).normalized()
		var along:=(map*axis).slide(out).normalized()
		shape_p[j].append(_form(p,float(LEVELS[j])))
		shape_n[j].append(out)
		shape_t[j].append_array(PackedFloat32Array([along.x,along.y,along.z,hand]))
	return i

func _skin() -> ShaderMaterial:
	var grain:=FastNoiseLite.new()
	grain.seed=13148
	grain.frequency=1.
	var image:=Image.create_empty(256,224,false,Image.FORMAT_RGB8)
	for y in 224:
		for x in 256:
			var theta:=TAU*((x+.5)/256.-.5)
			var v:=(y+.5)/224.
			var q:=Vector3(sin(theta),v*3.,cos(theta))
			var ripple:=grain.get_noise_3dv(q*38.)
			var pleat:=_fold(theta,v+.0024*ripple)
			var ash:=clampf(.41+.26*grain.get_noise_3dv(q*5.)+.12*ripple,0.,1.)
			image.set_pixel(x,y,Color(clampf(pleat.x,0.,1.),clampf(pleat.y,0.,1.),ash))
	image.generate_mipmaps()
	var grain_map:=PortableCompressedTexture2D.new()
	grain_map.set_keep_compressed_buffer(true)
	grain_map.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	var shader:=Shader.new()
	shader.code=FINISH
	var mat:=ShaderMaterial.new()
	mat.shader=shader
	mat.resource_name="Ashwing's exposed leathery throat"
	mat.set_shader_parameter("throat_hide",grain_map)
	return mat
