extends SceneTree

const KAEL := "player_kael|res://assets_external/design_pack_v1/humans/P01_Kael.glb"
const OUT := "res://assets/characters/kael_eastern_crossing_wrist.res"
const RANGER := "Kael_MI_Ranger"

func _initialize() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var recipe: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	var project: Node = load(str(catalog[KAEL].path)).instantiate()
	var body := project.find_child("P01_MotionFittedAssembly",true,false) as MeshInstance3D
	var asset := ArrayMesh.new()
	var ok := body!=null and body.skin!=null and _sleeve(body.mesh,asset)
	if ok:
		var lookup := {}
		for bind in body.skin.get_bind_count(): lookup[str(body.skin.get_bind_name(bind))]=bind
		var names := PackedInt32Array()
		for n: String in recipe.names: names.append(lookup.get(n,-1))
		ok = _geometry(asset,recipe.band,names,"NativeWrist") and _geometry(asset,recipe.marks,names,"OldMarks")
		var skin := PackedInt32Array()
		var weights := PackedFloat32Array()
		for i in recipe.binds.size():
			if float(recipe.weights[i]) < .000001: continue
			var slot := names[int(recipe.binds[i])]
			if slot < 0: ok=false
			skin.append(slot)
			weights.append(recipe.weights[i])
		asset.set_meta("binds",skin)
		asset.set_meta("weights",weights)
		asset.set_meta("point",_v(recipe.point))
		asset.set_meta("outward",_v(recipe.outward))
	project.free()
	if not ok:
		push_error("Could not retain the original P01 ranger sleeve or bind the recovered wrist.")
		quit(1)
		return
	asset.resource_name = "Kael’s right wrist at the eastern crossing"
	var error := ResourceSaver.save(asset,OUT,ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if error == OK: print("Cooked ",OUT,". KaelOldWristMarks ",asset.get_meta("point")," outward ",asset.get_meta("outward")," binds ",asset.get_meta("binds")," weights ",asset.get_meta("weights"))
	else: push_error(error_string(error))
	quit(error)

func _v(raw:Array) -> Vector3:
	return Vector3(raw[0],raw[1],raw[2])

func _geometry(model:ArrayMesh,d:Dictionary,names:PackedInt32Array,title:String) -> bool:
	var builder:=SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in d.p.size():
		var mapped:=PackedInt32Array()
		var w:=PackedFloat32Array()
		for k in 4:
			var id:=names[int(d.j[i][k])]
			var weight:=float(d.w[i][k])
			if id<0 and weight>.000001: return false
			mapped.append(maxi(id,0))
			w.append(weight)
		builder.set_bones(mapped)
		builder.set_weights(w)
		builder.set_normal(_v(d.n[i]))
		builder.set_uv(Vector2(d.uv[i][0],d.uv[i][1]))
		if d.has("col"):
			var col: Array=d.col[i]
			builder.set_color(Color(col[0],col[1],col[2],col[3]))
		builder.add_vertex(_v(d.p[i]))
	for i in d.i: builder.add_index(i)
	builder.generate_tangents()
	builder.commit(model)
	var slot:=model.get_surface_count()-1
	model.surface_set_name(slot,title)
	if d.has("col"):
		var skin:=StandardMaterial3D.new()
		skin.resource_name="Faded old wrist scars"
		skin.vertex_color_use_as_albedo=true
		skin.vertex_color_is_srgb=true
		skin.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		skin.roughness=.76
		skin.metallic_specular=.18
		model.surface_set_material(slot,skin)
	return true

func _sleeve(native:ArrayMesh,target:ArrayMesh) -> bool:
	var slot:=native.surface_find_by_name(RANGER)
	if slot<0: return false
	var source:=native.surface_get_arrays(slot)
	var ps:PackedVector3Array=source[Mesh.ARRAY_VERTEX]
	var tex:PackedVector2Array=source[Mesh.ARRAY_TEX_UV]
	var indices:PackedInt32Array=source[Mesh.ARRAY_INDEX]
	var seam:=PackedByteArray()
	seam.resize(ps.size())
	for i in ps.size():
		# Only the right sleeve's native cloth UV island. Two separately
		# cut leather islands form the fingerless glove across this seam.
		var uv:=tex[i]
		if ps[i].x<-.49 and uv.x>.268 and uv.x<.458 and uv.y>.36 and uv.y<.63: seam[i]=1
	var cloth: Array[PackedInt32Array]=[]
	for i in range(0,indices.size(),3):
		if seam[indices[i]] and seam[indices[i+1]] and seam[indices[i+2]]:
			cloth.append(PackedInt32Array([indices[i],indices[i+1],indices[i+2]]))
	if cloth.is_empty(): return false
	var shifted:=ps.duplicate()
	var ns:PackedVector3Array=(source[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
	var base_bones:PackedInt32Array=source[Mesh.ARRAY_BONES]
	var base_weights:PackedFloat32Array=source[Mesh.ARRAY_WEIGHTS]
	var mapped:=base_bones.duplicate()
	var weights:=base_weights.duplicate()
	var stride:=base_weights.size()/ps.size()
	var nudged:=0
	for i in ps.size():
		if not seam[i] or ps[i].x>=-.532: continue
		var p:=ps[i]
		var gather:=1.-smoothstep(-.660,-.532,p.x)
		var radial:=Vector3(0,p.y-1.4507,p.z+.0651)
		var rise:=.0016*sin(PI*clampf((p.x+.678)/.030,0.,1.))*gather
		var dest:=p+Vector3(.039,radial.y*.31,radial.z*.17)*gather+radial.normalized()*rise
		shifted[i]=dest
		var original_normal:=ns[i]
		var n:=Vector3(original_normal.x,original_normal.y/(1.+.31*gather),original_normal.z/(1.+.17*gather))
		ns[i]=n.normalized()
		# Sample the sleeve at the new position so the gathered cloth follows
		# the forearm there instead of rotating with the hand at its old hem.
		var best:=INF
		var match_ids:=PackedInt32Array()
		var bary:=Vector3.ZERO
		for tri in cloth:
			var lo:=Vector3.ZERO
			var hi:=Vector3.ZERO
			var hits:=0
			for j in 3:
				var a:=ps[tri[j]]
				var b:=ps[tri[(j+1)%3]]
				if (a.x<dest.x)==(b.x<dest.x): continue
				var contact:=a.lerp(b,(dest.x-a.x)/(b.x-a.x))
				if hits==0: lo=contact
				else: hi=contact
				hits+=1
			if hits!=2 or lo.is_equal_approx(hi): continue
			var nearest:=Geometry3D.get_closest_point_to_segment(dest,lo,hi)
			var dist:=nearest.distance_squared_to(dest)
			if dist<best:
				best=dist
				match_ids=tri
				bary=Geometry3D.get_triangle_barycentric_coords(nearest,ps[tri[0]],ps[tri[1]],ps[tri[2]])
		if not match_ids.is_empty() and bary.is_finite():
			var influences: Dictionary={}
			for j in 3:
				for k in stride:
					var id:=base_bones[match_ids[j]*stride+k]
					var w:=base_weights[match_ids[j]*stride+k]*maxf(bary[j],0.)
					if w>.0000001: influences[id]=float(influences.get(id,0.))+w
			var ids:=influences.keys()
			ids.sort_custom(func(a,b):return influences[a]>influences[b])
			ids=ids.slice(0,stride)
			var total:=0.
			for id in ids: total+=float(influences[id])
			if total>0.:
				for k in stride:
					mapped[i*stride+k]=int(ids[k]) if k<ids.size() else 0
					weights[i*stride+k]=float(influences[ids[k]])/total if k<ids.size() else 0.
		nudged+=1
	if nudged<35: return false
	var buffers:Array=native.get("_surfaces")
	var original:Dictionary=buffers[slot]
	source[Mesh.ARRAY_VERTEX]=shifted
	source[Mesh.ARRAY_NORMAL]=ns
	source[Mesh.ARRAY_BONES]=mapped
	source[Mesh.ARRAY_WEIGHTS]=weights
	var recut:=ArrayMesh.new()
	for k in native.get_blend_shape_count(): recut.add_blend_shape(native.get_blend_shape_name(k))
	recut.blend_shape_mode=native.blend_shape_mode
	recut.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,source,native.surface_get_blend_shape_arrays(slot),{},int(original.format))
	var result:Dictionary=recut.get("_surfaces")[0]
	if result.format!=original.format or result.vertex_count!=original.vertex_count or result.index_count!=original.index_count: return false
	var changed:Dictionary={}
	for field in ["vertex_data","attribute_data","skin_data","aabb","bone_aabbs","uv_scale"]:
		if result.has(field) and result.get(field)!=original.get(field): changed[field]=result[field]
	if not changed.has("vertex_data"): return false
	target.set_meta("ranger_changes",changed)
	target.set_meta("ranger_format",int(original.format))
	target.set_meta("ranger_vertices",int(original.vertex_count))
	target.set_meta("ranger_indices",int(original.index_count))
	print("Pulled ",nudged," right sleeve vertices clear; retained the original glove, body surfaces and LOD index buffers.")
	return true
