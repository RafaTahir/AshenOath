extends SceneTree

## Change the cut of the original ray disc. Its upper/lower atlas join,
## indices, three-joint fin skin and two authored water contacts stay intact.
const SOURCE := "res://assets_external/characters_prepared/monsters/3de8e7a438d51d6a9ffa7e04.scn"
const OUTPUT := "res://assets/characters/shroud_swimmer_fin_folds.res"
const STEP := .0125
const BINS := 119
var margins: Array[PackedVector2Array] = []


func _initialize() -> void:
	var animal := (load(SOURCE) as PackedScene).instantiate()
	var body := animal.find_child("M18_RuntimeAssembly",true,false) as MeshInstance3D
	var err := _sculpt(body.mesh as ArrayMesh) if body != null and body.skin != null else ERR_INVALID_DATA
	animal.free()
	if err != OK: push_error("Could not form the Shroud Swimmer's fin margins: " + error_string(err))
	quit(err)


func _sculpt(native: ArrayMesh) -> int:
	if native == null or native.get_surface_count() != 1 or native.get_blend_shape_count() != 0:
		return ERR_INVALID_DATA
	var arrays := native.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
	_measure_margins(points,indices)
	var shape := points.duplicate()
	var changed_normals := norms.duplicate()
	var changed_tangents := tangents.duplicate()
	var donors: Array = native.get("_surfaces")
	var format := int(donors[0].format)
	# Use an unmodified, identically encoded reference for the byte diff.
	# This prevents the importer's normal quantization being applied twice
	# to the untouched head, tail, leading edges and tip contact vertices.
	var baseline := _encode(arrays,format)
	var changed := 0
	for i in points.size():
		var p := points[i]
		var displaced := _fold(p)
		if p.distance_squared_to(displaced) < 1.e-14: continue
		var h := .00015
		var j := Basis(
			(_fold(p+Vector3.RIGHT*h)-_fold(p-Vector3.RIGHT*h))/(2.*h),
			(_fold(p+Vector3.UP*h)-_fold(p-Vector3.UP*h))/(2.*h),
			(_fold(p+Vector3.BACK*h)-_fold(p-Vector3.BACK*h))/(2.*h))
		if not j.is_finite() or absf(j.determinant())<.01: return ERR_INVALID_DATA
		var n := (j.inverse().transposed()*norms[i]).normalized()
		changed_normals[i]=n
		if tangents.size()==4*points.size():
			var t:=Vector3(tangents[4*i],tangents[4*i+1],tangents[4*i+2])
			t=(j*t).slide(n).normalized()
			changed_tangents[4*i]=t.x
			changed_tangents[4*i+1]=t.y
			changed_tangents[4*i+2]=t.z
		shape[i]=displaced
		changed+=1
	if changed==0: return ERR_INVALID_DATA
	arrays[Mesh.ARRAY_VERTEX]=shape
	arrays[Mesh.ARRAY_NORMAL]=changed_normals
	if not changed_tangents.is_empty(): arrays[Mesh.ARRAY_TANGENT]=changed_tangents
	var shaped := _encode(arrays,format)
	var original: Dictionary=donors[0]
	if not baseline.aabb.is_equal_approx(shaped.aabb) or not original.aabb.is_equal_approx(shaped.aabb):
		return ERR_INVALID_DATA
	if baseline.format!=format or shaped.format!=format or baseline.vertex_count!=original.vertex_count:
		return ERR_INVALID_DATA
	var patch:=Resource.new()
	patch.resource_name="Turned pale margins of the Shroud Swimmer"
	var raw: PackedByteArray=original.vertex_data
	var before: PackedByteArray=baseline.vertex_data
	var after: PackedByteArray=shaped.vertex_data
	if before.size()!=raw.size() or after.size()!=raw.size(): return ERR_INVALID_DATA
	var runs:=PackedInt32Array()
	var payload:=PackedByteArray()
	var k:=0
	while k<raw.size():
		if before[k]==after[k]:
			k+=1
			continue
		var start:=k
		var end:=k+1
		# Keep short unchanged spans within a run rather than giving each
		# low byte or encoded normal component its own slice header.
		while k<raw.size() and k-end<12:
			if before[k]!=after[k]: end=k+1
			k+=1
		runs.append(start)
		runs.append(end-start)
		for b in range(start,end):
			payload.append(after[b] if before[b]!=after[b] else raw[b])
	if payload.is_empty(): return ERR_INVALID_DATA
	if original.has("bone_aabbs") and shaped.has("bone_aabbs"):
		var bounds: Array=original.bone_aabbs.duplicate()
		if bounds.size()!=shaped.bone_aabbs.size(): return ERR_INVALID_DATA
		for slot in bounds.size():
			var after_fold: AABB=shaped.bone_aabbs[slot]
			var before_fold: AABB=bounds[slot]
			if after_fold.has_volume(): bounds[slot]=before_fold.merge(after_fold) if before_fold.has_volume() else after_fold
		patch.set_meta("bone_bounds",bounds)
	patch.set_meta("source_geometry",hash(raw))
	patch.set_meta("source_format",format)
	patch.set_meta("native_runs",runs)
	patch.set_meta("shaped_bytes",payload)
	var err:=ResourceSaver.save(patch,OUTPUT,ResourceSaver.FLAG_COMPRESS)
	if err==OK:
		var file:=FileAccess.open(OUTPUT,FileAccess.READ)
		print("M18 trailing fin folds: ",changed," original vertices, ",file.get_length()," bytes")
	return err


