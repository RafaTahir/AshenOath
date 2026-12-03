extends SceneTree

## Recut two fingers of the actual first M01, retaining its skin and nails.
## Each interpolated course inherits the native UV, tangent, joint weights
## and vertex colour of its own original triangle. The proximal seam is
## untouched. The numbered terminal leaf is the end of the existing digit.
const ACTOR := "res://assets_external/characters_prepared/monsters/167225684a08f30a29e2ea17.scn"
const OUTPUT := "res://assets/characters/wychwood_hunters/m01_extra_knuckles.res"
const LABELS := ["index", "middle"]
const JOINT_X := [-.8768, -.8830]
const COURSES := [-.016,-.010,-.006,-.003,0.,.003,.0054,.0076,.011,.016]
const RELAX := [.21,.14]
const STRAIGHT := [-.07,-.035]
const GATHER := [.73,.85]

var original: Array
var p: PackedVector3Array
var norm: PackedVector3Array
var uv: PackedVector2Array
var uv2: PackedVector2Array
var colour: PackedColorArray
var roots: PackedInt32Array
var weights: PackedFloat32Array
var tangent: PackedFloat32Array
var slots := PackedInt32Array()
var digit := PackedInt32Array()
var finger_triangles: Array[PackedInt32Array] = []
var pivots := PackedVector3Array()
var out_p := PackedVector3Array()
var out_n := PackedVector3Array()
var out_t := PackedFloat32Array()
var out_uv := PackedVector2Array()
var out_uv2 := PackedVector2Array()
var out_c := PackedColorArray()
var out_j := PackedInt32Array()
var out_w := PackedFloat32Array()
var out_i := PackedInt32Array()
var shapes: Array[Dictionary] = []
var shared_vertices := {}


func _initialize() -> void:
	var actor := (load(ACTOR) as PackedScene).instantiate()
	var body := actor.find_child("M01_Connected_Anatomy_SkinnedAssembly",true,false) as MeshInstance3D
	if body == null or body.skin == null:
		actor.free(); quit(1); return
	var result := _build(body)
	actor.free()
	quit(result)


