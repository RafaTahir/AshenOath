extends SceneTree
## The tongs and hammer keeper already occupy Tor's front apron. Hang the
## little wedge bag from the original belt around his left rear quarter.
const SOURCE := "res://assets_external/characters_prepared/opening/tor_forge_apron.res"
const C04 := "blacksmith_tor|res://assets_external/design_pack_v1/humans/C04_Blacksmith_Tor.glb"
const OUTPUT := "res://assets/characters/tors_wedge_bag.res"
const ANGLE := 2.02
const HIDE := Color("#704c37")
const WORN := Color("#917253")
const LINING := Color("#483d34")
const WAXED := Color("#a28b69")
const IRON := Color("#555858")
const BRIGHT := Color("#92948d")
const SECTIONS := 30
var out := Vector3(sin(ANGLE),0.,cos(ANGLE))
var along := Vector3(cos(ANGLE),0.,-sin(ANGLE))
var skin: PackedVector3Array
var joints: PackedInt32Array
var weights: PackedFloat32Array
var stride: int
var faces: Array[Vector3i] = []
var cache := {}
var pelvic_slot: int
var missed := false
var tool: SurfaceTool


func _initialize() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var donor := (load(str(catalog[C04].path)) as PackedScene).instantiate()
	var body := donor.find_child("C04_MotionFittedAssembly",true,false) as MeshInstance3D
	var apparel := load(SOURCE) as ArrayMesh
	var error := _make(body,apparel) if body != null and body.skin != null and apparel != null else ERR_INVALID_DATA
	donor.free()
	if error != OK: push_error("Could not fit Tor's wedge bag: " + error_string(error))
	quit(error)


func _make(body: MeshInstance3D, apparel: ArrayMesh) -> int:
	pelvic_slot=-1
	for i in body.skin.get_bind_count():
		if body.skin.get_bind_name(i) == &"pelvis": pelvic_slot=i; break
	if pelvic_slot<0: return ERR_INVALID_DATA
	# This native surface contains Tor's waistbelt, work shirt and trousers.
	# Fit past the shirt's lower flare as well as the belt.
	var arrays := apparel.surface_get_arrays(2)
	skin=arrays[Mesh.ARRAY_VERTEX]
	joints=arrays[Mesh.ARRAY_BONES]
	weights=arrays[Mesh.ARRAY_WEIGHTS]
	stride=int(joints.size()/skin.size())
	var triangles: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	for i in range(0,triangles.size(),3):
		var f := Vector3i(triangles[i],triangles[i+1],triangles[i+2])
		var a:=skin[f.x]
		var b:=skin[f.y]
		var c:=skin[f.z]
		if maxf(a.x,maxf(b.x,c.x))<.04 or minf(a.y,minf(b.y,c.y))>1.18 or maxf(a.y,maxf(b.y,c.y))<.79: continue
		faces.append(f)
	_begin("Oiled oxhide, welt and waxed thread",.85,0.)
	_bag()
	_loops()
	_seams()
	var mesh := _finish()
	_begin("Hammered wrought iron",.62,.70)
	_wedge(-.022,.029,.010,-.12)
	_wedge(.026,.022,.013,.19)
	_finish(mesh)
	if missed: return ERR_INVALID_DATA
	mesh.resource_name="Tor's work bag with iron wedges"
	mesh.surface_set_name(0,"Soft hide with a rolled lip")
	mesh.surface_set_name(1,"Two peened wedge heads")
	var result:=ResourceSaver.save(mesh,OUTPUT,ResourceSaver.FLAG_COMPRESS)
	if result==OK:
		var file:=FileAccess.open(OUTPUT,FileAccess.READ)
		print("Tor's fitted wedge bag: ",file.get_length()," bytes")
	return result


func _begin(label: String, rough: float, metal: float) -> void:
	var mat:=StandardMaterial3D.new()
	mat.resource_name=label
	mat.roughness=rough
	mat.metallic=metal
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	tool=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(mat)


func _finish(mesh: ArrayMesh = null) -> ArrayMesh:
	tool.generate_normals()
	tool.index()
	return tool.commit(mesh)


func _contact(u: float,y: float) -> Dictionary:
	var key:=Vector2(u,y)
	if cache.has(key): return cache[key]
	var origin:=Vector3(0.,y,-.03)+along*u+out*.49
	var near:=INF
	var tri:=Vector3i(-1,-1,-1)
	var touch:=Vector3.ZERO
	for f in faces:
		if y<minf(skin[f.x].y,minf(skin[f.y].y,skin[f.z].y)) or y>maxf(skin[f.x].y,maxf(skin[f.y].y,skin[f.z].y)): continue
		var p: Variant=Geometry3D.ray_intersects_triangle(origin,-out,skin[f.x],skin[f.y],skin[f.z])
		if p is Vector3 and origin.distance_squared_to(p)<near:
			tri=f
			near=origin.distance_squared_to(p)
			touch=p
	if tri.x<0:
		missed=true
		return {"p":origin,"bind":{pelvic_slot:1.}}
	var b:=Geometry3D.get_triangle_barycentric_coords(touch,skin[tri.x],skin[tri.y],skin[tri.z])
	var bind:={}
	for c in 3:
		for slot in stride:
			var k:=tri[c]*stride+slot
			var w:=maxf(0.,b[c])*weights[k]
			if w>.0001: bind[joints[k]]=float(bind.get(joints[k],0.))+w
	var result:={"p":touch,"bind":bind}
	cache[key]=result
	return result