func _encode(arrays: Array,format: int) -> Dictionary:
	var native:=ArrayMesh.new()
	native.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},format)
	return native.get("_surfaces")[0]


func _measure_margins(points: PackedVector3Array,indices: PackedInt32Array) -> void:
	# The rearmost point of the diamond at each X supplies the local
	# hinge direction and sheet height. The tail lies between the fins.
	for side in 2:
		var edge:=PackedVector2Array()
		edge.resize(BINS)
		edge.fill(Vector2(INF,0.))
		margins.append(edge)
	for q in range(0,indices.size(),3):
		for corner in 3:
			var a:=points[indices[q+corner]]
			var b:=points[indices[q+(corner+1)%3]]
			if a.x*b.x<0. or absf(a.x-b.x)<.000001: continue
			var first:=maxi(26,ceili(minf(absf(a.x),absf(b.x))/STEP))
			var last:=mini(BINS-1,floori(maxf(absf(a.x),absf(b.x))/STEP))
			var side:=1 if a.x>0. else 0
			for bin in range(first,last+1):
				var x:=bin*STEP
				var cross:=a.lerp(b,inverse_lerp(absf(a.x),absf(b.x),x))
				if cross.z<margins[side][bin].x: margins[side][bin]=Vector2(cross.z,cross.y)


func _fold(p: Vector3) -> Vector3:
	var x:=absf(p.x)
	if x<=.435 or x>=1.278 or p.z>.12: return p
	var side:=1 if p.x>0. else 0
	var i:=floori(x/STEP)
	var edge:=margins[side][i].lerp(margins[side][i+1],x/STEP-i)
	var slope: float=(margins[side][i+2].x-margins[side][i-1].x)/(3.*STEP)
	if not edge.is_finite() or not is_finite(slope): return p
	var outer:=Vector3(signf(p.x)*slope,0.,-1.).normalized()
	var depth: float=(p.z-edge.x)*-outer.z
	var width:=.148-.026*smoothstep(.9,1.25,x)
	if depth>=width: return p
	# Two broad turns separated by a relaxed margin. The left and right
	# crests arrive at different positions along the existing travelling wave.
	var a:=.667 if side==1 else .739
	var b:=1.077 if side==1 else 1.013
	var turn:=.32+1.83*exp(-pow((x-a)/.116,2.))+1.68*exp(-pow((x-b)/.106,2.))
	turn*=smoothstep(.435,.56,x)*(1.-smoothstep(1.16,1.278,x))
	if turn<.00025: return p
	var length:=maxf(0.,width-depth)
	var phi:=turn*length/width
	var rad:=width/turn
	# Bend the upper and lower skins around the same arc; both faces of
	# the rolled margin keep their thickness and their original UV colours.
	var thickness:=p.y-edge.y
	return p+outer*(rad*sin(phi)-length-thickness*sin(phi))+Vector3.UP*(rad*(1.-cos(phi))+thickness*(cos(phi)-1.))