func _build(body: MeshInstance3D) -> int:
	var source := body.mesh as ArrayMesh
	if source == null or source.get_blend_shape_count() != 0: return ERR_INVALID_DATA
	var skin_index := -1
	for i in source.get_surface_count():
		var mat := source.surface_get_material(i)
		if "m01_peatskin" in str(source.surface_get_name(i)).to_lower() or (mat != null and "m01_peatskin" in str(mat.resource_name).to_lower()):
			skin_index = i
			break
	if skin_index < 0: return ERR_INVALID_DATA
	original = source.surface_get_arrays(skin_index)
	p = original[Mesh.ARRAY_VERTEX]
	norm = original[Mesh.ARRAY_NORMAL]
	uv = original[Mesh.ARRAY_TEX_UV]
	if original[Mesh.ARRAY_TEX_UV2] != null: uv2 = original[Mesh.ARRAY_TEX_UV2]
	if original[Mesh.ARRAY_COLOR] != null: colour = original[Mesh.ARRAY_COLOR]
	if original[Mesh.ARRAY_TANGENT] != null: tangent = original[Mesh.ARRAY_TANGENT]
	roots = original[Mesh.ARRAY_BONES]
	weights = original[Mesh.ARRAY_WEIGHTS]
	var per_vertex := int(roots.size() / p.size())
	for slot in body.skin.get_bind_count():
		var label := str(body.skin.get_bind_name(slot))
		slots.append(0 if label.begins_with("index_") and label.ends_with("_r") else (1 if label.begins_with("middle_") and label.ends_with("_r") else -1))
	for i in p.size():
		var share := Vector2.ZERO
		for j in per_vertex:
			var at := i * per_vertex + j
			var finger := slots[roots[at]]
			if finger >= 0: share[finger] += weights[at]
		digit.append(0 if share.x > .78 else (1 if share.y > .78 else -1))
	var rest_ids := PackedInt32Array()
	var idx: PackedInt32Array = original[Mesh.ARRAY_INDEX]
	for i in range(0,idx.size(),3):
		var ids := PackedInt32Array([idx[i],idx[i+1],idx[i+2]])
		if _finger(ids) >= 0: finger_triangles.append(ids)
		else: rest_ids.append_array(ids)
	if finger_triangles.size() < 100: return ERR_INVALID_DATA
	for finger in 2: pivots.append(_centre(finger))
	for i in 4: shapes.append({"p":PackedVector3Array(),"n":PackedVector3Array(),"t":PackedFloat32Array()})
	for ids in finger_triangles: _cut(ids, _finger(ids))
	if out_p.is_empty(): return ERR_INVALID_DATA
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=out_p; arrays[Mesh.ARRAY_NORMAL]=out_n
	arrays[Mesh.ARRAY_TEX_UV]=out_uv; arrays[Mesh.ARRAY_INDEX]=out_i
	arrays[Mesh.ARRAY_BONES]=out_j; arrays[Mesh.ARRAY_WEIGHTS]=out_w
	if not out_t.is_empty(): arrays[Mesh.ARRAY_TANGENT]=out_t
	if not out_uv2.is_empty(): arrays[Mesh.ARRAY_TEX_UV2]=out_uv2
	if not out_c.is_empty(): arrays[Mesh.ARRAY_COLOR]=out_c
	var mesh := ArrayMesh.new()
	mesh.resource_name="Two further joints above the ditch Ghoulkin’s wrist iron"
	mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_RELATIVE
	var blend: Array = []
	for i in shapes.size():
		mesh.add_blend_shape(["IndexUnfolds","IndexGathers","MiddleUnfolds","MiddleGathers"][i])
		var a: Array = []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX]=shapes[i].p; a[Mesh.ARRAY_NORMAL]=shapes[i].n
		if not out_t.is_empty(): a[Mesh.ARRAY_TANGENT]=shapes[i].t
		blend.append(a)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, blend)
	if mesh.get_surface_count() != 1: return ERR_CANT_CREATE
	mesh.surface_set_name(0, "Original right index and middle skin")
	var raw: Dictionary = source.get("_surfaces")[skin_index]
	var packed: PackedByteArray = raw.index_data
	var index_width := int(packed.size() / idx.size())
	if index_width not in [2,4]: return ERR_INVALID_DATA
	mesh.set_meta("source_surface",skin_index)
	mesh.set_meta("source_vertices",p.size()); mesh.set_meta("source_geometry",hash(packed))
	mesh.set_meta("retained_indices",_pack(rest_ids,index_width))
	mesh.set_meta("retained_count",rest_ids.size())
	if raw.has("lods"):
		var lods: Array = raw.lods.duplicate()
		for i in lods.size():
			if lods[i] is PackedByteArray: lods[i]=_retain_lod(lods[i],index_width)
		mesh.set_meta("retained_lods",lods)
	mesh.set_meta("index_knuckle",pivots[0]); mesh.set_meta("middle_knuckle",pivots[1])
	var bounds := mesh.get_aabb()
	for stage: Dictionary in shapes:
		var dv: PackedVector3Array = stage.p
		for i in out_p.size(): bounds = bounds.expand(out_p[i]+dv[i])
	mesh.custom_aabb=bounds.grow(.002)
	print("Recut ",finger_triangles.size()," original triangles at ",pivots,", ",out_p.size()," fitted vertices")
	return ResourceSaver.save(mesh, OUTPUT, ResourceSaver.FLAG_COMPRESS)


func _finger(ids: PackedInt32Array) -> int:
	var f := digit[ids[0]]
	return f if f >= 0 and digit[ids[1]] == f and digit[ids[2]] == f else -1


