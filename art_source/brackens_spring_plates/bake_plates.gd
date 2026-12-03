extends SceneTree

## The registered companion's six paired shell rows, in their own skin space.
## The plate atlas tile is also used on the tail. Body bind and welded shell
## boundaries, rather than the material name alone, separate the actual back.
const COMPANION := "res://assets_external/characters_prepared/companions/bracken.scn"
const OUTPUT := "res://assets/companions/brackens_spring_plates.res"
const CELL := 104
const TILE_LOW := Vector2(.01314,.02064)
const TILE_SIZE := Vector2(.22372,.45872)
const FINISH := """shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D autumn_coat : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D layers : filter_linear_mipmap, repeat_disable;
uniform vec4 old_tint : source_color = vec4(1.0);
uniform vec4 copper : source_color = vec4(.572,.361,.236,1.0);
void fragment(){
	vec3 base = texture(autumn_coat,UV).rgb * old_tint.rgb;
	vec3 bands = texture(layers,UV2).rgb;
	float lip = bands.g * COLOR.r;
	vec3 ash = base * (.73 + .24 * bands.r);
	// An exposed mineral edge picks up the actual light on the bevel.
	// The broad face stays dry and oxidized as the creature turns.
	ALBEDO = mix(ash, copper.rgb * (.68 + .32*bands.b), lip*.90);
	METALLIC = .73*lip;
	ROUGHNESS = mix(.95 - .085*bands.r, .33+.18*(1.-bands.b), lip);
	SPECULAR = mix(.23,.49,lip);
}
"""

var vertices: PackedVector3Array
var normals: PackedVector3Array
var original_uv: PackedVector2Array
var triangles: PackedInt32Array
var joints: PackedInt32Array
var weights: PackedFloat32Array
var stride: int
var body_slot := -1
var lathe := SurfaceTool.new()
var grain := FastNoiseLite.new()
var layers := Image.create_empty(4*CELL,3*CELL,false,Image.FORMAT_RGB8)
var profiles := {}
var best := -INF
var edge_point := Vector3.ZERO
var edge_normal := Vector3.ZERO

