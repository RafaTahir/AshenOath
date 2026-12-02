extends SceneTree
## Refit the existing CutOathRibbon island in C07's native clothing surface.
## Godot --headless --path <game project> --script <this file>

const CAST_INDEX := "res://data/prepared_actors.json"
const C07 := "captain_senn|res://assets_external/design_pack_v1/humans/C07_Captain_Senn.glb"
const BODY := ^"Armature/Skeleton3D/C07_MotionFittedAssembly"
const OUTPUT := "res://assets_external/characters_prepared/characters/senn_cut_oath_ribbon.res"
const CLOTH := 1
const TILE_START := Vector2(0.255, 0.51)
const TILE_SIZE := Vector2(0.24, 0.48)

var uniform: Array[Array] = []
var facets: Array[Vector4i] = []

func _initialize() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CAST_INDEX))
	var packed := load(str(catalog[C07]["path"])) as PackedScene
	var actor := packed.instantiate()
	var body := actor.get_node(BODY) as MeshInstance3D
	var original := body.mesh as ArrayMesh
	# The real jacket and retained plate determine where the cloth can lie.
	for surface in [2, 5]:
		_collect(original.surface_get_arrays(surface))
	var cloth := original.surface_get_arrays(CLOTH)
	if not _dress(cloth):
		push_error("Senn's original ribbon could not be seated on his uniform.")
		actor.free()
		quit(1)
		return
	var finish := (body.get_active_material(CLOTH) as StandardMaterial3D).duplicate() as StandardMaterial3D
	_weave(finish)
	var updated := ArrayMesh.new()
	updated.add_surface_from_arrays(original.surface_get_primitive_type(CLOTH), cloth, [], {},
			original.surface_get_format(CLOTH) & (Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS | Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES))
	updated.surface_set_name(0, original.surface_get_name(CLOTH))
	updated.surface_set_material(0, finish)
	# Native storage carries the other five surfaces with their complete LODs
	# and bindings. This clothing surface retains its vertex and triangle IDs.
	var surfaces: Array = original.get("_surfaces").duplicate()
	var replacement: Dictionary = updated.get("_surfaces")[0]
	if surfaces[CLOTH].has("lods"):
		replacement["lods"] = surfaces[CLOTH]["lods"]
	surfaces[CLOTH] = replacement
	var mesh := ArrayMesh.new()
	mesh.set("_surfaces", surfaces)
	mesh.custom_aabb = original.custom_aabb
	mesh.resource_name = "Captain Senn with his cut military oath ribbon"
	var result := ResourceSaver.save(mesh, OUTPUT, ResourceSaver.FLAG_COMPRESS)
	actor.free()
	if result == OK:
		print("Built ", OUTPUT)
	else:
		push_error(error_string(result))
	quit(result)

func _collect(arrays: Array) -> void:
	var slots := uniform.size()
	uniform.append(arrays)
	var p: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in range(0, ix.size(), 3):
		var a := p[ix[i]]
		var b := p[ix[i + 1]]
		var c := p[ix[i + 2]]
		var low := a.min(b).min(c)
		var high := a.max(b).max(c)
		if low.x <= 0.112 and high.x >= 0.057 and low.y <= 1.455 and high.y >= 1.285 and high.z > 0.02:
			facets.append(Vector4i(ix[i], ix[i + 1], ix[i + 2], slots))

