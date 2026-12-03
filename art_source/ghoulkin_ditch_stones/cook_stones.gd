extends SceneTree
## Offline reader/cooker for the first road Ghoulkin. Called by author_stones.py.
const DONOR := "res://assets_external/characters_prepared/monsters/167225684a08f30a29e2ea17.scn"
const OUT := "res://assets/characters/wychwood_hunters/m01_ditch_stones.res"
const BODY := "M01_Connected_Anatomy_SkinnedAssembly"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2:
		quit(ERR_INVALID_PARAMETER)
		return
	if args[0] == "source":
		quit(_source(args[1]))
	else:
		quit(_cook(args[1]))

func _source(path: String) -> int:
	var actor := (load(DONOR) as PackedScene).instantiate()
	var body := actor.find_child(BODY, true, false) as MeshInstance3D
	if body == null or body.skin == null:
		actor.free()
		return ERR_INVALID_DATA
	var source := body.mesh as ArrayMesh
	var result := {}
	for slot in body.skin.get_bind_count():
		if body.skin.get_bind_name(slot) == &"Head":
			result.head_bind = slot
	for surface in source.get_surface_count():
		var label := source.surface_get_name(surface).to_lower()
		var mat := source.surface_get_material(surface)
		if mat != null:
			label += " " + mat.resource_name.to_lower()
		var part := ""
		if "peatskin" in label: part = "skin"
		elif "recessed_mouth" in label: part = "mouth"
		elif "uneven_worn_teeth" in label: part = "teeth"
		else: continue
		var arrays := source.surface_get_arrays(surface)
		var pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normal: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var uv := PackedVector2Array()
		if arrays[Mesh.ARRAY_TEX_UV] != null: uv = arrays[Mesh.ARRAY_TEX_UV]
		var vertices := []
		var faces := []
		var mapped := {}
		for triangle in range(0, indices.size(), 3):
			var a := pos[indices[triangle]]
			var b := pos[indices[triangle + 1]]
			var c := pos[indices[triangle + 2]]
			var lo := a.min(b).min(c)
			var hi := a.max(b).max(c)
			if part == "skin" and (hi.x < -.055 or lo.x > .055 or hi.y < 1.505 or lo.y > 1.560 or hi.z < .1):
				continue
			for j in 3:
				var idx := indices[triangle+j]
				if not mapped.has(idx):
					mapped[idx] = vertices.size()
					var v := pos[idx]
					var n := normal[idx]
					var tex := uv[idx] if not uv.is_empty() else Vector2.ZERO
					vertices.append([v.x,v.y,v.z,n.x,n.y,n.z,tex.x,tex.y])
				faces.append(mapped[idx])
		result[part] = {"v":vertices, "i":faces,"surface":surface}
	actor.free()
	if not (result.has("skin") and result.has("mouth") and result.has("teeth") and result.has("head_bind")):
		return ERR_INVALID_DATA
	var out := FileAccess.open(path.path_join("donor.json"), FileAccess.WRITE)
	if out == null: return ERR_FILE_CANT_WRITE
	out.store_string(JSON.stringify(result))
	return OK

func _v3(a: Array, i: int = 0) -> Vector3:
	return Vector3(a[i],a[i+1],a[i+2])

func _map(path: String) -> PortableCompressedTexture2D:
	var image := Image.load_from_file(path)
	image.generate_mipmaps()
	var texture := PortableCompressedTexture2D.new()
	texture.set_keep_compressed_buffer(true)
	texture.create_from_image(image, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	return texture

func _cook(path: String) -> int:
	var model: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path.path_join("fitted.json")))
	if model.is_empty(): return ERR_INVALID_DATA
	var stone := StandardMaterial3D.new()
	stone.resource_name = "Three wet brook pebbles"
	stone.albedo_texture = _map(path.path_join("pebbles.png"))
	stone.roughness_texture = _map(path.path_join("roughness.png"))
	stone.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	stone.roughness = 1.
	stone.metallic_specular = .47
	var mesh := ArrayMesh.new()
	mesh.resource_name = "The ditch Ghoulkin's pebbles and lower lip"
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	mesh.add_blend_shape("ShapesTheWord")
	var bone := int(model.head)
	for key: String in ["throat","lip","stones"]:
		var part: Dictionary = model[key]
		var points := PackedVector3Array()
		var normals := PackedVector3Array()
		var uv := PackedVector2Array()
		var tangents := PackedFloat32Array()
		var delta := PackedVector3Array()
		var delta_n := PackedVector3Array()
		var delta_t := PackedFloat32Array()
		var joints := PackedInt32Array()
		var weights := PackedFloat32Array()
		for v: Array in part.v:
			var n := _v3(v,3)
			var tangent := Vector3.RIGHT.slide(n).normalized()
			if tangent.is_zero_approx(): tangent = Vector3.UP.slide(n).normalized()
			points.append(_v3(v))
			normals.append(n)
			uv.append(Vector2(v[6],v[7]))
			tangents.append_array(PackedFloat32Array([tangent.x,tangent.y,tangent.z,1.]))
			delta.append(_v3(v,8))
			delta_n.append(_v3(v,11))
			delta_t.append_array(PackedFloat32Array([0.,0.,0.,0.]))
			joints.append_array(PackedInt32Array([bone,0,0,0]))
			weights.append_array(PackedFloat32Array([1.,0.,0.,0.]))
		var base := []; base.resize(Mesh.ARRAY_MAX)
		base[Mesh.ARRAY_VERTEX] = points
		base[Mesh.ARRAY_NORMAL] = normals
		base[Mesh.ARRAY_TANGENT] = tangents
		base[Mesh.ARRAY_TEX_UV] = uv
		base[Mesh.ARRAY_BONES] = joints
		base[Mesh.ARRAY_WEIGHTS] = weights
		base[Mesh.ARRAY_INDEX] = PackedInt32Array(part.i)
		var shape := []; shape.resize(Mesh.ARRAY_MAX)
		shape[Mesh.ARRAY_VERTEX] = delta
		shape[Mesh.ARRAY_NORMAL] = delta_n
		shape[Mesh.ARRAY_TANGENT] = delta_t
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,base,[shape])
		var surface := mesh.get_surface_count() - 1
		mesh.surface_set_name(surface,key)
		if key == "stones": mesh.surface_set_material(surface,stone)
	mesh.set_meta("head_bind",bone)
	mesh.set_meta("pebble",_v3(model.pebble))
	mesh.set_meta("outward",_v3(model.outward))
	mesh.set_meta("skin_surface",int(model.skin_surface))
	mesh.set_meta("mouth_surface",int(model.mouth_surface))
	var err := ResourceSaver.save(mesh,OUT,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Brook stones ",error_string(err),". Native front samples: ",model.centres,"; widths (mm) ",model.widths_mm)
	return err