func _initialize() -> void:
	var actor := (load(COMPANION) as PackedScene).instantiate()
	var body := actor.find_child("M13_CompiledPrivateBody",true,false) as MeshInstance3D
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	var body_bone := rig.find_bone("Body")
	for i in body.skin.get_bind_count():
		if body.skin.get_bind_name(i)==&"Body" or (body_bone>=0 and body.skin.get_bind_bone(i)==body_bone):
			body_slot=i
			break
	var a := body.mesh.surface_get_arrays(0)
	vertices=a[Mesh.ARRAY_VERTEX]
	normals=a[Mesh.ARRAY_NORMAL]
	original_uv=a[Mesh.ARRAY_TEX_UV]
	triangles=a[Mesh.ARRAY_INDEX]
	joints=a[Mesh.ARRAY_BONES]
	weights=a[Mesh.ARRAY_WEIGHTS]
	stride=joints.size()/vertices.size()
	actor.free()
	if body_slot<0:
		push_error("Bracken’s registered companion needs its original Body bind")
		quit(1)
		return
	grain.seed=3311279
	grain.frequency=1.
	grain.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	lathe.begin(Mesh.PRIMITIVE_TRIANGLES)
	_find_dorsal_islands()
	if profiles.size()!=12 or not is_finite(best):
		push_error("Expected six true pairs on the torso and a physical copper shoulder seam. Found %d islands." % profiles.size())
		quit(1)
		return
	lathe.set_material(_material())
	lathe.index()
	var mesh := lathe.commit()
	mesh.resource_name="Bracken’s overlapping spring back plates"
	mesh.surface_set_name(0,"Scalloped ash and exposed copper")
	mesh.set_meta(&"dorsal_edge",{"point":edge_point,"normal":edge_normal,"joint":body_slot,"bone":&"Body"})
	var err := ResourceSaver.save(mesh,OUTPUT,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Spring growth on ",profiles.size()," private Body-bound plates. Dorsal edge ",edge_point," outward ",edge_normal,". ",error_string(err))
	quit(err)

func _on_back(index: int) -> bool:
	var uv := original_uv[index]
	if uv.x >= .25 or uv.y >= .50 or vertices[index].y<.54: return false
	var body_share:=0.
	for k in stride:
		if joints[index*stride+k]==body_slot: body_share+=weights[index*stride+k]
	return body_share>.999

func _find_dorsal_islands() -> void:
	var joins := {}
	var faces := PackedInt32Array()
	for k in range(0,triangles.size(),3):
		if not _on_back(triangles[k]) or not _on_back(triangles[k+1]) or not _on_back(triangles[k+2]): continue
		faces.append(k)
		for i in 3:
			var key := vertices[triangles[k+i]].snappedf(.000015)
			if not joins.has(key): joins[key]=[]
			joins[key].append(k)
	var seen := {}
	for start in faces:
		if seen.has(start): continue
		var queue: Array[int]=[start]
		var members := PackedInt32Array()
		var extent := AABB(vertices[triangles[start]],Vector3.ZERO)
		while not queue.is_empty():
			var k: int=queue.pop_back()
			if seen.has(k): continue
			seen[k]=true
			members.append(k)
			for j in 3:
				var p := vertices[triangles[k+j]]
				extent=extent.expand(p)
				var key:=p.snappedf(.000015)
				if not joins.has(key): continue
				queue.append_array(joins[key])
				joins.erase(key)
		var c:=extent.get_center()
		if absf(c.x)<.06 or extent.size.x<.20 or extent.size.z<.20: continue
		var row:=roundi((.35-c.z)/.19)
		if row<0 or row>=6: continue
		var side:=signf(c.x)
		var id:=2*row+(1 if side>0. else 0)
		if profiles.has(id): continue
		var profile:={"center":c,"radius":extent.size*.5,"row":row,"side":side,"id":id,
			"cell":Vector2(id%4,id/4),"phase":fposmod(1.71*id+.37,TAU)}
		profiles[id]=profile
		_paint_one(profile)
		for k in members: _face(k,profile)

func _shape(p: Vector3, f: Dictionary) -> Vector3:
	var c: Vector3=f.center
	var r: Vector3=f.radius
	var q:=Vector2((p.x-c.x)/r.x,(p.z-c.z)/r.z)
	var s:=float(f.side)
	var phase:=float(f.phase)
	var row:=float(f.row)
	var radius:=q.length()
	var theta:=atan2(-q.y,s*q.x)
	var edge:=smoothstep(.32,.99,radius)
	# Mineral grows toward tail and flank. Three shallow lobes separated by
	# worn hollows; neighboring original shields have different profiles.
	var free:=smoothstep(-.49,.85,s*q.x*.64-q.y*.57)
	var scallop:=.53+.22*cos(4.*theta+phase)+.16*cos(7.*theta-.51*phase)+.09*sin(2.*theta+phase)
	var spread:=(.0035+free*(.010+.013*scallop))*(1.-.052*row)
	var lay:=.0030+free*.0063
	var top:=clampf((p.y-c.y)/r.y*.5+.5,0.,1.)
	var crown:=top*(.0085+.0115*(1.-.097*row))*(.81+.19*sin(2.*theta+phase)*radius)
	var lift:=crown+free*edge*(.003+.006*scallop)
	var radial:=q.normalized()
	return p+Vector3(radial.x*spread*edge,lift-.00105*(1.-top),radial.y*spread*edge-lay*edge)

func _shape_normal(p: Vector3,n: Vector3,f: Dictionary) -> Vector3:
	# Transport the existing cut normals through the same sculpt. Duplicated
	# seams keep their original sharp face while occupying one common point.
	const H:=.00023
	var bx:=(_shape(p+Vector3.RIGHT*H,f)-_shape(p-Vector3.RIGHT*H,f))/(2.*H)
	var by:=(_shape(p+Vector3.UP*H,f)-_shape(p-Vector3.UP*H,f))/(2.*H)
	var bz:=(_shape(p+Vector3.BACK*H,f)-_shape(p-Vector3.BACK*H,f))/(2.*H)
	return (Basis(bx,by,bz).inverse().transposed()*n).normalized()

func _face(k: int,f: Dictionary) -> void:
	var points:=PackedVector3Array()
	var source_normals:=PackedVector3Array()
	var coords:=PackedVector2Array()
	for i in 3:
		var index:=triangles[k+i]
		points.append(vertices[index])
		source_normals.append(normals[index])
		coords.append(original_uv[index])
	# Mid-edges follow the actual facets. A carved front takes a shallow
	# scallop between existing rim corners without changing the old islands.
	_emit_face(points,source_normals,coords,f, [Vector3(1,0,0),Vector3(.5,.5,0),Vector3(.5,0,.5)])
	_emit_face(points,source_normals,coords,f, [Vector3(.5,.5,0),Vector3(0,1,0),Vector3(0,.5,.5)])
	_emit_face(points,source_normals,coords,f, [Vector3(.5,0,.5),Vector3(0,.5,.5),Vector3(0,0,1)])
	_emit_face(points,source_normals,coords,f, [Vector3(.5,.5,0),Vector3(0,.5,.5),Vector3(.5,0,.5)])

func _emit_face(p: PackedVector3Array,n: PackedVector3Array,uv: PackedVector2Array,f: Dictionary,corners: Array) -> void:
	for b: Vector3 in corners:
		var source:=p[0]*b.x+p[1]*b.y+p[2]*b.z
		var source_n: Vector3=(n[0]*b.x+n[1]*b.y+n[2]*b.z).normalized()
		var u:=uv[0]*b.x+uv[1]*b.y+uv[2]*b.z
		var chart: Vector2=((u-TILE_LOW)/TILE_SIZE).clamp(Vector2.ZERO,Vector2.ONE)
		var cell: Vector2=f.cell
		var sample_uv: Vector2=(cell*CELL+Vector2(2,2)+chart*float(CELL-4))/Vector2(layers.get_size())
		var sculpt:=_shape(source,f)
		var normal:=_shape_normal(source,source_n,f)
		var exposed:=smoothstep(-.25,.58,normal.y)
		lathe.set_normal(normal)
		lathe.set_uv(u)
		lathe.set_uv2(sample_uv)
		lathe.set_color(Color(exposed,1.,1.))
		lathe.set_bones(PackedInt32Array([body_slot,0,0,0]))
		lathe.set_weights(PackedFloat32Array([1.,0.,0.,0.]))
		lathe.add_vertex(sculpt)
		if f.id==3 and normal.x>.35 and normal.y>.37 and sculpt.x>.26:
			var pixel:=Vector2i(sample_uv*Vector2(layers.get_size()))
			var deposit:=layers.get_pixelv(pixel).g
			var score:=deposit*exposed-.9*absf(normal.z+.22)-.3*absf(normal.y-.68)
			if deposit>.56 and score>best:
				best=score
				edge_point=sculpt
				edge_normal=normal

func _paint_one(f: Dictionary) -> void:
	var offset:=Vector2i(f.cell)*CELL
	var phase:=float(f.phase)
	for y in CELL:
		for x in CELL:
			var q:=((Vector2(x+.5,y+.5)-Vector2(2,2))/float(CELL-4)-Vector2(.5,.5))*2.
			var angle:=atan2(-q.y,float(f.side)*q.x)
			var radius:=q.length()
			var irregular:=grain.get_noise_3dv(Vector3(q.x*5.,q.y*5.,float(f.id)*7.))
			var speck:=grain.get_noise_3dv(Vector3(q.x*44.,q.y*44.,float(f.id)))
			var traced:=radius+.017*irregular+.005*sin(6.*angle+phase)
			var outward:=smoothstep(-.60,.72,q.x*float(f.side)*.67-q.y*.46)
			var seam:=.890+.019*cos(3.*angle-phase)+.012*sin(6.*angle+phase)
			var lip:=1.-smoothstep(.020,.070,absf(traced-seam))
			var tip:=smoothstep(.927,.977,traced)*(1.-smoothstep(.997,1.030,traced))
			var interruptions:=.54*cos(3.*angle+.7*phase)+.32*sin(5.*angle-phase)+.36*irregular+.14*speck
			var reveal:=smoothstep(-.34,.34,interruptions)*(.22+.78*outward)
			var copper:=clampf((lip*.98+tip*.49)*reveal,0.,1.)
			var grain_mask:=clampf(.41+.23*irregular+.13*speck+.08*sin(104.*traced+2.*irregular),0.,1.)
			var polished:=clampf(.67+.24*irregular+.18*speck,0.,1.)
			layers.set_pixel(offset.x+x,offset.y+y,Color(grain_mask,copper,polished))

func _material() -> ShaderMaterial:
	layers.generate_mipmaps()
	var map:=PortableCompressedTexture2D.new()
	map.set_keep_compressed_buffer(true)
	map.create_from_image(layers,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	var shader:=Shader.new()
	shader.code=FINISH
	var material:=ShaderMaterial.new()
	material.shader=shader
	material.resource_name="Ash patina over an interrupted copper bevel"
	material.set_shader_parameter("layers",map)
	return material
