extends SceneTree
## A worn cut of blue cloth at Nera's belt, as it appears at the wagon.
## Thread it around the existing outer leather keeper. The uneven ends fall
## onto the actual coat at her left hip and take their weights from it.

const ACTOR := "nera|res://assets_external/design_pack_v1/humans/C12_Nera.glb"
const DEST := "res://assets/characters/nera_blue_belt_strip.res"
const ANATOMY := "C12_MotionFittedAssembly"
const KEEPER := "C12_TailoredPalette_PBR"
const DYE := Color("#4e6b88")
const CREASE := Color("#394d68")
const FADED := Color("#7d91a4")
const COLUMNS := 12
var panels: Array = []
var loops: Array = []
var knot_bind: Dictionary
var turn_center: Vector3
var along: Vector3
var top: Vector3
var outside: Vector3
var bend: Vector3
var points := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var uv := PackedVector2Array()
var bones := PackedInt32Array()
var weights := PackedFloat32Array()
var triangles := PackedInt32Array()
var fit_failed := false


func _initialize() -> void:
	var actors: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var native: Node = load(str(actors[ACTOR].path)).instantiate()
	var body := native.find_child(ANATOMY,true,false) as MeshInstance3D
	var ok := body != null and _read_coat(body) and _bake()
	native.free()
	if not ok: push_error("Could not fit the blue strip around Nera's actual belt keeper.")
	quit(0 if ok else 1)


func _read_coat(body: MeshInstance3D) -> bool:
	if not body.mesh is ArrayMesh or body.skin == null: return false
	var mesh := body.mesh as ArrayMesh
	var eye_min := Vector3.INF
	var eye_max := -Vector3.INF
	var start := Vector3.ZERO
	var end := Vector3.ZERO
	var start_count := 0
	var end_count := 0
	for s in mesh.get_surface_count():
		var name := mesh.surface_get_name(s)
		if name != KEEPER and not name.begins_with("Nera_MI_Peasant"): continue
		var source := mesh.surface_get_arrays(s)
		var ps: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = source[Mesh.ARRAY_INDEX]
		for i in range(0,ix.size(),3):
			var ids := PackedInt32Array([ix[i],ix[i+1],ix[i+2]])
			var a := ps[ids[0]]
			var b := ps[ids[1]]
			var c := ps[ids[2]]
			var low := a.min(b).min(c)
			var high := a.max(b).max(c)
			if high.x < .05 or low.x > .26 or high.y < .88 or low.y > 1.16: continue
			var tri := {"a":a,"b":b,"c":c,"ids":ids,"data":source,"lo":low,"hi":high}
			panels.append(tri)
			if name != KEEPER or low.x < .140 or high.x > .165 or low.y < 1.081 or high.y > 1.133: continue
			loops.append(tri)
			for v: Vector3 in [a,b,c]:
				if v.z > -.048:
					start += v
					start_count += 1
					eye_min = eye_min.min(v)
					eye_max = eye_max.max(v)
				elif v.y > 1.105 and v.z < -.068:
					end += v
					end_count += 1
	if loops.is_empty() or start_count == 0 or end_count == 0: return false
	start /= start_count
	end /= end_count
	along = Vector3(0,start.y-end.y,start.z-end.z).normalized()
	top = along.cross(Vector3.RIGHT).normalized()
	turn_center = end.lerp(start,.60)
	turn_center.x = (eye_min.x+eye_max.x)*.5
	outside = Vector3.RIGHT
	bend = turn_center + outside*.013 + along*.008 - top*.002
	knot_bind = _near_keeper(turn_center)
	return not knot_bind.is_empty()


func _near_keeper(at: Vector3) -> Dictionary:
	var best := INF
	var bind := {}
	for tri: Dictionary in loops:
		var hit := Geometry3D.get_closest_point_to_segment(at,tri.a,tri.b)
		var d := at.distance_squared_to(hit)
		if d < best:
			best=d
			bind=_weights(tri,hit)
	return bind


