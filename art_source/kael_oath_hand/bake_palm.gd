extends SceneTree
## Keep the native six-slot body and its existing LODs. Only the two leather
## islands of the right glove and the fingertip geometry supplied by the
## separate uncovered right hand are excluded from this private exam copy.

const KEY := "player_kael|res://assets_external/design_pack_v1/humans/P01_Kael.glb"
const OUT := "res://assets/characters/"
var body: MeshInstance3D
var payload: Dictionary
var bindings := PackedInt32Array()
var islands := PackedInt32Array()
var leather_slot := -1
var skin_slot := -1
var contact := Vector3.ZERO
var outward := Vector3.ZERO


func _initialize() -> void:
	var actors: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var actor: Node = load(str(actors[KEY].path)).instantiate()
	body = actor.find_child("P01_MotionFittedAssembly",true,false)
	payload = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	var ok := _bake()
	actor.free()
	quit(0 if ok else 1)


func _bake() -> bool:
	if body == null or body.skin == null: return false
	var names := {}
	for i in body.skin.get_bind_count(): names[String(body.skin.get_bind_name(i))] = i
	for n: String in payload.bind: bindings.append(int(names.get(n,-1)))
	if not names.has("hand_r"): return false
	var rest_inv := body.skin.get_bind_pose(int(names.hand_r))
	contact = rest_inv * _v3(payload.center)
	outward = (rest_inv.basis.inverse().transposed()*_v3(payload.normal)).normalized()
	var regular := body.mesh as ArrayMesh
	for s in regular.get_surface_count():
		match regular.surface_get_name(s):
			"Kael_MI_Ranger": leather_slot = s
			"Kael_MI_Regular_Male": skin_slot = s
	if leather_slot < 0 or skin_slot < 0:
		push_error("Kael's existing ranger leather and bare-skin slots are required.")
		return false
	var source := regular.surface_get_arrays(leather_slot)
	var leather := _right_glove(source)
	if leather.count(1) < 80: return false
	var records: Array = regular.get("_surfaces").duplicate(true)
	var fingers := regular.surface_get_arrays(skin_slot)
	var tips := PackedByteArray()
	for p: Vector3 in fingers[Mesh.ARRAY_VERTEX]:
		tips.append(1 if p.x < -.650 else 0)
	if tips.count(1) < 30: return false
	for s in records.size():
		var info: Dictionary = records[s]
		info.erase("material")
		if s != leather_slot and s != skin_slot: continue
		var remove := leather if s == leather_slot else tips
		var stride := 2 if info.vertex_count < 65536 else 4
		if info.index_data.size() != int(info.index_count)*stride: return false
		var reduced := _keep(info.index_data,remove,stride)
		if reduced.is_empty() or reduced.size() == info.index_data.size(): return false
		info.index_data = reduced
		info.index_count = int(reduced.size()/stride)
		for k in range(1,info.get("lods",[]).size(),2):
			info.lods[k] = _keep(info.lods[k],remove,stride)
	var private_body := ArrayMesh.new()
	for i in regular.get_blend_shape_count(): private_body.add_blend_shape(regular.get_blend_shape_name(i))
	private_body.blend_shape_mode = regular.blend_shape_mode
	private_body.set("_surfaces",records)
	private_body.custom_aabb = regular.custom_aabb
	private_body.resource_name = "Kael · right glove removed for examination"
	var skin := _from_pattern(payload.hand,"KaelUncoveredRightHand")
	var scars := _from_pattern(payload.scars,"KaelHealedPalm")
	var heat := _from_pattern(payload.heat,"KaelRecentPalmHeat")
	if skin == null or scars == null or heat == null: return false
	var glove := _laid_glove(source,leather)
	skin.set_meta("source_surface",skin_slot)
	glove.set_meta("source_surface",leather_slot)
	for part: ArrayMesh in [skin,scars,heat]:
		part.set_meta("palm_bone",&"hand_r")
		part.set_meta("palm_center",contact)
		part.set_meta("palm_out",outward)
		part.set_meta("palm_bind_center",_v3(payload.center))
		part.set_meta("palm_bind_out",_v3(payload.normal))
	var assets := {"kael_hand_exam_body":private_body,"kael_uncovered_right_hand":skin,
		"kael_oath_scars":scars,"kael_oath_heat_mark":heat,"kael_right_glove":glove}
	for name: String in assets:
		var code := ResourceSaver.save(assets[name],OUT+name+".res",ResourceSaver.FLAG_COMPRESS)
		if code != OK:
			push_error("Could not bake %s: %s"%[name,error_string(code)])
			return false
	print("Baked Kael's examination hand. Native body slots ",leather_slot," and ",skin_slot,
		". hand_r palm_center ",contact,", palm_out ",outward,". Bind-space center ",_v3(payload.center),".")
	return true


func _v3(a: Array) -> Vector3:
	return Vector3(a[0],a[1],a[2])