func _centre(f: int) -> Vector3:
	var lo := Vector3(INF,INF,INF)
	var hi := Vector3(-INF,-INF,-INF)
	var x := float(JOINT_X[f])
	for ids in finger_triangles:
		if _finger(ids) != f: continue
		for i in 3:
			var a := p[ids[i]]
			var b := p[ids[(i+1)%3]]
			if (a.x-x)*(b.x-x) > 0. or absf(a.x-b.x)<.000001: continue
			var point := a.lerp(b,(x-a.x)/(b.x-a.x))
			lo = lo.min(point); hi = hi.max(point)
	return (lo+hi)*.5


func _cut(ids: PackedInt32Array, f: int) -> void:
	var poly := PackedVector3Array([Vector3.RIGHT,Vector3.UP,Vector3.BACK])
	var axial := Vector3(pivots[f].x-p[ids[0]].x,pivots[f].x-p[ids[1]].x,pivots[f].x-p[ids[2]].x)
	for value: float in COURSES:
		var below := PackedVector3Array()
		var above := PackedVector3Array()
		for i in poly.size():
			var a := poly[i]
			var b := poly[(i+1)%poly.size()]
			var da := axial.dot(a)-value
			var db := axial.dot(b)-value
			if da <= 0.: below.append(a)
			if da >= 0.: above.append(a)
			if da * db < 0.:
				var at := a.lerp(b,da/(da-db))
				below.append(at); above.append(at)
		_fan(ids, f, below)
		poly = above
		if poly.size()<3: return
	_fan(ids, f, poly)


func _fan(ids: PackedInt32Array, f: int, poly: PackedVector3Array) -> void:
	for i in range(1,poly.size()-1):
		var a:=_vertex(ids,poly[0],f); var b:=_vertex(ids,poly[i],f); var c:=_vertex(ids,poly[i+1],f)
		if a!=b and a!=c and b!=c: out_i.append_array(PackedInt32Array([a,b,c]))


func _vertex(ids: PackedInt32Array, bary: Vector3, f: int) -> int:
	# Reuse the same interpolated native edge vertex across adjacent faces.
	# Authored UV seams have different donor indices and stay separate.
	var slots_by_id := {}
	for i in 3:
		var fraction := roundi(bary[i]*100000.)
		if fraction>0: slots_by_id[ids[i]]=fraction
	var ks := slots_by_id.keys(); ks.sort()
	var key := "%d/"%f
	for k: int in ks: key+="%d.%d/"%[k,slots_by_id[k]]
	if shared_vertices.has(key): return int(shared_vertices[key])
	var index := out_p.size()
	shared_vertices[key]=index
	var point:=Vector3.ZERO; var normal:=Vector3.ZERO; var t:=Vector3.ZERO; var sign_t:=0.
	var tex:=Vector2.ZERO; var light:=Vector2.ZERO; var tint:=Color(0,0,0,0)
	var influence := {}
	var per_vertex := int(roots.size()/p.size())
	for k in 3:
		var id:=ids[k]; var w:=bary[k]
		point+=p[id]*w; normal+=norm[id]*w; tex+=uv[id]*w
		if not tangent.is_empty():
			t+=Vector3(tangent[id*4],tangent[id*4+1],tangent[id*4+2])*w
			sign_t+=tangent[id*4+3]*w
		if not uv2.is_empty(): light+=uv2[id]*w
		if not colour.is_empty(): tint+=colour[id]*w
		for i in per_vertex:
			var j:=id*per_vertex+i; var slot:=roots[j]
			influence[slot]=float(influence.get(slot,0.))+weights[j]*w
	var joints:=influence.keys()
	joints.sort_custom(func(a,b):return influence[a]>influence[b])
	var total:=0.
	for i in mini(4,joints.size()): total+=float(influence[joints[i]])
	for i in 4:
		out_j.append(int(joints[i]) if i<joints.size() else 0)
		out_w.append(float(influence[joints[i]])/maxf(total,.000001) if i<joints.size() else 0.)
	normal=normal.normalized(); t=t.normalized()
	var rest:=_map(point,normal,t,f,float(RELAX[f]))
	out_p.append(rest.origin); out_n.append(rest.basis.y); out_uv.append(tex)
	if not uv2.is_empty(): out_uv2.append(light)
	if not colour.is_empty(): out_c.append(tint)
	if not tangent.is_empty(): out_t.append_array(PackedFloat32Array([rest.basis.x.x,rest.basis.x.y,rest.basis.x.z,signf(sign_t)]))
	for stage in 4:
		var final:=rest
		if int(stage/2)==f: final=_map(point,normal,t,f,float(STRAIGHT[f]) if stage%2==0 else float(GATHER[f]))
		var dp: PackedVector3Array=shapes[stage].p; dp.append(final.origin-rest.origin); shapes[stage].p=dp
		var dn: PackedVector3Array=shapes[stage].n; dn.append(final.basis.y-rest.basis.y); shapes[stage].n=dn
		if not tangent.is_empty():
			var dt:PackedFloat32Array=shapes[stage].t
			var v:=final.basis.x-rest.basis.x
			dt.append_array(PackedFloat32Array([v.x,v.y,v.z,0.])); shapes[stage].t=dt
	return index


