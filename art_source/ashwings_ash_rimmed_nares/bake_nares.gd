extends SceneTree

const SOURCE := "ashwing_boss|res://assets_external/design_pack_v1/creatures/M07_Ashwing_Carrion_Drake.glb"
const OUT := "res://assets/characters/ashwings_ash_rimmed_nares.res"
const RADII := [0.,.19,.37,.49,.59,.72,.87,1.0]
const AROUND := 36
const FINISH := """shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/monster_pigment_common.gdshaderinc"
void fragment(){
	#include "res://shaders/monster_pigment_surface.gdshaderinc"
	vec2 p = (UV2-.5)*2.;
	float r = length(p);
	float theta = atan(p.y,p.x);
	float fracture = sin(theta*5.+.6)*.034 + sin(theta*11.-.2)*.029;
	float shelf = r + fracture;
	float hole = (1.-smoothstep(.35,.55,shelf));
	ALBEDO = mix(ALBEDO,vec3(.019,.015,.012)+ALBEDO*.15,.96*hole);
	float grit = .50+.24*sin(35.*p.x+16.*p.y)*cos(42.*p.y-9.*p.x)+.18*sin(31.*theta+8.*r)*cos(56.*r);
	float ledge = smoothstep(.43,.57,shelf)*(1.-smoothstep(.69,.92,shelf));
	float caught = smoothstep(-.43,.37,p.y+.20*p.x+.27*sin(theta*3.+.67));
	float grain = smoothstep(.27,.62,grit+.18*caught);
	float ash = ledge*mix(.22,.93,caught)*grain;
	ALBEDO = mix(ALBEDO,mix(vec3(.27,.246,.204),vec3(.56,.53,.45),clamp(grit,0.,1.)),ash);
	ROUGHNESS = mix(ROUGHNESS,.95,clamp(ash+.64*hole,0.,1.));
	SPECULAR *= 1.-.65*ash-.21*hole;
}
"""
var source: Array
var candidates := PackedInt32Array()
var head := -1
var points := PackedVector3Array()
var open_points := PackedVector3Array()
var uv := PackedVector2Array()
var chart := PackedVector2Array()
var weights := PackedFloat32Array()
var bones := PackedInt32Array()
var faces := PackedInt32Array()

