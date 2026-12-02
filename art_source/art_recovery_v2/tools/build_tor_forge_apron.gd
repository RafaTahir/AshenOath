extends SceneTree
## Refit Tor's original HotScaleThighPatch to the outside of his motion-fitted
## split apron. The native rig, bindings, authored clothing UVs and LOD indices
## remain the ones from C04. Run as a headless Godot asset bake.

const INDEX := "res://data/prepared_actors.json"
const C04 := "blacksmith_tor|res://assets_external/design_pack_v1/humans/C04_Blacksmith_Tor.glb"
const BODY := ^"Armature/Skeleton3D/C04_MotionFittedAssembly"
const OUTPUT := "res://assets_external/characters_prepared/opening/tor_forge_apron.res"
const CLOTH := 1
const WORN := Color("#805e43")
const CHAR := Color("#322a26")

var arrays: Array
var outer := PackedInt32Array()
var pits: Array[Vector4] = []

func _initialize() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(INDEX))
	var packed := load(str(catalog[C04]["path"])) as PackedScene
	var actor := packed.instantiate()
	var body := actor.get_node(BODY) as MeshInstance3D
	var original := body.mesh as ArrayMesh
	arrays = original.surface_get_arrays(CLOTH)
	_collect_apron()
	if not _fit_thigh():
		push_error("Could not fit Tor's authored patch to his split apron.")
		actor.free()
		quit(1)
		return
	var garment := (body.get_active_material(CLOTH) as StandardMaterial3D).duplicate() as StandardMaterial3D
	_wear(garment)
	var revised := ArrayMesh.new()
	revised.add_surface_from_arrays(original.surface_get_primitive_type(CLOTH), arrays, [], {},
			original.surface_get_format(CLOTH) & (Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS | Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES))
	revised.surface_set_name(0, original.surface_get_name(CLOTH))
	revised.surface_set_material(0, garment)
	# Copy the native serialized surfaces, so untouched materials, vertex buffers
	# and distance meshes survive the bake verbatim. No triangle index changed.
	var surfaces: Array = original.get("_surfaces").duplicate()
	var replacement: Dictionary = revised.get("_surfaces")[0]
	if surfaces[CLOTH].has("lods"):
		replacement["lods"] = surfaces[CLOTH]["lods"]
	surfaces[CLOTH] = replacement
	var mesh := ArrayMesh.new()
	mesh.set("_surfaces", surfaces)
	mesh.custom_aabb = original.custom_aabb
	mesh.resource_name = "Tor's work-worn split apron and original C04 assembly"
	var result := ResourceSaver.save(mesh, OUTPUT, ResourceSaver.FLAG_COMPRESS)
	actor.free()
	if result == OK:
		print("Built ", OUTPUT)
	else:
		push_error(error_string(result))
	quit(result)

func _collect_apron() -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in range(0, indices.size(), 3):
		var a := indices[i]
		var b := indices[i + 1]
		var c := indices[i + 2]
		# Tailoring tile 3 is the split apron proper, tile 2 is its thigh patch.
		if mini(int(uv[a].x * 4), mini(int(uv[b].x * 4), int(uv[c].x * 4))) != 3:
			continue
		var low := points[a].min(points[b]).min(points[c])
		var high := points[a].max(points[b]).max(points[c])
		if low.x <= 0.17 and high.x >= 0.035 and low.y <= 0.81 and high.y >= 0.57:
			outer.append_array(indices.slice(i, i + 3))

