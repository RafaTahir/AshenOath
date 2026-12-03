extends SceneTree
## Cook a close-view part in the existing diagonal overlap. Work in millimetres
## for polygon cuts; the saved wrapping, its back and the token all use metres.
const ORIGINAL := "res://assets/narrative_props/crow/OldWrapping.res"
const TOKEN := "res://assets/narrative_props/crow/OrenToken.res"
const OUTPUT := "res://assets/narrative_props/prologue/grey_crow_wrapping_parted.res"
const TURN := -.41887902048 # Twenty-four degrees inside the square packet.
const VIEW := Vector3(.11,-.35,1.)
const ALONG := Vector2(.841,.541)
const ACROSS := Vector2(-.541,.841)
var opening := PackedVector2Array()
var centre := Vector2.ZERO
var cloth: ArrayMesh

func _initialize() -> void:
	cloth = load(ORIGINAL)
	var token := load(TOKEN) as ArrayMesh
	# The old cart-paint stencil leaves this ellipse untouched at 2x its final 512px size.
	var ink_eye := Vector2((355.25/512.-.5)*60.8,(.5-116.5/512.)*63.8)
	var eye := Vector3(ink_eye.x,ink_eye.y,front_height(token,ink_eye))
	var turned := eye.rotated(Vector3.BACK,TURN)
	centre = plan(turned)
	var offsets := [Vector2(-6.3,0.),Vector2(-4.65,-.83),Vector2(-1.8,-1.67),
		Vector2(.7,-1.94),Vector2(3.65,-1.29),Vector2(6.2,-.23),Vector2(6.9,.10),
		Vector2(3.6,1.14),Vector2(.65,1.64),Vector2(-2.2,1.36),Vector2(-5.0,.71)]
	for off: Vector2 in offsets:
		opening.append(centre+ALONG*off.x+ACROSS*off.y)
	var cooked := ArrayMesh.new()
	cooked.resource_name = "The existing folded grey cloth, parted at its diagonal overlap"
	for s in cloth.get_surface_count():
		var arrays := cloth.surface_get_arrays(s)
		var pts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if indices.is_empty():
			for i in pts.size(): indices.append(i)
		var dst := SurfaceTool.new()
		dst.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(0,indices.size(),3):
			var polygon: Array = []
			var high := -INF
			var close := Rect2()
			for j in 3:
				var id := indices[i+j]
				var p := pts[id]*1000.
				polygon.append([p,normals[id]])
				high = maxf(high,p.z)
				if j == 0: close = Rect2(plan(p),Vector2.ZERO)
				else: close = close.expand(plan(p))
			if high < 2.3 or not close.grow(7.3).has_point(centre):
				emit(dst,polygon)
				continue
			var inner := polygon
			for j in opening.size():
				var a := opening[j]
				var b := opening[(j+1)%opening.size()]
				emit(dst,clip(inner,a,b,false))
				inner = clip(inner,a,b,true)
				if inner.size()<3: break
		if s == 1: rolled_lips(dst)
		dst.index()
		dst.commit(cooked)
		cooked.surface_set_name(s,cloth.surface_get_name(s))
	cooked.set_meta("eye",eye*.001)
	cooked.set_meta("inside_turn",TURN)
	cooked.set_meta("view_from",VIEW.normalized())
	var result := ResourceSaver.save(cooked,OUTPUT,ResourceSaver.FLAG_COMPRESS)
	if result == OK: print("Cooked ",OUTPUT," ",FileAccess.get_size(OUTPUT)," bytes. Actual brass at ",eye*.001)
	else: push_error(error_string(result))
	quit(result)

func plan(p: Vector3) -> Vector2:
	return Vector2(p.x-VIEW.x*p.z,p.y-VIEW.y*p.z)

func clip(poly: Array, a: Vector2,b: Vector2, inside: bool) -> Array:
	var out := []
	if poly.is_empty(): return out
	var sign_dir := 1. if inside else -1.
	var edge := b-a
	var old: Array = poly.back()
	var old_dist := sign_dir*edge.cross(plan(old[0])-a)
	for current: Array in poly:
		var dist := sign_dir*edge.cross(plan(current[0])-a)
		if (old_dist>=0.) != (dist>=0.):
			var t := old_dist/(old_dist-dist)
			out.append([old[0].lerp(current[0],t),old[1].lerp(current[1],t).normalized()])
		if dist>=0.: out.append(current)
		old=current
		old_dist=dist
	return out

func emit(dst: SurfaceTool, poly: Array) -> void:
	for i in range(1,poly.size()-1):
		for id: int in [0,i,i+1]:
			dst.set_normal(poly[id][1])
			dst.add_vertex(poly[id][0]*.001)

func front_height(mesh: ArrayMesh, xy: Vector2) -> float:
	var height := -INF
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var p: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if idx.is_empty():
			for k in p.size(): idx.append(k)
		for i in range(0,idx.size(),3):
			var a := p[idx[i]]*1000.
			var b := p[idx[i+1]]*1000.
			var c := p[idx[i+2]]*1000.
			var e := Vector2(b.x-a.x,b.y-a.y)
			var f := Vector2(c.x-a.x,c.y-a.y)
			var d := xy-Vector2(a.x,a.y)
			var det := e.cross(f)
			if absf(det)<.0000001: continue
			var u := d.cross(f)/det
			var v := e.cross(d)/det
			if minf(u,v)>=-.00001 and u+v<=1.00001:
				height=maxf(height,a.z+u*(b.z-a.z)+v*(c.z-a.z))
	return height

func rolled_lips(dst: SurfaceTool) -> void:
	# The two halves of the folded lip turn down toward the black cart paint.
	# Use the attained local cloth height, feathering their depth at both ends.
	var rings: Array = []
	for p: Vector2 in opening:
		var h := 6.55
		for j in 3: h=front_height(cloth,p+Vector2(VIEW.x,VIEW.y)*h)
		var edge2 := p-centre
		var half_width := .31*clampf(1.-absf(edge2.dot(ALONG))/7.3,.04,1.)
		var side := 1. if edge2.dot(ACROSS)>0. else -1.
		var row: Array = []
		for cross: Vector2 in [Vector2(-.34,-.95),Vector2(.18,.05),Vector2(1.,.23),Vector2(2.1,-.05)]:
			var xy := p+ACROSS*side*cross.x*half_width+Vector2(VIEW.x,VIEW.y)*h
			row.append([Vector3(xy.x,xy.y,h+cross.y),Vector3(ACROSS.x*side*.24,ACROSS.y*side*.24,1.).normalized()])
		rings.append(row)
	for i in rings.size():
		var j := (i+1)%rings.size()
		for k in 3:
			emit(dst,[rings[i][k],rings[i][k+1],rings[j][k+1]])
			emit(dst,[rings[i][k],rings[j][k+1],rings[j][k]])
