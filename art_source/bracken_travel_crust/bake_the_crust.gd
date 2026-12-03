extends SceneTree
## A single torn end of the ordinary road bread, with its eating edge at
## local Z zero. Its other end rests across the pad of Kael's real index.
const BODY := "res://assets_external/characters_prepared/companions/bracken.scn"
const OUT := "res://assets/companions/brackens_travel_crust.res"
const GRIP := Vector3(.002,-.010,.035)
var rng := RandomNumberGenerator.new()

func _initialize() -> void:
	var actor := (load(BODY) as PackedScene).instantiate()
	var body := actor.find_child("M13_CompiledPrivateBody",true,false) as MeshInstance3D
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	var contact := _lower_lip(body, rig)
	if contact.is_empty():
		push_error("Cannot seat the crust at the soft front edge of M13's native lower lip."); quit(1); return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var m := StandardMaterial3D.new()
	m.resource_name = "Toast-brown outer crust and open grain"
	m.vertex_color_use_as_albedo = true
	m.roughness = .94
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(m)
	rng.seed = 93803
	_crust(st)
	st.index()
	var mesh := st.commit()
	mesh.resource_name = "Bracken’s share of the road bread"
	mesh.set_meta("grip",GRIP)
	mesh.set_meta("lip",contact.binds)
	mesh.set_meta("lip_native",contact.point)
	var err := ResourceSaver.save(mesh,OUT,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if err == OK: print("Cooked ",OUT," (",FileAccess.get_size(OUT)," bytes). M13 lower lip ",contact.point,". Kael pad seat ",GRIP)
	else: push_error(error_string(err))
	actor.free()
	quit(err)

func _lower_lip(body: MeshInstance3D, rig: Skeleton3D) -> Dictionary:
	var arrays := body.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var triangles: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var stride := int(bones.size()/points.size())
	# Work from the open front of the nose. Check the whole skin first so
	# the exposed tip cannot end up inside the neighbouring keratin ridge.
	for x in [.040,.060,.083,.105,.125,-.040,-.074]:
		for y in [.363,.352,.345,.336,.374]:
			var hit := _ray(Vector2(x,y), body, rig, points, triangles, uv, bones, weights, stride)
			if not hit.is_empty(): return hit
	return {}

func _ray(target: Vector2, body: MeshInstance3D, rig: Skeleton3D, points: PackedVector3Array, triangles: PackedInt32Array, uv: PackedVector2Array, bones: PackedInt32Array, weights: PackedFloat32Array, stride: int) -> Dictionary:
	var best := -INF
	var hit := {}
	for j in range(0,triangles.size(),3):
		var tri := triangles.slice(j,j+3)
		var a := points[tri[0]]
		var b := points[tri[1]]
		var c := points[tri[2]]
		if maxf(a.z,maxf(b.z,c.z))<.64: continue
		# Sight along the figure's own muzzle toward its soft lip. Keep
		# clear of the original projecting horn in the next atlas island.
		var ab := Vector2(b.x-a.x,b.y-a.y)
		var ac := Vector2(c.x-a.x,c.y-a.y)
		var q := target-Vector2(a.x,a.y)
		var det := ab.cross(ac)
		if absf(det)<.000000001: continue
		var s := q.cross(ac)/det
		var t := ab.cross(q)/det
		if minf(s,t)<0. or s+t>1.: continue
		var co := Vector3(1.-s-t,s,t)
		var point := a*co.x+b*co.y+c*co.z
		if point.z<=best: continue
		best = point.z
		hit = {}
		if uv[tri[0]].x>=.25 or uv[tri[1]].x>=.25 or uv[tri[2]].x>=.25: continue
		if uv[tri[0]].y<.5 or uv[tri[1]].y<.5 or uv[tri[2]].y<.5: continue
		var data := {}
		for k in 3:
			var v := tri[k]
			for n in stride:
				var w := co[k]*weights[v*stride+n]
				if w<.00001: continue
				var id := bones[v*stride+n]
				var bone := body.skin.get_bind_name(id)
				if bone==&"": bone=rig.get_bone_name(body.skin.get_bind_bone(id))
				var item: Dictionary = data.get(bone,{"offset":Vector3.ZERO,"weight":0.})
				item.offset += body.skin.get_bind_pose(id)*points[v]*w
				item.weight += w
				data[bone] = item
		if not data.has(&"Jaw") or float(data[&"Jaw"].weight)<.23: continue
		for bone: StringName in data: data[bone].offset /= float(data[bone].weight)
		hit = {"point":point,"binds":data}
	return hit

func _crust(st: SurfaceTool) -> void:
	var base := Color("#985c30")
	var crumb := Color("#cda36d")
	var rings: Array[PackedVector3Array] = []
	for j in 8:
		var f := j/7.
		var ring := PackedVector3Array()
		for i in 22:
			var angle := TAU*i/22.
			var noise := .93+.055*sin(angle*3.+f*.8)+.045*cos(angle*7.-f)
			var w := (.022+.009*sin(PI*f))*(.81+.19*f)
			var h := .009+.005*sin(PI*f)
			var top := sin(angle)
			var z := f*.065+(1.-f)*(.002*sin(angle*4.)+.0018*cos(angle*7.))
			var x := w * cos(angle) * noise + .003*sin(f*3.)
			var y := h*top*noise + maxf(0.,top)*.0015*cos(angle*4.+f*3.)
			ring.append(Vector3(x,y,z))
		rings.append(ring)
		if j>0:
			for i in 22:
				var n := (i+1)%22
				var hue := base.lerp(Color("#764427"),.15+.21*sin(i*.50+f))
				if i>13 and i<20: hue=hue.lightened(.08)
				_tri(st,rings[j-1][i],rings[j-1][n],ring[n],hue)
				_tri(st,rings[j-1][i],ring[n],ring[i],hue.lightened(.015))
	for end in [0,7]:
		var center := Vector3(0.,0.,.065 if end==7 else -.0005)
		var outer := rings[end]
		var middle := PackedVector3Array()
		for i in 22:
			var p := center.lerp(outer[i],rng.randf_range(.53,.71))
			p.z += rng.randf_range(-.0008,.0008)
			middle.append(p)
		for i in 22:
			var n := (i+1)%22
			var hue := crumb.lightened(rng.randf_range(.0,.15)) if end==0 else base.darkened(.08)
			_tri(st,center,middle[i],middle[n],hue)
			_tri(st,middle[i],outer[i],outer[n],hue.darkened(.07))
			_tri(st,middle[i],outer[n],middle[n],hue)
	# Toast freckles and short dry grain on the roof; a broken, porous
	# face with darker cavities at the end Bracken noses first.
	for i in 19:
		var a := rng.randf_range(0.,TAU)
		var r := sqrt(rng.randf_range(0.,.78))
		var c := Vector3(.016*cos(a)*r,.0078*sin(a)*r,-.0023)
		var size := rng.randf_range(.0005,.0015)
		_tri(st,c+Vector3(-size,0,0),c+Vector3(size*.35,size*.8,0),c+Vector3(size*.8,-size*.55,0),Color("#937248"))

func _tri(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,color: Color) -> void:
	var normal := (c-a).cross(b-a).normalized()
	var mid := (a+b+c)/3.-Vector3(0.,0.,.0325)
	if normal.dot(mid)<0.: normal=-normal; var q:=b; b=c; c=q
	st.set_normal(normal)
	st.set_color(color.srgb_to_linear())
	for vertex: Vector3 in [a,b,c]: st.add_vertex(vertex)