func _map(point:Vector3, n:Vector3, t:Vector3, f:int, angle:float) -> Transform3D:
	const E := .00005
	var center:=_surface(point,f,angle)
	var dx:=(_surface(point+Vector3.RIGHT*E,f,angle)-_surface(point-Vector3.RIGHT*E,f,angle))/(2.*E)
	var dy:=(_surface(point+Vector3.UP*E,f,angle)-_surface(point-Vector3.UP*E,f,angle))/(2.*E)
	var dz:=(_surface(point+Vector3.BACK*E,f,angle)-_surface(point-Vector3.BACK*E,f,angle))/(2.*E)
	var jac:=Basis(dx,dy,dz)
	var normal:=(jac.inverse().transposed()*n).normalized()
	var tang:=(jac*t).slide(normal).normalized()
	return Transform3D(Basis(tang,normal,Vector3.ZERO),center)


func _surface(point: Vector3, f: int, angle: float) -> Vector3:
	var rel:=point-pivots[f]
	var axial:=-rel.x
	var outer:=Vector2(rel.y,rel.z)
	var raised:=exp(-pow((axial+.0012)/.0058,2.))
	var condyles:=.64+.36*smoothstep(.001,.006,absf(rel.z))
	var furrow:=exp(-pow((axial-.0060)/.0026,2.))
	var dorsum:=smoothstep(-.004,.007,rel.y)
	var bulge:=(.0036*raised*condyles-.0012*furrow)*(.55+.45*dorsum)
	var cross_section:=outer.normalized()*bulge
	rel.y+=cross_section.x; rel.z+=cross_section.y
	# A short dorsal ledge and the inward pad at its base interrupt the
	# continuous digit. The nail stays in its old place along the last phalanx.
	rel.y+=.0019*raised*dorsum
	var flex:=angle*smoothstep(-.0058,.0068,axial)
	var axis:=Vector3(.018,-.065 if f==0 else .047,1.).normalized()
	return pivots[f]+rel.rotated(axis, flex)


func _retain_lod(bytes: PackedByteArray,width: int) -> PackedByteArray:
	var ids:=PackedInt32Array()
	for i in range(0,bytes.size(),width):
		ids.append(bytes.decode_u16(i) if width==2 else bytes.decode_u32(i))
	var retained:=PackedInt32Array()
	for i in range(0,ids.size()-2,3):
		var tri:=PackedInt32Array([ids[i],ids[i+1],ids[i+2]])
		if _finger(tri)<0: retained.append_array(tri)
	return _pack(retained,width)


func _pack(ids: PackedInt32Array,width: int) -> PackedByteArray:
	var bytes:=PackedByteArray(); bytes.resize(ids.size()*width)
	for i in ids.size():
		if width==2: bytes.encode_u16(i*2,ids[i])
		else: bytes.encode_u32(i*4,ids[i])
	return bytes