func _initialize() -> void:
	var rows: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var animal := (load(rows[SOURCE].path) as PackedScene).instantiate()
	var skin := animal.find_child("M07_CompiledPrivateBody",true,false) as MeshInstance3D
	if skin == null: animal.free(); quit(1); return
	for i in skin.skin.get_bind_count():
		if skin.skin.get_bind_name(i) == &"Head": head = i
	source = skin.mesh.surface_get_arrays(0)
	var index: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	var pos: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	for j in range(0,index.size(),3):
		var a := pos[index[j]]
		var b := pos[index[j+1]]
		var c := pos[index[j+2]]
		if maxf(a.z,maxf(b.z,c.z)) > 1.30 and maxf(a.y,maxf(b.y,c.y)) > 3.81:
			candidates.append(j)
	animal.free()
	if head < 0 or candidates.is_empty(): quit(1); return
	for side: float in [-1.,1.]:
		if not _naris(side):
			push_error("The ash rim must sit on the original M07 upper bill.")
			quit(1); return
	var base := []
	base.resize(Mesh.ARRAY_MAX)
	base[Mesh.ARRAY_VERTEX] = points
	var rest_normals := _normals(points)
	base[Mesh.ARRAY_NORMAL] = rest_normals
	base[Mesh.ARRAY_TEX_UV] = uv
	base[Mesh.ARRAY_TEX_UV2] = chart
	base[Mesh.ARRAY_BONES] = bones
	base[Mesh.ARRAY_WEIGHTS] = weights
	base[Mesh.ARRAY_INDEX] = faces
	var opened := []
	opened.resize(Mesh.ARRAY_MAX)
	var open_normals := _normals(open_points)
	for i in points.size():
		open_points[i] -= points[i]
		open_normals[i] -= rest_normals[i]
	opened[Mesh.ARRAY_VERTEX] = open_points
	opened[Mesh.ARRAY_NORMAL] = open_normals
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Pale mill ash around the drake’s nostrils"
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	mesh.add_blend_shape(&"DrawInAir")
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,base,[opened])
	var shader := Shader.new()
	shader.code = FINISH
	var finish := ShaderMaterial.new()
	finish.shader = shader
	mesh.surface_set_material(0,finish)
	var result := ResourceSaver.save(mesh,OUT,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("M07 ash at the nares: ",points.size()," original-bill contacts; ",error_string(result))
	quit(result)

func _contact(side: float, y: float, z: float) -> Dictionary:
	var pos: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	var colors: PackedVector2Array = source[Mesh.ARRAY_TEX_UV]
	var n: PackedVector3Array = source[Mesh.ARRAY_NORMAL]
	var joints: PackedInt32Array = source[Mesh.ARRAY_BONES]
	var mix: PackedFloat32Array = source[Mesh.ARRAY_WEIGHTS]
	var stride := int(joints.size()/pos.size())
	var best := -INF
	var result := {}
	var start := Vector3(side*.62,y,z)
	for face in candidates:
		var a := idx[face]
		var b := idx[face+1]
		var c := idx[face+2]
		var cut: Variant = Geometry3D.ray_intersects_triangle(start,Vector3.LEFT*side,pos[a],pos[b],pos[c])
		if cut == null or (cut as Vector3).x*side <= best: continue
		var contact: Vector3 = cut
		var bary := Geometry3D.get_triangle_barycentric_coords(contact,pos[a],pos[b],pos[c])
		if not bary.is_finite(): continue
		var binding := 0.
		for j in 3:
			var corner := idx[face+j]*stride
			for k in stride:
				if joints[corner+k] == head: binding += bary[j]*mix[corner+k]
		if binding < .998: continue
		best = contact.x*side
		result = {"p":contact,"n":(n[a]*bary.x+n[b]*bary.y+n[c]*bary.z).normalized(),
			"uv":colors[a]*bary.x+colors[b]*bary.y+colors[c]*bary.z}
	return result

func _naris(side: float) -> bool:
	var first := points.size()
	for ring in RADII.size():
		var r := float(RADII[ring])
		var count := 1 if ring == 0 else AROUND
		for j in count:
			var a := TAU*j/float(AROUND)
			var h := sin(a)*r
			var length := cos(a)*r
			# The front tapers. The wider lee of the rear lip catches most ash.
			var uneven := 1.+.035*sin(3.*a+side*.37)+.026*cos(5.*a)
			var height := .024*h*(1.-.17*length)*uneven
			var y := 3.865+height-.009*length+.002*side
			var z := 1.363+.047*length*uneven+.002*h
			var rest := _contact(side,y,z)
			var intake := _contact(side,y+.0075*h*(1.-smoothstep(.59,1.,r)),z+.003*length*(1.-r))
			if rest.is_empty() or intake.is_empty(): return false
			var ridge := exp(-pow((r-.61)/.177,2.))
			var ledge := .0009+.0088*ridge*(1.+.29*sin(a))
			points.append(rest.p+rest.n*ledge)
			open_points.append(intake.p+intake.n*(ledge+.0023*ridge))
			uv.append(rest.uv)
			chart.append(Vector2(length,h)*.5+Vector2(.5,.5))
			weights.append_array(PackedFloat32Array([1.,0.,0.,0.]))
			bones.append_array(PackedInt32Array([head,0,0,0]))
	for j in AROUND:
		var next := (j+1)%AROUND
		_face(first, first+1+j,first+1+next,side)
		for ring in range(1,RADII.size()-1):
			var inner := first+1+(ring-1)*AROUND
			var outer := inner+AROUND
			_face(inner+j,outer+j,outer+next,side)
			_face(inner+j,outer+next,inner+next,side)
	return true

func _face(a: int,b: int,c: int,side: float) -> void:
	var normal := (points[c]-points[a]).cross(points[b]-points[a])
	faces.append_array(PackedInt32Array([a,c,b] if normal.x*side<0. else [a,b,c]))

func _normals(v: PackedVector3Array) -> PackedVector3Array:
	var n := PackedVector3Array()
	n.resize(v.size())
	for j in range(0,faces.size(),3):
		var a := faces[j]
		var b := faces[j+1]
		var c := faces[j+2]
		var normal := (v[c]-v[a]).cross(v[b]-v[a])
		n[a]+=normal; n[b]+=normal; n[c]+=normal
	for i in n.size(): n[i]=n[i].normalized()
	return n
