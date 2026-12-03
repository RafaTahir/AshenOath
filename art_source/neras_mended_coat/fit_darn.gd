extends SceneTree
## The old coat Nera kept when she bought the lift line. Each piece of
## yarn takes its skin weights from the folded sleeve directly beneath it.
const ACTOR := "nera|res://assets_external/design_pack_v1/humans/C12_Nera.glb"
const OUT := "res://assets/characters/neras_mended_coat.res"
var vertices: PackedVector3Array
var normals: PackedVector3Array
var coords: PackedVector2Array
var joints: PackedInt32Array
var shares: PackedFloat32Array
var stride := 4
var coat: Image
var triangles: Array[Vector3i] = []
var build := SurfaceTool.new()
var vertex_count := 0
var failed := false

func _initialize() -> void:
	var people: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var actor := (load(people[ACTOR].path) as PackedScene).instantiate()
	var body := actor.find_child("C12_MotionFittedAssembly",true,false) as MeshInstance3D
	if body != null: _read_sleeve(body)
	actor.free()
	if triangles.is_empty():
		push_error("Nera’s work-coat sleeve is missing.")
		quit(1)
		return
	build.begin(Mesh.PRIMITIVE_TRIANGLES)
	# The original snag ran lengthwise. The returned warp ducks beneath
	# every other pick of the darning wool.
	for k in 9: _long_thread((k-4)/4.)
	for k in 16: _cross_thread(k)
	for k in 5: _end_stitch(k)
	var centre := _sample(_tear(.46,0.))
	if failed or centre.is_empty():
		push_error("A stitch left the outer face of Nera’s sleeve.")
		quit(1)
		return
	var mesh := build.commit()
	mesh.resource_name = "Darn in Nera's old lift coat"
	mesh.surface_set_name(0,"Returned warp and overcast ends")
	var wool := StandardMaterial3D.new()
	wool.vertex_color_use_as_albedo = true
	wool.vertex_color_is_srgb = true
	wool.cull_mode = BaseMaterial3D.CULL_DISABLED
	wool.roughness = .94
	mesh.surface_set_material(0,wool)
	mesh.set_meta("darn",{"point":centre.p,"normal":centre.n,"along":Vector3.RIGHT.slide(centre.n).normalized(),"slots":centre.j,"weights":centre.w})
	var error := ResourceSaver.save(mesh,OUT,ResourceSaver.FLAG_COMPRESS)
	if error == OK: print("Cooked Nera's left sleeve: ",FileAccess.get_size(OUT)," bytes, repair at ",centre.p)
	quit(error)

func _read_sleeve(body: MeshInstance3D) -> void:
	for i in body.mesh.get_surface_count():
		var mat := body.get_active_material(i) as BaseMaterial3D
		if mat == null or str(mat.resource_name) != "Nera_MI_Peasant" and str(body.mesh.surface_get_name(i)) != "Nera_MI_Peasant": continue
		var a := body.mesh.surface_get_arrays(i)
		vertices=a[Mesh.ARRAY_VERTEX]
		normals=a[Mesh.ARRAY_NORMAL]
		coords=a[Mesh.ARRAY_TEX_UV]
		joints=a[Mesh.ARRAY_BONES]
		shares=a[Mesh.ARRAY_WEIGHTS]
		stride=int(joints.size()/vertices.size())
		if mat.albedo_texture != null:
			coat=mat.albedo_texture.get_image()
			if coat != null and coat.is_compressed(): coat.decompress()
		var ids: PackedInt32Array=a[Mesh.ARRAY_INDEX]
		for j in range(0,ids.size(),3):
			var f:=Vector3i(ids[j],ids[j+1],ids[j+2])
			var lo:=vertices[f.x].min(vertices[f.y]).min(vertices[f.z])
			var hi:=vertices[f.x].max(vertices[f.y]).max(vertices[f.z])
			if lo.x<.536 and hi.x>.424 and lo.y<1.451 and hi.y>1.379: triangles.append(f)
		return

