extends SceneTree

## Native cook, after fit_cart_straps.py. The little heartwood component keeps
## its original UVs, texture source, normals and skin while it expands.
const KEY := "rootbound_colossus_boss|res://assets_external/design_pack_v1/creatures/M06_Rootbound_Colossus.glb"
const ART := "res://assets/characters/rootbound_cart_iron.res"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		push_error("Supply the cart-strap fitting JSON after --")
		quit(1)
		return
	var fit: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var scene := load(str(catalog[KEY].path)) as PackedScene
	var model := scene.instantiate()
	var source := model.find_child("M06_Connected_Anatomy_SkinnedAssembly", true, false) as MeshInstance3D
	var result := _build(source, fit)
	model.free()
	quit(result)


func _build(source: MeshInstance3D, fit: Dictionary) -> int:
	if source == null or source.skin == null or not fit.has("fastenings"): return ERR_INVALID_DATA
	var wood := -1
	for i in source.mesh.get_surface_count():
		if source.mesh.surface_get_material(i).resource_name == &"M06_OldHeartwood":
			wood = i
	var rig := source.get_node_or_null(source.skeleton) as Skeleton3D
	if rig == null or wood < 0: return ERR_INVALID_DATA
	var torso := rig.find_bone(&"Body")
	var bind := -1
	for i in source.skin.get_bind_count():
		if source.skin.get_bind_name(i) == &"Body" or (torso >= 0 and source.skin.get_bind_bone(i) == torso):
			bind = i
			break
	if bind < 0: return ERR_INVALID_DATA
	var mesh := ArrayMesh.new()
	mesh.resource_name = "The Rootbound Colossus’s salvaged cart iron and its original heartwood"
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_blend_shape(&"RivetLifting")
	mesh.add_blend_shape(&"KnotUnbound")
	var chunk := source.mesh.surface_get_arrays(wood)
	var points: PackedVector3Array = chunk[Mesh.ARRAY_VERTEX]
	var shapes: Array[Array] = []
	for amount: float in [.16, 1.]:
		var shape := _empty()
		var target := points.duplicate()
		for i in points.size():
			target[i] = _expand_grain(points[i], amount)
		shape[Mesh.ARRAY_VERTEX] = target
		# Transform the stock tangent frame with the local deformation.
		var normals: PackedVector3Array = chunk[Mesh.ARRAY_NORMAL].duplicate()
		var tangents := PackedFloat32Array()
		if chunk[Mesh.ARRAY_TANGENT] != null: tangents = chunk[Mesh.ARRAY_TANGENT].duplicate()
		for i in points.size():
			var p := points[i]
			var e := .0002
			var v := target[i]
			var jacobian := Basis((_expand_grain(p+Vector3.RIGHT*e,amount)-v)/e,
					(_expand_grain(p+Vector3.UP*e,amount)-v)/e, (_expand_grain(p+Vector3.BACK*e,amount)-v)/e)
			normals[i] = (jacobian.inverse().transposed()*normals[i]).normalized()
			if not tangents.is_empty():
				var t := (jacobian*Vector3(tangents[4*i],tangents[4*i+1],tangents[4*i+2])).normalized()
				tangents[4*i]=t.x
				tangents[4*i+1]=t.y
				tangents[4*i+2]=t.z
		shape[Mesh.ARRAY_NORMAL] = normals
		if not tangents.is_empty(): shape[Mesh.ARRAY_TANGENT] = tangents
		shapes.append(shape)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, chunk, shapes)
	mesh.surface_set_name(0, "M06_OldHeartwood")
	mesh.set_meta(&"wood_vertices", points.size())
	mesh.set_meta(&"torso_bind", bind)
	for key: String in ["iron","fastenings"]:
		_hardware(mesh,fit[key],bind,key)
	mesh.custom_aabb = source.get_aabb().grow(.25)
	var error := ResourceSaver.save(mesh,ART,ResourceSaver.FLAG_COMPRESS)
	if error == OK:
		var saved := FileAccess.open(ART, FileAccess.READ)
		print("Cooked %s, %d bytes; posed %d original heartwood vertices with %d fitted iron vertices." % [ART,saved.get_length(),points.size(),fit.iron.rest.size()+fit.fastenings.rest.size()])
	return error


func _expand_grain(p: Vector3, amount: float) -> Vector3:
	# Both ends of the tall fibre bundle stay seated inside the old trunk.
	var middle := smoothstep(1.93,2.66,p.y)*(1.-smoothstep(2.80,3.17,p.y))
	p.x += (p.x+.008)*.66*middle*amount
	p.z += (.138+(p.z-.48)*.19)*middle*amount
	p.y += .027*middle*amount
	return p


func _hardware(mesh: ArrayMesh, fit: Dictionary, bind: int, kind: String) -> void:
	var base := _empty()
	var triangles := PackedInt32Array(fit.triangles)
	var shapes: Array[Array] = []
	for pose: String in ["rest","loose","open"]:
		var a := _empty()
		var pts := PackedVector3Array()
		for v: Array in fit[pose]: pts.append(Vector3(v[0],v[1],v[2]))
		a[Mesh.ARRAY_VERTEX] = pts
		a[Mesh.ARRAY_NORMAL] = _normals(pts,triangles)
		if pose == "rest": base = a
		else: shapes.append(a)
	var weight := PackedFloat32Array()
	var bones := PackedInt32Array()
	var colors := PackedColorArray()
	for rgb: Array in fit.colors:
		colors.append(Color(rgb[0],rgb[1],rgb[2],1.).srgb_to_linear())
		weight.append_array(PackedFloat32Array([1.,0.,0.,0.]))
		bones.append_array(PackedInt32Array([bind,0,0,0]))
	base[Mesh.ARRAY_WEIGHTS] = weight
	base[Mesh.ARRAY_BONES] = bones
	base[Mesh.ARRAY_INDEX] = triangles
	base[Mesh.ARRAY_COLOR] = colors
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,base,shapes)
	var steel := StandardMaterial3D.new()
	steel.resource_name = "Hammered wagon straps" if kind == "iron" else "Worn peened heads and sheared eye"
	steel.vertex_color_use_as_albedo = true
	steel.roughness = .72 if kind == "iron" else .49
	steel.metallic = .49 if kind == "iron" else .69
	mesh.surface_set_material(mesh.get_surface_count()-1,steel)
	mesh.surface_set_name(mesh.get_surface_count()-1,kind)


func _normals(points: PackedVector3Array, index: PackedInt32Array) -> PackedVector3Array:
	var normals := PackedVector3Array()
	normals.resize(points.size())
	for i in range(0,index.size(),3):
		var a := index[i]
		var b := index[i+1]
		var c := index[i+2]
		var n := (points[c]-points[a]).cross(points[b]-points[a])
		normals[a] += n
		normals[b] += n
		normals[c] += n
	for i in normals.size(): normals[i] = normals[i].normalized()
	return normals


func _empty() -> Array:
	var result: Array = []
	result.resize(Mesh.ARRAY_MAX)
	return result