func _weights(tri: Dictionary, p: Vector3) -> Dictionary:
	var bary := Geometry3D.get_triangle_barycentric_coords(p,tri.a,tri.b,tri.c)
	var bi: PackedInt32Array=tri.data[Mesh.ARRAY_BONES]
	var bw: PackedFloat32Array=tri.data[Mesh.ARRAY_WEIGHTS]
	var stride := int(bw.size()/(tri.data[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	var skin := {}
	for c in 3:
		for j in stride:
			var k := int(tri.ids[c])*stride+j
			var w := maxf(0.,bary[c])*bw[k]
			if w > .000001: skin[bi[k]]=float(skin.get(bi[k],0.))+w
	return skin


func _cloth_contact(angle: float,y: float) -> Dictionary:
	var radial := Vector3(sin(angle),0,cos(angle))
	var axis := Vector3(0,y,-.042)
	var from := axis + radial*.34
	var nearest := INF
	var contact := {}
	for tri: Dictionary in panels:
		if y < float(tri.lo.y)-.000001 or y > float(tri.hi.y)+.000001: continue
		var hit: Variant = Geometry3D.segment_intersects_triangle(from,axis,tri.a,tri.b,tri.c)
		if hit is Vector3:
			var distance := from.distance_squared_to(hit)
			if distance < nearest:
				nearest=distance
				contact={"p":hit,"skin":_weights(tri,hit)}
	if contact.is_empty():
		fit_failed=true
		return {"p":axis+radial*.145,"skin":knot_bind}
	return contact


func _mix_bind(a: Dictionary,b: Dictionary,t: float) -> Dictionary:
	var result := {}
	for k: int in a: result[k]=float(a[k])*(1.-t)
	for k: int in b: result[k]=float(result.get(k,0.))+float(b[k])*t
	return result


func _point(p: Vector3, shade: Color, tex: Vector2, bind: Dictionary) -> int:
	var ordered := bind.keys()
	ordered.sort_custom(func(a,b): return bind[a]>bind[b])
	var total := 0.0
	for i in mini(4,ordered.size()): total+=float(bind[ordered[i]])
	for i in 4:
		bones.append(int(ordered[i]) if i < ordered.size() else 0)
		weights.append(float(bind[ordered[i]])/maxf(total,.000001) if i < ordered.size() else 0.)
	points.append(p)
	normals.append(Vector3.ZERO)
	colors.append(shade)
	uv.append(tex)
	return points.size()-1


func _face(a: int,b: int,c: int,normal: Vector3) -> void:
	var cross := (points[c]-points[a]).cross(points[b]-points[a])
	if cross.dot(normal) < 0.:
		var old := b
		b=c
		c=old
		cross=-cross
	for k in [a,b,c]:
		triangles.append(k)
		normals[k] += cross


func _join(old: PackedInt32Array,row: PackedInt32Array,front: Vector3) -> void:
	for j in range(old.size()-1):
		_face(old[j],row[j],row[j+1],front)
		_face(old[j],row[j+1],old[j+1],front)


func _fold_shade(q: float,ridge: float,t: float,back: bool=false) -> Color:
	var col := CREASE.lerp(DYE,.54+ridge*.39+.08*sin(t*11+q*2))
	var edge := smoothstep(.77,.96,absf(q))
	return col.lerp(FADED,.12*ridge+.32*edge).darkened(.08 if back else 0.)


func _wrap() -> void:
	# An oblique turn encloses the strap's narrow cross-section; a close
	# second crossing pulls the fabric back through the first bight.
	var prior := PackedInt32Array()
	for i in 49:
		var t := float(i)/48.
		var angle := -.18+t*TAU*1.10
		var nx := signf(cos(angle))*pow(absf(cos(angle)),.62)
		var ny := signf(sin(angle))*pow(absf(sin(angle)),.68)
		var core := turn_center + outside*(.0099*nx) + top*(.0037*ny) + along*lerpf(-.010,.009,t)
		var outward := (outside*cos(angle)*.38 + top*sin(angle)).normalized()
		var row := PackedInt32Array()
		for j in COLUMNS+1:
			var q := lerpf(-1.,1.,float(j)/COLUMNS)
			var ridge := .5+.5*cos(q*6+t*4)
			var p := core+along*q*.0068+outward*(.0008+.0015*ridge)
			row.append(_point(p,_fold_shade(q,ridge,t),Vector2(float(j)/COLUMNS,t*2.1),knot_bind))
		if not prior.is_empty(): _join(prior,row,outward)
		prior=row
	var local := [
		Vector3(-.003,.003,-.011),Vector3(.002,.007,-.009),Vector3(.009,.007,-.003),
		Vector3(.012,.003,.004),Vector3(.008,-.002,.010),Vector3(.003,-.004,.011),
		Vector3(-.001,-.004,.006),Vector3(.002,-.001,.004),Vector3(.007,.002,.010)]
	prior.clear()
	for i in 49:
		var t := float(i)/48.
		var slot := minf(t*(local.size()-1),local.size()-1.00001)
		var k := floori(slot)
		var local_p: Vector3 = (local[k] as Vector3).cubic_interpolate(local[k+1],local[maxi(0,k-1)],local[mini(k+2,local.size()-1)],slot-k)
		var n := (outside*(.86+.12*cos(t*TAU))+top*(.36*cos(t*TAU)) + along*.37*sin(t*TAU)).normalized()
		var across := (along*cos(t*2.46)+top*sin(t*2.46)).slide(n).normalized()
		var center := bend+outside*local_p.x+top*local_p.y+along*local_p.z
		var row := PackedInt32Array()
		for j in COLUMNS+1:
			var q := lerpf(-1.,1.,float(j)/COLUMNS)
			var ridge := .5+.5*cos(5.3*q+t*3.8)
			var p:=center+across*q*.0067+n*(.0007+.0026*ridge)
			row.append(_point(p,_fold_shade(q,ridge,t),Vector2(float(j)/COLUMNS,t*2.45),knot_bind))
		if not prior.is_empty():_join(prior,row,n)
		prior=row


func _tail(short: bool) -> void:
	var previous := PackedInt32Array()
	var length := .078 if short else .148
	var finish := 1.22 if short else .80
	var width := .022 if short else .032
	var root := bend + along*(.002 if short else .009) + outside*(.004 if short else .007)
	for i in 35:
		var t := float(i)/34.
		var a := lerpf(1.56,finish,smoothstep(0.,1.,t)) + sin(t*PI)*(.022 if short else -.061)
		var radial := Vector3(sin(a),0,cos(a))
		var half := lerpf(.0054,width*.5,smoothstep(0.,.49,t))*(1.-.07*t)
		var row := PackedInt32Array()
		for j in COLUMNS+1:
			var q := lerpf(-1.,1.,float(j)/COLUMNS)
			var edge := sin(q*5.5+.6)*.0016 + q*(.0021 if short else -.0037)
			var y := root.y-length*t + edge*pow(t,5.)
			var angle := a + q*half/.148
			var ray := Vector3(sin(angle),0,cos(angle))
			var sampled := _cloth_contact(angle,y)
			var tucked := smoothstep(0.,.31,t)
			var ridge := .5+.5*cos(3.9*q+1.8*t+(.8 if short else 0.))
			var lift := .0014 + .0043*ridge + .0029*pow(absf(q),4) + (.0040 if short else .0014)*sin(PI*t)
			var start := root+Vector3(cos(a),0,-sin(a))*q*.0054+Vector3.DOWN*length*t
			var p := start.lerp((sampled.p as Vector3)+ray*lift,tucked)
			var skin := _mix_bind(knot_bind,sampled.skin,tucked)
			var hue := _fold_shade(q,ridge,t,short).lerp(FADED,.14*smoothstep(.93,1.,t))
			row.append(_point(p,hue,Vector2(float(j)/COLUMNS,t*(2.25 if short else 4.5)),skin))
		if not previous.is_empty(): _join(previous,row,radial)
		previous=row
	# Several individual warp ends survive the torn cut. Their roots share
	# the final finished row; neighbouring yarns stop at different lengths.
	for j in [1,3,4,7,9,10]:
		var origin := points[previous[j]]
		var angle := atan2(origin.x,origin.z+.042)
		var tangent := Vector3(cos(angle),0,-sin(angle))
		var length_mm := (.0016+.0005*(int(j)%4))*(.78 if short else 1.)
		var a := _point(origin-tangent*.00030-Vector3.UP*.00003,FADED.darkened(.11),Vector2.ZERO,_cloth_contact(angle,origin.y).skin)
		var b := _point(origin+tangent*.00026-Vector3.UP*.00003,FADED.darkened(.14),Vector2.RIGHT,_cloth_contact(angle,origin.y).skin)
		var c := _point(origin-Vector3.UP*length_mm+tangent*.0004,FADED.darkened(.08),Vector2(.55,1),_cloth_contact(angle,origin.y).skin)
		_face(a,b,c,Vector3(sin(angle),0,cos(angle)))


func _fabric() -> StandardMaterial3D:
	var res := 96
	var dye := Image.create_empty(res,res,false,Image.FORMAT_L8)
	var normal := Image.create_empty(res,res,false,Image.FORMAT_RGB8)
	var random := RandomNumberGenerator.new()
	random.seed=120603
	for y in res:
		for x in res:
			var warp := TAU*x/6.
			var fill := TAU*y/8.
			var over := .5+.5*sin(warp*.5)*cos(fill*.5)
			var value := .915+.041*cos(warp)*over+.036*cos(fill)*(1.-over)+random.randf_range(-.019,.019)
			dye.set_pixel(x,y,Color(value,value,value))
			var n := Vector3(.17*sin(warp)*over,.155*sin(fill)*(1.-over),1.).normalized()
			normal.set_pixel(x,y,Color(.5+.5*n.x,.5+.5*n.y,.5+.5*n.z))
	dye.generate_mipmaps()
	normal.generate_mipmaps(true)
	var m := StandardMaterial3D.new()
	m.resource_name="Weathered blue cloth from Nera's belt"
	m.vertex_color_use_as_albedo=true
	m.vertex_color_is_srgb=true
	m.albedo_texture=ImageTexture.create_from_image(dye)
	m.normal_enabled=true
	m.normal_scale=.46
	m.normal_texture=ImageTexture.create_from_image(normal)
	m.roughness=.96
	m.metallic_specular=.18
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	return m


func _bake() -> bool:
	_wrap()
	_tail(false)
	_tail(true)
	if fit_failed: return false
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in points.size():
		st.set_normal(normals[i].normalized())
		st.set_color(colors[i])
		st.set_uv(uv[i])
		st.set_bones(bones.slice(i*4,i*4+4))
		st.set_weights(weights.slice(i*4,i*4+4))
		st.add_vertex(points[i])
	for index in triangles: st.add_index(index)
	st.generate_tangents()
	st.set_material(_fabric())
	var mesh := st.commit()
	mesh.resource_name="Nera's blue belt strip"
	mesh.surface_set_name(0,"NeraBlueBeltStrip")
	var err := ResourceSaver.save(mesh,DEST,ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if err == OK: print("Baked Nera's blue strip on her native left belt keeper.")
	return err == OK