func _dress(cloth: Array) -> bool:
	var points: PackedVector3Array = cloth[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = cloth[Mesh.ARRAY_NORMAL]
	var tangents: PackedFloat32Array = cloth[Mesh.ARRAY_TANGENT]
	var uv: PackedVector2Array = cloth[Mesh.ARRAY_TEX_UV]
	var binds: PackedInt32Array = cloth[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = cloth[Mesh.ARRAY_WEIGHTS]
	var slots := weights.size() / points.size()
	var matched := 0
	for i in points.size():
		var address := (uv[i] - TILE_START) / TILE_SIZE
		if address.x < -0.001 or address.x > 1.001 or address.y < -0.001 or address.y > 1.001:
			continue
		var u := clampf(address.x, 0.0, 1.0)
		var t := clampf(address.y, 0.0, 1.0)
		var p := points[i]
		# The ribbon is tacked flat near the breast. Its lower, cut end pulls a
		# little to one side. Two unravelled warp ends interrupt the shear line.
		var tip := smoothstep(0.80, 1.0, t)
		p.x += (u - 0.5) * 0.003 - 0.006 * t * t + 0.0013 * sin(PI * t)
		var ends := exp(-pow((u - 0.20) / 0.027, 2)) + 0.64 * exp(-pow((u - 0.65) / 0.029, 2))
		p.y += tip * (0.013 * u + 0.0012 * sin(u * 26.0) - 0.0040 * ends)
		var best := -INF
		var face := Vector4i(-1, -1, -1, -1)
		var fraction := Vector3.ZERO
		for f in facets:
			var support: PackedVector3Array = uniform[f.w][Mesh.ARRAY_VERTEX]
			var a := support[f.x]
			var b := support[f.y]
			var c := support[f.z]
			var ab := Vector2(b.x - a.x, b.y - a.y)
			var ac := Vector2(c.x - a.x, c.y - a.y)
			var ap := Vector2(p.x - a.x, p.y - a.y)
			var det := ab.cross(ac)
			if absf(det) < 1.0e-10: continue
			var v := ap.cross(ac) / det
			var w := ab.cross(ap) / det
			var h := 1.0 - v - w
			if minf(h, minf(v, w)) < -0.00001: continue
			var z := h * a.z + v * b.z + w * c.z
			if z > best:
				best = z
				face = f
				fraction = Vector3(h, v, w)
		if face.w < 0: return false
		var arrays := uniform[face.w]
		var jp: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var jn: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var jb: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var jw: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var input_slots := jw.size() / jp.size()
		var influence := {}
		var outer_normal := Vector3.ZERO
		for corner in 3:
			var index: int = face[corner]
			outer_normal += jn[index] * fraction[corner]
			for j in input_slots:
				var k := index * input_slots + j
				var amount := jw[k] * fraction[corner]
				if amount > 0.0: influence[jb[k]] = float(influence.get(jb[k], 0.0)) + amount
		var strongest := influence.keys()
		strongest.sort_custom(func(a, b): return influence[a] > influence[b])
		var total := 0.0
		for j in slots:
			binds[i * slots + j] = int(strongest[j]) if j < strongest.size() else 0
			weights[i * slots + j] = float(influence[strongest[j]]) if j < strongest.size() else 0.0
			total += weights[i * slots + j]
		for j in slots:
			weights[i * slots + j] /= total
		var facing := normals[i].z
		var tuck := 0.00135 * exp(-pow((t - 0.045) / 0.025, 2))
		var fold := 0.00110 * sin(u * PI) * sin(t * PI * 1.14)
		p.z = best + 0.00125 + clampf(facing * 0.5 + 0.5, 0, 1) * 0.00135 + tuck + fold + tip * 0.0032
		points[i] = p
		if absf(facing) > 0.45:
			outer_normal = outer_normal.normalized()
			if outer_normal.z < 0: outer_normal = -outer_normal
			normals[i] = outer_normal if facing > 0 else -outer_normal
			if not tangents.is_empty():
				var tangent := Vector3.RIGHT.slide(normals[i]).normalized()
				tangents[i * 4] = tangent.x
				tangents[i * 4 + 1] = tangent.y
				tangents[i * 4 + 2] = tangent.z
		matched += 1
	cloth[Mesh.ARRAY_VERTEX] = points
	cloth[Mesh.ARRAY_NORMAL] = normals
	cloth[Mesh.ARRAY_TANGENT] = tangents
	cloth[Mesh.ARRAY_BONES] = binds
	cloth[Mesh.ARRAY_WEIGHTS] = weights
	return matched > 0

func _weave(material: StandardMaterial3D) -> void:
	var image := material.albedo_texture.get_image()
	if image.is_compressed(): image.decompress()
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	var size := Vector2(image.get_size())
	var low := Vector2i((TILE_START * size).floor()) - Vector2i(3, 3)
	var high := Vector2i(((TILE_START + TILE_SIZE) * size).ceil()) + Vector2i(3, 3)
	var noise := FastNoiseLite.new()
	noise.seed = 107
	noise.frequency = 0.075
	var cloth := Color("#a9997c")
	var cut := Color("#c6b79a")
	var seam := Color("#736956")
	for y in range(low.y, high.y):
		for x in range(low.x, high.x):
			var q := ((Vector2(x + 0.5, y + 0.5) / size - TILE_START) / TILE_SIZE).clamp(Vector2.ZERO, Vector2.ONE)
			var original := image.get_pixel(x, y)
			var warp := cos(q.x * 27.0 * TAU + 0.11 * sin(q.y * 12))
			var weft := cos(q.y * 101.0 * TAU + 0.18 * sin(q.x * 9))
			var twill := cos(TAU * (q.x * 9.0 + q.y * 33.0))
			var nap := noise.get_noise_2d(x * 1.3, y * 0.3)
			var field := cloth.lerp(original, 0.10).lerp(cut, 0.13 * q.y)
			field = field.darkened(0.064 - 0.020 * warp - 0.014 * weft - 0.014 * twill - nap * 0.065)
			var edge := minf(q.x, 1.0 - q.x)
			field = field.lerp(seam, (1.0 - smoothstep(0.007, 0.047, edge)) * 0.45)
			var broken_ends := smoothstep(0.925 + warp * 0.025, 0.990, q.y)
			field = field.lerp(cut, broken_ends * (0.61 + 0.19 * warp))
			var turned := exp(-pow((q.y - 0.055) / 0.010, 2))
			field = field.lerp(seam, 0.28 * turned)
			# Three dull, ordinary tacking stitches are the only mark on the strip.
			var stitch := (1.0 - smoothstep(0.018, 0.037, absf(q.x - 0.50))) * exp(-pow((q.y - 0.067) / 0.008, 2))
			for side in [0.20, 0.80]:
				stitch += (1.0 - smoothstep(0.018, 0.036, absf(q.x - side))) * exp(-pow((q.y - 0.065) / 0.008, 2))
			field = field.lerp(cut, clampf(stitch * 0.72, 0, 1))
			field.a = original.a
			image.set_pixel(x, y, field)
	image.generate_mipmaps()
	var texture := PortableCompressedTexture2D.new()
	texture.set_keep_compressed_buffer(true)
	texture.create_from_image(image, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	texture.resource_name = "C07 faded buff twill with cut yarn ends"
	material.albedo_texture = texture
	material.resource_name = "Senn's original clothing and severed oath ribbon"
