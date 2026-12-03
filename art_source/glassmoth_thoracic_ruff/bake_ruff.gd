extends SceneTree
## Cut the charcoal nap from the actual M11 thorax. Retain its sixty original
## flank tufts, pale abdomen, four hinged membranes and separate feeding head.
const SOURCE := "glassmoth|res://assets_external/design_pack_v1/creatures/M11_Glassmoth.glb"
const OUT := "res://assets/characters/glassmoth_thoracic_ruff.res"
const BODY_MAT := &"M11_RecoveryAtlas"

class Patch:
	var a: int
	var b: int
	var c: int

class Cut:
	var p := PackedVector3Array()
	var n := PackedVector3Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	var tangent := PackedFloat32Array()
	var index := PackedInt32Array()

	func put(pos: Vector3, normal: Vector3, pigment: Color) -> int:
		var i := p.size()
		p.append(pos)
		n.append(normal.normalized())
		colors.append(pigment)
		return i

	func face(a: int, b: int, c: int) -> void:
		if (p[b]-p[a]).cross(p[c]-p[a]).dot(n[a]+n[b]+n[c]) > 0:
			index.append_array(PackedInt32Array([a,c,b]))
		else:
			index.append_array(PackedInt32Array([a,b,c]))

	func quad(a: int, b: int, c: int, d: int) -> void:
		face(a,b,c)
		face(a,c,d)

	func surface(mesh: ArrayMesh, bind: int, title: String, material: Material) -> void:
		var bones := PackedInt32Array()
		var weights := PackedFloat32Array()
		bones.resize(p.size()*4)
		weights.resize(p.size()*4)
		for i in p.size():
			bones[i*4]=bind
			weights[i*4]=1.0
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=p
		arrays[Mesh.ARRAY_NORMAL]=n
		arrays[Mesh.ARRAY_COLOR]=colors
		arrays[Mesh.ARRAY_BONES]=bones
		arrays[Mesh.ARRAY_WEIGHTS]=weights
		arrays[Mesh.ARRAY_INDEX]=index
		if not uv.is_empty(): arrays[Mesh.ARRAY_TEX_UV]=uv
		if not tangent.is_empty(): arrays[Mesh.ARRAY_TANGENT]=tangent
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var surface_id := mesh.get_surface_count()-1
		mesh.surface_set_name(surface_id,title)
		if material != null: mesh.surface_set_material(surface_id,material)

var points: PackedVector3Array
var normals: PackedVector3Array
var texcoords: PackedVector2Array
var tangents: PackedFloat32Array
var thorax: Array[Patch] = []
var weights_by_area := PackedFloat64Array()
var area := 0.0
var random := RandomNumberGenerator.new()
var pile := Cut.new()
var velvet := Cut.new()
var hinges: Array[Vector3] = []