func _sample(xy: Vector2) -> Dictionary:
	var best:=-INF
	var at:=Vector3.ZERO
	var face:=Vector3i(-1,-1,-1)
	for f in triangles:
		var hit: Variant=Geometry3D.ray_intersects_triangle(Vector3(xy.x,xy.y,.16),Vector3.FORWARD,vertices[f.x],vertices[f.y],vertices[f.z])
		if hit is Vector3 and hit.z>best:
			best=hit.z
			at=hit
			face=f
	if face.x<0:
		failed=true
		return {}
	var bary:=Geometry3D.get_triangle_barycentric_coords(at,vertices[face.x],vertices[face.y],vertices[face.z])
	var weights:={}
	var outward:=Vector3.ZERO
	var uv:=Vector2.ZERO
	for corner in 3:
		var id:=face[corner]
		outward+=normals[id]*bary[corner]
		uv+=coords[id]*bary[corner]
		for k in stride:
			var slot:=joints[id*stride+k]
			weights[slot]=float(weights.get(slot,0.))+shares[id*stride+k]*maxf(bary[corner],0.)
	var ranked:=weights.keys()
	ranked.sort_custom(func(a,b):return weights[a]>weights[b])
	var js:=PackedInt32Array([0,0,0,0])
	var ws:=PackedFloat32Array([0.,0.,0.,0.])
	var total:=0.
	for k in mini(4,ranked.size()):
		js[k]=ranked[k]
		ws[k]=weights[ranked[k]]
		total+=ws[k]
	for k in 4: ws[k]/=total
	var dye:=Color("#67584b")
	if coat!=null and not coat.is_empty():
		var texel:=Vector2i(uv.posmod(1.)*Vector2(coat.get_size()))
		dye=coat.get_pixel(texel.x,texel.y)
	return {"p":at,"n":outward.normalized(),"j":js,"w":ws,"dye":dye}

func _tear(t: float,u: float) -> Vector2:
	var width:=.0032+.0068*sin(PI*t)
	return Vector2(.437+.078*t,1.417-.011*t+.0025*sin(TAU*t)+u*width)

func _long_thread(u: float) -> void:
	var path:=PackedVector2Array()
	var lift:=PackedFloat32Array()
	var start:=.065*absf(u)
	for i in 47:
		var t:=lerpf(start,1.-start,float(i)/46.)
		path.append(_tear(t,u+.027*sin(t*29.+u)))
		var tuck:=sin(PI*float(i)/46.)
		lift.append(-.00045+.00155*smoothstep(0.,.21,tuck)+.00039*cos(PI*t*16.+PI*roundf(4.*u)))
	_yarn(path,lift,.00093 if absf(u)<.8 else .00083,.33+.12*absf(u))

func _cross_thread(k: int) -> void:
	var path:=PackedVector2Array()
	var lift:=PackedFloat32Array()
	var t:=(k+.5)/16.
	for i in 19:
		var u:=-1.26+2.52*i/18.
		path.append(_tear(t+.013*u+.002*sin(i*.63+k),u))
		var tuck:=smoothstep(0.,.22,sin(PI*i/18.))
		lift.append(-.0006+tuck*(.00180-.00038*cos(PI*(4.*u+k+.5))))
	_yarn(path,lift,.00086,.43+.050*sin(k*1.73))

func _end_stitch(k: int) -> void:
	var path:=PackedVector2Array()
	var lift:=PackedFloat32Array()
	var end:=0. if k<2 else 1.
	var t:=end+(.018+.042*(k%3))*(1. if k<2 else -1.)
	for i in 10:
		var u:=float(i)/9.
		path.append(_tear(t-.026+.052*u,-1.30+2.56*u))
		lift.append(-.00075+.00245*sin(PI*u))
	_yarn(path,lift,.00106,.58)

func _yarn(path: PackedVector2Array,lifts: PackedFloat32Array,radius: float,pale: float) -> void:
	var pins: Array[Dictionary]=[]
	for i in path.size():
		var pin:=_sample(path[i])
		if pin.is_empty(): return
		pin.p=Vector3(pin.p)+Vector3(pin.n)*lifts[i]
		pins.append(pin)
	var first:=vertex_count
	for i in pins.size():
		var pin:=pins[i]
		var tangent: Vector3=(Vector3(pins[mini(i+1,pins.size()-1)].p)-Vector3(pins[maxi(i-1,0)].p)).normalized()
		var n:=Vector3(pin.n).slide(tangent).normalized()
		var side:=tangent.cross(n)
		for k in 6:
			var a:=TAU*k/6.
			var radial:=n*cos(a)+side*sin(a)
			var dye: Color=pin.dye
			var wool:=dye.lerp(Color("#bca988"),pale+.035*sin(i*1.48+k*2.))
			build.set_bones(pin.j)
			build.set_weights(pin.w)
			build.set_color(wool)
			build.set_normal(radial)
			build.add_vertex(Vector3(pin.p)+radius*radial)
			vertex_count+=1
	for i in pins.size()-1:
		for k in 6:
			var a:=first+6*i+k
			var b:=first+6*i+(k+1)%6
			for id in [a,a+6,b+6,a,b+6,b]: build.add_index(id)