func _vertex(p: Vector3, color: Color, bind: Dictionary = {}) -> Array:
	return [p,color,bind]


func _emit(v: Array) -> void:
	var blend: Dictionary = v[2]
	if blend.is_empty(): blend={pelvic_slot:1.}
	var ranked:=blend.keys()
	ranked.sort_custom(func(a,b): return blend[a]>blend[b])
	var ids:=PackedInt32Array([0,0,0,0])
	var vals:=PackedFloat32Array([0,0,0,0])
	var total:=0.
	for i in mini(4,ranked.size()):
		ids[i]=ranked[i]
		vals[i]=blend[ids[i]]
		total+=vals[i]
	for i in 4: vals[i]/=total
	tool.set_bones(ids)
	tool.set_weights(vals)
	tool.set_color(v[1])
	tool.add_vertex(v[0])


func _face(a: Array,b: Array,c: Array,d: Array,normal: Vector3) -> void:
	var ab: Vector3=b[0]-a[0]
	var ac: Vector3=c[0]-a[0]
	var order:=[a,c,b,a,d,c] if ab.cross(ac).dot(normal)>0. else [a,b,c,a,c,d]
	for v: Array in order: _emit(v)


func _back(u: float,y: float) -> Vector3:
	# A filled bag hangs plumb beneath the bulky shirt hem rather than
	# tapering in to follow the bare thigh underneath.
	var lower: Vector3=_contact(u,y).p
	var hem: Vector3=_contact(u,.995).p
	var seat:=maxf(out.dot(lower),out.dot(hem)-(.004+.012*clampf((.995-y)/.16,0.,1.)))
	return lower+out*(seat-out.dot(lower)+.004)


func _body_point(a: float,height: float,half_width: float,back: float,depth: float) -> Vector3:
	var f:=(sin(a)+1.)*.5
	var u:=half_width*cos(a) + .004*(1.-smoothstep(.84,1.,height))
	var gusset:= .0027*cos(3.*a+.4)*sin(PI*f)
	var crease:=.0025*sin(8.*a+height*11.)*smoothstep(.83,.89,height)
	var y:=height+.002*u/.07+.0027*sin(a*2.+.15)*f
	return _back(u,y)+out*(back+depth*f+gusset+crease)


func _bag() -> void:
	# A leather envelope sewn around an inset sole. The rear rises higher
	# than the front lip. Iron and the shadowed lining share a real opening.
	var rows:=[Vector4(.843,.045,.005,.029),Vector4(.847,.053,.002,.042),
		Vector4(.863,.060,.001,.050),Vector4(.89,.067,0.,.059),
		Vector4(.936,.071,0.,.063),Vector4(.975,.071,0.,.059),
		Vector4(.994,.069,0.,.056),Vector4(.997,.069,-.0008,.0578),
		Vector4(1.001,.068,.0005,.055), Vector4(1.000,.066,.0028,.050),
		Vector4(.996,.064,.004,.047),Vector4(.965,.062,.005,.046),
		Vector4(.92,.052,.006,.040)]
	for j in range(rows.size()-1):
		for k in SECTIONS:
			var a:=TAU*k/SECTIONS
			var b:=TAU*(k+1)/SECTIONS
			var shell: Array[Array]=[]
			for q in [[j,a],[j,b],[j+1,b],[j+1,a]]:
				var r: Vector4=rows[q[0]]
				var angle: float=q[1]
				var top_dip:=smoothstep(.938,.997,r.x)*(.006-.011*sin(angle))
				var tone:=LINING if int(q[0])>=10 else HIDE
				if int(q[0]) in [1,7,8,9]: tone=WORN
				var scuff:=.055*(.5+.5*cos(4.*angle+r.x*25.))+.04*maxf(0.,sin(angle-1.))
				tone=tone.lerp(WORN,scuff) if int(q[0])<10 else tone.darkened(.16*maxf(0.,sin(angle)))
				shell.append(_vertex(_body_point(angle,r.x+top_dip,r.y,r.z,r.w),tone))
			var radial:=along*cos((a+b)*.5)+out*sin((a+b)*.5)
			var n:=Vector3.UP if j in [7,8] else (-radial if j>=9 else radial)
			_face(shell[0],shell[1],shell[2],shell[3],n)
	for k in SECTIONS:
		var a:=TAU*k/SECTIONS
		var b:=TAU*(k+1)/SECTIONS
		for spec: Vector4 in [rows.front(),rows.back()]:
			var p:=_body_point(a,spec.x,spec.y,spec.z,spec.w)
			var q:=_body_point(b,spec.x,spec.y,spec.z,spec.w)
			var center:=_back(0.,spec.x)+out*(spec.z+.5*spec.w)
			var inside:=is_equal_approx(spec.x,.92)
			var tone:=LINING.darkened(.26) if inside else HIDE.darkened(.15)
			var n:=Vector3.UP if inside else Vector3.DOWN
			var tri:=[p,q,center] if (q-p).cross(center-p).dot(n)<0. else [q,p,center]
			for pos: Vector3 in tri: _emit(_vertex(pos,tone))