func _fit_thigh() -> bool:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
	var binds: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var stride := weights.size() / points.size()
	var fitted := 0
	for i in points.size():
		if int(uv[i].x * 4) != 2:
			continue
		var p := points[i]
		var front := -INF
		var contacts := PackedInt32Array()
		var share := Vector3.ZERO
		for j in range(0, outer.size(), 3):
			var a := points[outer[j]]
			var b := points[outer[j + 1]]
			var c := points[outer[j + 2]]
			var ab := Vector2(b.x - a.x, b.y - a.y)
			var ac := Vector2(c.x - a.x, c.y - a.y)
			var ap := Vector2(p.x - a.x, p.y - a.y)
			var det := ab.cross(ac)
			if absf(det) < 1.0e-10:
				continue
			var u := ap.cross(ac) / det
			var v := ab.cross(ap) / det
			var w := 1.0 - u - v
			if minf(w, minf(u, v)) < -0.00001:
				continue
			var z := w * a.z + u * b.z + v * c.z
			if z > front:
				front = z
				contacts = outer.slice(j, j + 3)
				share = Vector3(w, u, v)
		if contacts.is_empty():
			return false
		# Preserve the two faces of the existing leather panel and keep it
		# seated during a stride by giving it the outer leather's actual weights.
		var face := clampf(normals[i].z * 0.5 + 0.5, 0.0, 1.0)
		var normal := Vector3.ZERO
		var influence := {}
		for corner in 3:
			var at := contacts[corner]
			normal += normals[at] * share[corner]
			for j in stride:
				var index := at * stride + j
				var amount := weights[index] * share[corner]
				if amount > 0:
					var bone := binds[index]
					influence[bone] = float(influence.get(bone, 0.0)) + amount
		var bones := influence.keys()
		bones.sort_custom(func(a, b): return influence[a] > influence[b])
		var total := 0.0
		for j in stride:
			binds[i * stride + j] = int(bones[j]) if j < bones.size() else 0
			weights[i * stride + j] = float(influence[bones[j]]) if j < bones.size() else 0.0
			total += weights[i * stride + j]
		for j in stride:
			weights[i * stride + j] /= total
		p.z = front + lerpf(0.0011, 0.0044, face)
		points[i] = p
		normal = normal.normalized()
		if normal.z < 0:
			normal = -normal
		if absf(normals[i].z) > 0.5:
			normals[i] = normal if face > 0.5 else -normal
			if not tangents.is_empty():
				var along := Vector3.RIGHT.slide(normals[i]).normalized()
				tangents[i * 4] = along.x
				tangents[i * 4 + 1] = along.y
				tangents[i * 4 + 2] = along.z
		fitted += 1
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_BONES] = binds
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	return fitted > 0

func _wear(material: StandardMaterial3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 40407
	for i in 40:
		# The largest flakes strike off-centre. Small pocks feather outward.
		var centre := Vector2(rng.randfn(0.58, 0.19), rng.randfn(0.56, 0.20))
		pits.append(Vector4(centre.x, centre.y, rng.randf_range(0.008, 0.054), rng.randf_range(0.45, 1.0)))
	var image := material.albedo_texture.get_image()
	if image.is_compressed():
		image.decompress()
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	# Blender's tile 2 maps to [.505,.745] x [.51,.99] in Godot's UVs.
	var lo := Vector2(0.505, 0.51)
	var size := Vector2(0.24, 0.48)
	var dims := Vector2(image.get_size())
	var first := Vector2i((lo * dims).floor()) - Vector2i(3, 3)
	var last := Vector2i(((lo + size) * dims).ceil()) + Vector2i(3, 3)
	for y in range(first.y, last.y):
		for x in range(first.x, last.x):
			var q := ((Vector2(x + 0.5, y + 0.5) / dims - lo) / size).clamp(Vector2.ZERO, Vector2.ONE)
			var grain := image.get_pixel(x, y)
			var color := Color("#674b39").lerp(grain, 0.28)
			var edge := minf(minf(q.x, 1.0 - q.x), minf(q.y, 1.0 - q.y) * 1.72)
			var corner := 0.45 + 0.52 * absf(q.y - 0.50)
			color = color.lerp(WORN, (1.0 - smoothstep(0.008, 0.060, edge)) * corner)
			# A few oblique rubbing lines cross the heat-darkened centre.
			var rub := sin((q.y * 1.72 + q.x * 0.45) * 105.0 + sin(q.x * 9.0) * 2.0)
			var sweep := exp(-pow((q.x - 0.25) / 0.21, 2) - pow((q.y - 0.73) / 0.19, 2))
			color = color.lerp(WORN, maxf(rub - 0.68, 0.0) * sweep)
			for pit in pits:
				var delta := Vector2(q.x - pit.x, (q.y - pit.y) * 1.72)
				var distance := delta.length() / pit.z
				if distance >= 1.65:
					continue
				var irregular := distance + 0.13 * sin(3.0 * delta.angle() + pit.y * 13.0)
				var lip := (1.0 - smoothstep(0.10, 0.40, absf(irregular - 0.96))) * pit.w
				color = color.lerp(WORN, 0.47 * lip)
				color = color.lerp(CHAR, (1.0 - smoothstep(0.45, 1.04, irregular)) * pit.w)
			color.a = grain.a
			image.set_pixel(x, y, color)
	image.generate_mipmaps()
	var texture := PortableCompressedTexture2D.new()
	texture.set_keep_compressed_buffer(true)
	texture.create_from_image(image, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	texture.resource_name = "C04 leather with burnished edge and forge-scale pits"
	material.albedo_texture = texture
	material.resource_name = "Tor's worn forge leathers"
