extends SceneTree
## Keep the imported M20 surface layout and animation. Only the existing
## left-hand triangle indices are absent in this particular encounter copy.

const KEY := "wychwood_brute_creature|res://assets_external/design_pack_v1/creatures/M20_Wychwood_Brute.glb"
const BODY := "res://assets/characters/wychwood_brute_root_body.res"
const GRIP := "res://assets/characters/wychwood_brute_root_grip.res"


func _initialize() -> void:
	var actors: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var native: Node = load(str(actors[KEY].path)).instantiate()
	var owner := native.find_child("M20_Connected_Anatomy_SkinnedAssembly",true,false) as MeshInstance3D
	var payload: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	var ok := owner != null and owner.skin != null and _bake(owner,payload)
	native.free()
	quit(0 if ok else 1)


func _bake(owner: MeshInstance3D,data: Dictionary) -> bool:
	var native := owner.mesh as ArrayMesh
	var records: Array = native.get("_surfaces").duplicate(true)
	var hide := -1
	for s in native.get_surface_count():
		records[s].erase("material")
		if native.surface_get_name(s) == "M20_CharcoalOliveHide": hide=s
	if hide < 0: return false
	var arr := native.surface_get_arrays(hide)
	var source_p: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var erase := PackedByteArray()
	for p in source_p:
		erase.append(1 if p.x > .823 else 0)
	var info: Dictionary = records[hide]
	var stride := 2 if int(info.vertex_count) < 65536 else 4
	if int(info.index_count)*stride != info.index_data.size(): return false
	var kept := _retained(info.index_data,erase,stride)
	if kept.is_empty() or kept.size() == info.index_data.size(): return false
	info.index_data=kept
	info.index_count=int(kept.size()/stride)
	for i in range(1,info.get("lods",[]).size(),2):
		info.lods[i]=_retained(info.lods[i],erase,stride)
	var body := ArrayMesh.new()
	body.blend_shape_mode=native.blend_shape_mode
	for i in native.get_blend_shape_count(): body.add_blend_shape(native.get_blend_shape_name(i))
	body.set("_surfaces",records)
	body.custom_aabb=native.custom_aabb
	body.resource_name="Wychwood Brute · hide to the left wrist"
	var names := {}
	for i in owner.skin.get_bind_count(): names[str(owner.skin.get_bind_name(i))]=i
	var map := PackedInt32Array()
	for n: String in data.names: map.append(int(names.get(n,-1)))
	var grip := ArrayMesh.new()
	if not _surface(grip,data.bark,map,true) or not _surface(grip,data.stone,map,false): return false
	grip.resource_name="The root gripping a lump of stone"
	for item: Array in [[body,BODY],[grip,GRIP]]:
		var err := ResourceSaver.save(item[0],item[1],ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
		if err != OK:
			push_error("Could not bake %s: %s"%[item[1],error_string(err)])
			return false
	print("Baked Wychwood Brute's left root hand and river stone.")
	return true


func _retained(source: PackedByteArray,erase: PackedByteArray,stride: int) -> PackedByteArray:
	var result := PackedByteArray()
	for i in range(0,source.size(),3*stride):
		var keep := true
		for c in 3:
			var o := i+c*stride
			var index := source.decode_u16(o) if stride==2 else source.decode_u32(o)
			if erase[index] != 0: keep=false
		if keep: result.append_array(source.slice(i,i+3*stride))
	return result


func _vec(a: Array) -> Vector3:
	return Vector3(a[0],a[1],a[2])


func _surface(mesh: ArrayMesh,src: Dictionary,map: PackedInt32Array,bark: bool) -> bool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in src.p.size():
		var js := PackedInt32Array()
		var ws := PackedFloat32Array()
		for k in 4:
			var weight := float(src.w[i][k])
			var bone := map[int(src.j[i][k])]
			if bone < 0 and weight > .00001: return false
			js.append(maxi(0,bone))
			ws.append(weight)
		st.set_bones(js)
		st.set_weights(ws)
		st.set_uv(Vector2(src.uv[i][0],src.uv[i][1]))
		st.set_color(Color(src.c[i][0],src.c[i][1],src.c[i][2]))
		st.set_normal(_vec(src.n[i]).normalized())
		st.add_vertex(_vec(src.p[i]))
	for index in src.i: st.add_index(int(index))
	st.generate_tangents()
	st.set_material(_finish(bark))
	st.commit(mesh)
	mesh.surface_set_name(mesh.get_surface_count()-1,"WychwoodLivingRoot" if bark else "WychwoodClearingStone")
	return true


func _finish(bark: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.resource_name="Ridged umber root" if bark else "Worn grey clearing stone"
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.roughness=.94 if bark else .87
	mat.metallic_specular=.16 if bark else .23
	var n := 96
	var img := Image.create_empty(n,n,false,Image.FORMAT_L8)
	var rng := RandomNumberGenerator.new()
	rng.seed=93852 if bark else 1736
	for y in n:
		for x in n:
			var u := float(x)/n
			var v := float(y)/n
			var small := rng.randf_range(-.036,.032)
			if bark:
				var bend := u+.022*sin(TAU*v)+.009*cos(TAU*(v*2.+u*3.))
				small += .037*sin(TAU*(bend*9.+v))-.099*pow(.5+.5*sin(TAU*bend*18.),6)
			else:
				small += .027*sin(TAU*(u*7.-v*5.))+.021*cos(TAU*(u*13.+v*11.))
			var value := clampf(.93+small,0.,1.)
			img.set_pixel(x,y,Color(value,value,value))
	img.generate_mipmaps()
	mat.albedo_texture=ImageTexture.create_from_image(img)
	return mat