func _loops() -> void:
	for sign_: int in [-1,1]:
		var rings: Array[Array] = []
		for profile: Vector2 in [Vector2(1.044,-.003),Vector2(1.107,-.002),Vector2(1.119,.002),
				Vector2(1.120,.007),Vector2(1.111,.011),Vector2(1.062,.011),
				Vector2(1.035,.012),Vector2(1.01,.008),Vector2(.986,.009)]:
			var ring: Array=[]
			for x: float in [-.0095,-.0075,.0075,.0095]:
				var u:=sign_*.041+x
				var anchor:=_contact(u,profile.x)
				var p: Vector3=anchor.p
				if profile.x<1.04: p=p.lerp(_back(u,profile.x),1.-smoothstep(1.005,1.04,profile.x))
				var edge:=absf(x)>.008
				var follow:=smoothstep(1.01,1.063,profile.x)
				var bind:={pelvic_slot:1.-follow}
				for k in anchor.bind: bind[k]=float(bind.get(k,0.))+float(anchor.bind[k])*follow
				ring.append(_vertex(p+out*(profile.y+(.000 if edge else .0014)),WORN if edge else HIDE.darkened(.17),bind))
			rings.append(ring)
		for j in range(rings.size()-1):
			for k in 3: _face(rings[j][k],rings[j][k+1],rings[j+1][k+1],rings[j+1][k],out if j>=2 else -out)


func _seams() -> void:
	# Stitch marks follow the gussets on either side of the loaded belly.
	for side: float in [-1.,1.]:
		var a:=.36 if side==1. else PI-.36
		for k in 11:
			var y:=.866+.010*k
			var w:=lerpf(.061,.071,smoothstep(.867,.92,y))
			var depth:=lerpf(.052,.062,smoothstep(.86,.916,y))
			var p:=_body_point(a,y,w,.0018,depth)
			var q:=_body_point(a+side*.02,y+.0055,w,.0018,depth)
			var across:=out*.0007+along*side*.0006
			_face(_vertex(p-across,WAXED),_vertex(p+across,WAXED),_vertex(q+across,WAXED),_vertex(q-across,WAXED),out)


func _wedge(u: float, half_width: float, half_depth: float, cant: float) -> void:
	var base:=_back(u,.996)+out*.028
	var top:=.033 if u<0. else .021
	var rows:=[Vector3(-.078,.08,.14),Vector3(-.036,.63,.69),Vector3(.004,.90,.93),
		Vector3(top-.005,.93,.97),Vector3(top-.002,1.,1.),Vector3(top,.89,.88)]
	var octagon:=[Vector2(-.78,-1.),Vector2(.78,-1.),Vector2(1.,-.66),Vector2(1.,.68),
		Vector2(.69,1.),Vector2(-.81,1.),Vector2(-1.,.61),Vector2(-1.,-.65)]
	var rings: Array[Array]=[]
	for j in rows.size():
		var row: Vector3=rows[j]
		var ring: Array=[]
		for k in octagon.size():
			var v: Vector2=octagon[k]
			var p:=base+along*(v.x*half_width*row.y+cant*row.x)
			p+=out*(v.y*half_depth*row.z + .06*v.x*row.x)+Vector3.UP*(row.x+.0014*v.x)
			var shade:=IRON.lerp(BRIGHT, .68 if j>=4 else (.25 if k in [2,6] else .045*(k%3)))
			ring.append(_vertex(p,shade))
		rings.append(ring)
	for j in range(rows.size()-1):
		for k in 8:
			var i:=(k+1)%8
			var n: Vector3=along*(octagon[k].x+octagon[i].x)+out*(octagon[k].y+octagon[i].y)
			_face(rings[j][k],rings[j][i],rings[j+1][i],rings[j+1][k],n)
	var end: Array=rings.back()
	var center:=base+along*(cant*top)+Vector3.UP*(top-.0012)
	for k in 8:
		var a: Array=end[k]
		var b: Array=end[(k+1)%8]
		var ab: Vector3=b[0]-a[0]
		var ac: Vector3=center-a[0]
		var tri:=[a,b,_vertex(center,IRON)] if ab.cross(ac).y<0. else [b,a,_vertex(center,IRON)]
		for v: Array in tri: _emit(v)
