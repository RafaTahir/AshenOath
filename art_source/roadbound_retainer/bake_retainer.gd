extends SceneTree
## Fit the retained human Deserter to the exact shipped armature. Its native
## combat equipment is the only geometry taken from the grave knight.

const SOURCE := "res://assets_external/characters_prepared/monsters/5da1537a47b82ffbd14adf0d.scn"
const HUMAN := "res://assets_external/characters_universal/runtime/Bandit_Deserter_Atlas.gltf"
const TEXTURE := "res://assets_external/characters_universal/runtime/Bandit_Deserter_Atlas.png"
const OUTPUT := "res://assets/characters/roadbound_retainer.res"
const EQUIPMENT := AABB(Vector3(-0.72, 1.4, -0.23), Vector3(0.05, 0.176, 1.085))

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		push_error("Pass the absolute path to cut_hood.gd after --")
		quit(1)
		return
	var knight: Node = load(SOURCE).instantiate()
	var source: Node = load(HUMAN).instantiate()
	var plate := knight.find_child("M04_FittedArmourAssembly", true, false) as MeshInstance3D
	var body := source.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var result := ArrayMesh.new()
	var success := plate != null and body != null and _body(result, body, plate)
	if success:
		var hood: Script = load(args[0])
		var to_native := _fit(body.skin, plate.skin)
		success = hood != null and hood.cut(result, plate.skin, to_native) and _carry_equipment(result, plate)
	source.free()
	knight.free()
	if not success:
		push_error("Roadbound Retainer could not be cut on the mounted human and native M04 bind meshes.")
		quit(1)
		return
	result.resource_name = "Roadbound Retainer in an open wool hood"
	quit(0 if ResourceSaver.save(result, OUTPUT, ResourceSaver.FLAG_COMPRESS) == OK else 1)

func _bind(skin: Skin, bone: StringName) -> int:
	for i in skin.get_bind_count():
		if skin.get_bind_name(i) == bone: return i
	return -1

func _fit(donor: Skin, native: Skin) -> Transform3D:
	# The two ranger armatures share joint-local rest frames. M04 was
	# uniformly scaled and lifted as a whole before its armour was fitted.
	return native.get_bind_pose(_bind(native, &"Head")).affine_inverse() * donor.get_bind_pose(_bind(donor, &"Head"))

func _body(out: ArrayMesh, human: MeshInstance3D, plate: MeshInstance3D) -> bool:
	var src := human.mesh as ArrayMesh
	var inverse := _fit(human.skin, plate.skin)
	var remap := PackedInt32Array()
	for i in human.skin.get_bind_count():
		var name := human.skin.get_bind_name(i)
		var bone := _bind(plate.skin, name)
		if bone < 0 and str(name).begins_with("Face_"): bone = _bind(plate.skin, &"Head")
		if bone < 0: return false
		remap.append(bone)
	var arrays := src.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	for i in vertices.size(): vertices[i] = inverse * vertices[i]
	for i in bones.size(): bones[i] = remap[bones[i]]
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_BONES] = bones
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], _lods(src, 0), src.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	var material := StandardMaterial3D.new()
	material.resource_name = "Deserter skin, mended tunic and worn boots"
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.80
	var img := Image.load_from_file(ProjectSettings.globalize_path(TEXTURE))
	if img == null or img.is_empty(): return false
	img.convert(Image.FORMAT_RGB8)
	img.resize(1536, 1536, Image.INTERPOLATE_LANCZOS)
	img.generate_mipmaps()
	var texture := PortableCompressedTexture2D.new()
	texture.set_keep_compressed_buffer(true)
	texture.create_from_image(img, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY, false, 0.92)
	material.albedo_texture = texture
	out.surface_set_material(0, material)
	out.surface_set_name(0, "LivingRoadRetainer")
	return true

func _lods(mesh: ArrayMesh, index: int) -> Dictionary:
	var surfaces: Array = mesh.get("_surfaces")
	var raw: Dictionary = surfaces[index]
	var table: Array = raw.get("lods", [])
	var wide := int(raw.vertex_count) > 65535
	var stride := 4 if wide else 2
	var result := {}
	for i in range(0, table.size(), 2):
		var bytes: PackedByteArray = table[i + 1]
		var indices := PackedInt32Array()
		indices.resize(bytes.size() / stride)
		for j in indices.size():
			indices[j] = bytes.decode_u32(j * stride) if wide else bytes.decode_u16(j * stride)
		result[table[i]] = indices
	return result

func _carry_equipment(out: ArrayMesh, plate: MeshInstance3D) -> bool:
	var mesh := plate.mesh as ArrayMesh
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
	var hand := _bind(plate.skin, &"hand_r")
	var stride := bones.size() / verts.size()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var remap := {}
	for i in verts.size():
		if not EQUIPMENT.has_point(verts[i]) or bones[i * stride] != hand or weights[i * stride] <= 0.999: continue
		remap[i] = remap.size()
		surface.set_normal(normals[i])
		surface.set_uv(uv[i])
		if not tangents.is_empty():
			surface.set_tangent(Plane(Vector3(tangents[4*i], tangents[4*i+1], tangents[4*i+2]), tangents[4*i+3]))
		surface.set_bones(PackedInt32Array([hand,0,0,0]))
		surface.set_weights(PackedFloat32Array([1,0,0,0]))
		surface.add_vertex(verts[i])
	if remap.is_empty(): return false
	var equipment := surface.commit_to_arrays()
	equipment[Mesh.ARRAY_INDEX] = _equipment_faces(arrays[Mesh.ARRAY_INDEX], remap)
	var lods := {}
	var src_lods := _lods(mesh, 0)
	for distance: float in src_lods:
		var few := _equipment_faces(src_lods[distance], remap)
		if not few.is_empty(): lods[distance] = few
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, equipment, [], lods)
	out.surface_set_name(out.get_surface_count()-1, "NativeHandEquipment")
	return true

func _equipment_faces(indices: PackedInt32Array, remap: Dictionary) -> PackedInt32Array:
	var result := PackedInt32Array()
	for i in range(0, indices.size(), 3):
		if remap.has(indices[i]) and remap.has(indices[i+1]) and remap.has(indices[i+2]):
			result.append(remap[indices[i]])
			result.append(remap[indices[i+1]])
			result.append(remap[indices[i+2]])
	return result