func _root(i: int) -> int:
	while islands[i] != i:
		islands[i] = islands[islands[i]]
		i = islands[i]
	return i


func _right_glove(source: Array) -> PackedByteArray:
	var pts: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var tex: PackedVector2Array = source[Mesh.ARRAY_TEX_UV]
	var ix: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	islands.resize(pts.size())
	var welded := {}
	for i in pts.size():
		islands[i] = i
		# Split normals on an original panel remain the same leather. Its
		# separate UV cut at the shirt wrist must remain a real boundary.
		var key := [pts[i].snappedf(.00002),tex[i].snappedf(.00002)]
		if welded.has(key): islands[i]=int(welded[key])
		else: welded[key]=i
	for i in range(0,ix.size(),3):
		var centre := _root(ix[i+1])
		islands[_root(ix[i])] = centre
		islands[_root(ix[i+2])] = centre
	var bounds := {}
	for i in pts.size():
		var k := _root(i)
		var x := pts[i].x
		var span: Vector2 = bounds.get(k,Vector2(x,x))
		bounds[k] = Vector2(minf(span.x,x),maxf(span.y,x))
	var remove := PackedByteArray()
	for i in pts.size():
		var span: Vector2 = bounds[_root(i)]
		remove.append(1 if span.x < -.690 and span.y < -.660 else 0)
	return remove


func _keep(data: PackedByteArray, mask: PackedByteArray, stride: int) -> PackedByteArray:
	var kept := PackedByteArray()
	for first in range(0,data.size(),3*stride):
		var remove := 0
		for j in 3:
			var k := first+j*stride
			remove += mask[data.decode_u16(k) if stride==2 else data.decode_u32(k)]
		if remove < 2: kept.append_array(data.slice(first,first+3*stride))
	return kept


func _from_pattern(src: Dictionary, label: String) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tinted := src.has("c")
	for i in src.p.size():
		var bones := PackedInt32Array()
		var weights := PackedFloat32Array()
		for j in 4:
			var bone := bindings[int(src.j[i][j])]
			var w := float(src.w[i][j])
			if bone < 0 and w > .000001:
				push_error("Kael's uncovered right hand lost a native bind.")
				return null
			bones.append(maxi(bone,0))
			weights.append(w)
		st.set_bones(bones)
		st.set_weights(weights)
		st.set_normal(_v3(src.n[i]).normalized())
		st.set_uv(Vector2(src.uv[i][0],src.uv[i][1]))
		if tinted:
			var tint: Array = src.c[i]
			st.set_color(Color(tint[0],tint[1],tint[2],tint[3]))
		st.add_vertex(_v3(src.p[i]))
	for index in src.i: st.add_index(int(index))
	st.generate_tangents()
	var mesh := st.commit()
	mesh.resource_name = label
	mesh.surface_set_name(0,label)
	if tinted:
		var mat := StandardMaterial3D.new()
		mat.resource_name = label
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.roughness = .85 if label == "KaelHealedPalm" else .69
		mat.metallic_specular = .19 if label == "KaelHealedPalm" else .27
		mesh.surface_set_material(0,mat)
	return mesh


func _laid_glove(src: Array, mask: PackedByteArray) -> ArrayMesh:
	var pts: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = src[Mesh.ARRAY_TEX_UV]
	var ns: PackedVector3Array = src[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = src[Mesh.ARRAY_INDEX]
	var bounds := AABB()
	var first := true
	for i in mask.size():
		if mask[i]==0: continue
		bounds = AABB(pts[i],Vector3.ZERO) if first else bounds.expand(pts[i])
		first=false
	var middle := bounds.get_center()
	var flat := PackedVector3Array()
	var floor_y := INF
	flat.resize(mask.size())
	for i in mask.size():
		if mask[i]==0: continue
		var p := pts[i]-middle
		var along := inverse_lerp(bounds.end.x,bounds.position.x,pts[i].x)
		var tuck := smoothstep(.15,.88,along)*.0034
		flat[i]=Vector3(p.z + tuck*sin(p.z*38.),p.y*.33 + tuck*sin(p.z*73.+along*2.),-p.x)
		floor_y = minf(floor_y,flat[i].y)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(0,indices.size(),3):
		if mask[indices[k]] == 0 or mask[indices[k+1]] == 0 or mask[indices[k+2]] == 0: continue
		for c in 3:
			var i := indices[k+c]
			var n := ns[i]
			st.set_normal(Vector3(n.z,n.y/.33,-n.x).normalized())
			st.set_uv(uv[i])
			st.add_vertex(flat[i]-Vector3.UP*floor_y)
	st.index()
	st.generate_tangents()
	var mesh := st.commit()
	mesh.resource_name = "Kael's right ranger glove, set down"
	mesh.surface_set_name(0,"KaelRangerGloveLeather")
	return mesh