func _initialize() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var owner := (load(catalog[SOURCE].path) as PackedScene).instantiate()
	var source := owner.find_child("M11_RuntimeAssembly",true,false) as MeshInstance3D
	var rig := source.get_node_or_null(source.skeleton) as Skeleton3D
	var bind := -1
	for i in source.skin.get_bind_count():
		var b := rig.find_bone(source.skin.get_bind_name(i)) if source.skin.get_bind_name(i) != &"" else source.skin.get_bind_bone(i)
		if b < 0: continue
		var key := str(rig.get_bone_name(b))
		if key == "Body": bind=i
		elif key.begins_with("ForeWing") or key.begins_with("HindWing"):
			hinges.append(source.skin.get_bind_pose(i).affine_inverse().origin)
	var slot := -1
	for i in source.mesh.get_surface_count():
		var mat := source.mesh.surface_get_material(i)
		if mat != null and mat.resource_name == BODY_MAT: slot=i
	if bind < 0 or slot < 0 or hinges.size()!=4:
		_failed(owner,"M11 body and its four genuine hinges are required")
		return
	_index(source.mesh.surface_get_arrays(slot), bind)
	owner.free()
	if thorax.is_empty():
		push_error("Missing closed thoracic island on M11")
		quit(1)
		return
	random.seed=110309
	_undercoat()
	var tufts := 0
	# Area weighting keeps high-valence ellipsoid poles from gathering a tuft
	# at every coincident source vertex.
	for i in 1500:
		var pick := (i+random.randf())*area/1500.0
		var f := thorax[mini(weights_by_area.bsearch(pick), thorax.size()-1)]
		var u := sqrt(random.randf())
		var v := random.randf()
		var pos := (1-u)*points[f.a]+u*(1-v)*points[f.b]+u*v*points[f.c]
		var n := ((1-u)*normals[f.a]+u*(1-v)*normals[f.b]+u*v*normals[f.c]).normalized()
		var density := _coverage(pos)
		if n.y < -0.05 or random.randf()>density or density < 0.075: continue
		_tuft(pos, n, density)
		tufts+=1
	var hair := StandardMaterial3D.new()
	hair.resource_name="Charcoal and pewter moth scales"
	hair.vertex_color_use_as_albedo=true
	hair.vertex_color_is_srgb=true
	hair.roughness=0.90
	hair.metallic_specular=0.20
	var groom := ArrayMesh.new()
	groom.resource_name="Glassmoth — swept thoracic pile"
	velvet.surface(groom,bind,"Underfur",null)
	pile.surface(groom,bind,"Overlapping scales",hair)
	if groom.get_surface_count()!=2 or pile.index.is_empty():
		push_error("Incomplete M11 groom")
		quit(1)
		return
	var err := ResourceSaver.save(groom,OUT,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if err==OK: print("Cooked ", OUT, ", ", tufts, " swept tufts, ", (velvet.index.size()+pile.index.size())/3, " triangles, ", FileAccess.get_file_as_bytes(OUT).size(), " bytes")
	else: push_error(error_string(err))
	quit(err)

func _failed(owner: Node, why: String) -> void:
	owner.free()
	push_error(why)
	quit(1)

func _index(a: Array, bind: int) -> void:
	points=a[Mesh.ARRAY_VERTEX]
	normals=a[Mesh.ARRAY_NORMAL]
	texcoords=a[Mesh.ARRAY_TEX_UV]
	if a[Mesh.ARRAY_TANGENT]!=null: tangents=a[Mesh.ARRAY_TANGENT]
	var indices: PackedInt32Array=a[Mesh.ARRAY_INDEX]
	var bones: PackedInt32Array=a[Mesh.ARRAY_BONES]
	var skin: PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
	var stride:=bones.size()/points.size()
	var full:=PackedByteArray()
	full.resize(points.size())
	for i in points.size():
		for j in stride:
			if bones[i*stride+j]==bind and skin[i*stride+j]>.99: full[i]=1
	# Weld atlas seams only in this offline island search. The output retains
	# the untouched individual UVs on either side of every original seam.
	var adjacency: Dictionary={}
	var faces: Array[Patch]=[]
	var highest:=-INF
	var seed_id:=-1
	for i in range(0,indices.size(),3):
		var f:=Patch.new()
		f.a=indices[i]; f.b=indices[i+1]; f.c=indices[i+2]
		if full[f.a]*full[f.b]*full[f.c]==0: continue
		var id:=faces.size()
		faces.append(f)
		for k: int in [f.a,f.b,f.c]:
			var weld:=Vector3i((points[k]*100000.).round())
			if not adjacency.has(weld): adjacency[weld]=[]
			adjacency[weld].append(id)
			if points[k].y>highest:
				highest=points[k].y
				seed_id=id
	if seed_id<0:return
	var stack: Array[int]=[seed_id]
	var visited: Dictionary={seed_id:true}
	while not stack.is_empty():
		var f:=faces[stack.pop_back()]
		var measure:=(points[f.b]-points[f.a]).cross(points[f.c]-points[f.a]).length()*.5
		if measure>0.00000001:
			thorax.append(f)
			area+=measure
			weights_by_area.append(area)
		for k: int in [f.a,f.b,f.c]:
			for neighbor: int in adjacency[Vector3i((points[k]*100000.).round())]:
				if visited.has(neighbor):continue
				visited[neighbor]=true
				stack.append(neighbor)

func _coverage(p: Vector3) -> float:
	# The native lateral fringe reaches y=.674. Blend into its tips without
	# cutting over the eyes or moving membranes on either side of this saddle.
	var cover:=smoothstep(.615,.680,p.y)*smoothstep(-.233,-.145,p.z)*(1.-smoothstep(.135,.194,p.z))
	for pin in hinges:
		cover*=smoothstep(.046,.083,p.distance_to(pin))
	return cover

func _undercoat() -> void:
	var map: Dictionary={}
	for f in thorax:
		if maxf(_coverage(points[f.a]),maxf(_coverage(points[f.b]),_coverage(points[f.c])))<.01: continue
		for k: int in [f.a,f.b,f.c]:
			if map.has(k):continue
			var coverage:=_coverage(points[k])
			# Tint the true private body atlas. Its native pattern, UV seams,
			# tangent frame and old bordering tufts survive underneath.
			var shade:=Color.WHITE.lerp(Color(.50,.53,.54),coverage)
			map[k]=velvet.put(points[k]+normals[k]*(.00065+.00165*coverage),normals[k],shade)
			velvet.uv.append(texcoords[k])
			if not tangents.is_empty():
				velvet.tangent.append_array(tangents.slice(k*4,k*4+4))
		velvet.face(map[f.a],map[f.b],map[f.c])

func _tuft(p: Vector3,n: Vector3,density: float) -> void:
	# The small overlapping bunches sweep away from the face. A centre part
	# throws guard hairs to either shoulder. Each one splays into two fine tips.
	var lateral:=tanh((p.x+.006*sin(p.z*24.))/.045)
	var flow:=Vector3(.63*lateral,-.21,-1.).slide(n).normalized()
	var across:=n.cross(flow).normalized()
	flow=(flow+across*random.randf_range(-.20,.20)).normalized()
	across=n.cross(flow).normalized()
	var length:=random.randf_range(.029,.052)*lerpf(.61,1.,density)
	var height:=random.randf_range(.012,.026)*density
	var width:=random.randf_range(.0031,.0070)*lerpf(.68,1.,density)
	var shaft:=random.randf_range(.10,.35)
	if random.randf()<.14: shaft=random.randf_range(.40,.55)
	var grey:=Color("#282628").lerp(Color("#aaa28c"),shaft)
	var root:=p+n*.0010
	var rows: Array[Vector3i]=[]
	for phase: float in [0.,.29,.65]:
		var hump:=height*(sin(phase*PI)*.63+phase*.26)
		var at:=root+flow*length*phase+n*hump
		var halfwidth:=width*(.22+.76*sin(phase*PI))
		var row:=Vector3i()
		for k in 3:
			var signed_width:=k-1
			var normal:=(n+across*(signed_width*.36)+flow*(.35*phase)).normalized()
			var along:=halfwidth*.31 if k==1 else 0.
			var tint:=grey.darkened(.21*(1.-phase)+.11*absf(signed_width))
			row[k]=pile.put(at+across*signed_width*halfwidth+n*along,normal,tint)
		rows.append(row)
	for i in 2:
		for k in 2: pile.quad(rows[i][k],rows[i+1][k],rows[i+1][k+1],rows[i][k+1])
	for k in 2:
		var side:=-.65 if k==0 else .55
		var end:=root+flow*length*(1.0 if k==0 else .94)+across*width*side+n*height*random.randf_range(.22,.54)
		var tip:=pile.put(end,(n+flow*.43+across*side*.32).normalized(),grey.lightened(.055))
		pile.face(rows[2][k],tip,rows[2][k+1])
