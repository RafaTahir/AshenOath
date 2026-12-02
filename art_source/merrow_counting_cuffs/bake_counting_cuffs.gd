extends SceneTree
## Cut two turned work sleeves around Merrow's own coat and forearms. Each
## circumference and its skin binds come from a cross section of the C10 body.

const ACTOR := "vargan_steward|res://assets_external/design_pack_v1/humans/C10_Steward_Merrow.glb"
const OUT := "res://assets/characters/merrow_counting_cuffs.res"
const DIVISIONS := 32
# Rest-space arm station, cloth thickness, position along the textile pattern.
# The doubled rings turn the cloth back at its green facing and linen lip.
const CUT := [
	Vector3(0.463, 0.0015, 0.00), Vector3(0.480, 0.005, 0.07),
	Vector3(0.504, 0.008, 0.16), Vector3(0.524, 0.007, 0.24),
	Vector3(0.547, 0.008, 0.34), Vector3(0.559, 0.006, 0.38),
	Vector3(0.558, 0.011, 0.40), Vector3(0.562, 0.013, 0.42),
	Vector3(0.574, 0.011, 0.48), Vector3(0.608, 0.010, 0.64),
	Vector3(0.640, 0.009, 0.80), Vector3(0.657, 0.010, 0.87),
	Vector3(0.663, 0.012, 0.90), Vector3(0.669, 0.012, 0.93),
	Vector3(0.671, 0.009, 0.95), Vector3(0.670, 0.005, 0.97),
	Vector3(0.666, 0.0018, 1.0),
]

var triangles: Array[Dictionary] = []
var positions := PackedVector3Array()
var normals := PackedVector3Array()
var uv := PackedVector2Array()
var binds := PackedInt32Array()
var weights := PackedFloat32Array()
var indices := PackedInt32Array()


func _initialize() -> void:
	var records: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var actor: Node = load(str(records[ACTOR].path)).instantiate()
	var body := actor.find_child("C10_MotionFittedAssembly", true, false) as MeshInstance3D
	for surface in [2, 3]:
		_collect(body.mesh.surface_get_arrays(surface))
	actor.free()
	for sign_x: float in [-1.0, 1.0]:
		if not _cut_sleeve(sign_x):
			push_error("Merrow's prepared sleeve or forearm did not supply its cutting surface.")
			quit(1)
			return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_BONES] = binds
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.resource_name = "Merrow's turned counting sleeves"
	mesh.surface_set_name(0, "Tobacco wool with bottle-green turnbacks")
	mesh.surface_set_material(0, _woven_cloth())
	var error := ResourceSaver.save(mesh, OUT, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if error != OK: push_error(error_string(error))
	quit(error)


func _collect(arrays: Array) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var skin: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var ix: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var slots := skin.size() / points.size()
	for i in range(0, ix.size(), 3):
		var corners := ix.slice(i, i + 3)
		var lo := points[corners[0]].min(points[corners[1]]).min(points[corners[2]])
		var hi := points[corners[0]].max(points[corners[1]]).max(points[corners[2]])
		if lo.y < 1.25 or (lo.x > -0.45 and hi.x < 0.45) or lo.x > 0.70 or hi.x < -0.70:
			continue
		var face: Array[Dictionary] = []
		for index in corners:
			var influence := {}
			for j in slots:
				var amount := skin[index * slots + j]
				if amount > 0.0: influence[bones[index * slots + j]] = amount
			face.append({"point":points[index], "skin":influence})
		triangles.append({"corners":face, "lo":lo.x, "hi":hi.x})


func _mix(a: Dictionary, b: Dictionary, fraction: float) -> Dictionary:
	var mixed := {}
	for bone: int in a: mixed[bone] = float(a[bone]) * (1.0 - fraction)
	for bone: int in b: mixed[bone] = float(mixed.get(bone, 0.0)) + float(b[bone]) * fraction
	return mixed


func _section(x: float) -> Dictionary:
	var edges: Array = []
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for tri in triangles:
		if x <= float(tri.lo) or x > float(tri.hi): continue
		var edge: Array = []
		for i in 3:
			var a: Dictionary = tri.corners[i]
			var b: Dictionary = tri.corners[(i + 1) % 3]
			if (a.point.x < x) == (b.point.x < x): continue
			var f := (x - float(a.point.x)) / (float(b.point.x) - float(a.point.x))
			var p: Vector3 = a.point.lerp(b.point, f)
			var yz := Vector2(p.y, p.z)
			low = low.min(yz)
			high = high.max(yz)
			edge.append({"p":yz, "skin":_mix(a.skin, b.skin, f)})
		if edge.size() == 2: edges.append(edge)
	return {"center":(low + high) * 0.5, "edges":edges}


func _radius(section: Dictionary, direction: Vector2) -> Dictionary:
	var farthest := -1.0
	var contact := {}
	for edge: Array in section.edges:
		var a: Vector2 = edge[0].p - section.center
		var segment: Vector2 = edge[1].p - edge[0].p
		var determinant := direction.cross(segment)
		if absf(determinant) < 0.0000001: continue
		var fraction := a.cross(direction) / determinant
		var radius := a.cross(segment) / determinant
		if fraction < -0.0001 or fraction > 1.0001 or radius <= farthest: continue
		farthest = radius
		contact = {"r":radius, "skin":_mix(edge[0].skin, edge[1].skin, clampf(fraction, 0.0, 1.0))}
	return contact


func _cut_sleeve(sign_x: float) -> bool:
	var start := positions.size()
	var top := _section(sign_x * 0.500)
	for row in CUT.size():
		var cut: Vector3 = CUT[row]
		var section := _section(sign_x * cut.x)
		for segment in DIVISIONS + 1:
			var u := float(segment) / DIVISIONS
			var angle := TAU * u
			var outward := Vector2(cos(angle), sin(angle))
			var point := _radius(section, outward)
			var shoulder := _radius(top, outward)
			if point.is_empty() or shoulder.is_empty(): return false
			# Let the fuller upper sleeve taper over the end of the original short
			# coat. At the forearm the turnback follows Merrow's own section.
			var bridge := float(shoulder.r) * (1.0 - smoothstep(0.500, 0.588, cut.x))
			var radius := maxf(point.r, bridge) + cut.y
			var ripple := sin(3.0 * angle + cut.z * 2.4) + 0.45 * cos(5.0 * angle - sign_x)
			radius += 0.0022 * ripple * sin(PI * cut.z)
			var yz: Vector2 = section.center + outward * radius
			var roll := 0.005 * sin(angle + sign_x * 0.4) * smoothstep(0.26, 0.48, cut.z)
			positions.append(Vector3(sign_x * (cut.x + roll), yz.x, yz.y))
			uv.append(Vector2(u, (cut.z + (0.0 if sign_x < 0.0 else 1.0)) * 0.5))
			_store_skin(point.skin)
	for row in CUT.size():
		for segment in DIVISIONS + 1:
			var i := start + row * (DIVISIONS + 1) + segment
			var lower := start + maxi(0, row - 1) * (DIVISIONS + 1) + segment
			var upper := start + mini(CUT.size() - 1, row + 1) * (DIVISIONS + 1) + segment
			var ring := start + row * (DIVISIONS + 1)
			var around := positions[ring + (segment + 1) % DIVISIONS] - positions[ring + posmod(segment - 1, DIVISIONS)]
			var normal := around.cross(positions[upper] - positions[lower]).normalized() * sign_x
			normals.append(normal)
			if row + 1 < CUT.size() and segment < DIVISIONS:
				var next := i + DIVISIONS + 1
				if sign_x < 0.0: indices.append_array(PackedInt32Array([i, i + 1, next, i + 1, next + 1, next]))
				else: indices.append_array(PackedInt32Array([i, next, i + 1, i + 1, next, next + 1]))
	return true


func _store_skin(influence: Dictionary) -> void:
	var sorted := influence.keys()
	sorted.sort_custom(func(a: int, b: int): return float(influence[a]) > float(influence[b]))
	var count := mini(4, sorted.size())
	var total := 0.0
	for i in count: total += float(influence[sorted[i]])
	for i in 4:
		binds.append(int(sorted[i]) if i < count else 0)
		weights.append(float(influence[sorted[i]]) / total if i < count else 0.0)


func _woven_cloth() -> StandardMaterial3D:
	var image := Image.create(384, 384, false, Image.FORMAT_RGB8)
	var noise := FastNoiseLite.new()
	noise.seed = 1007
	noise.frequency = 0.115
	for y in image.get_height():
		var first := y < image.get_height() / 2
		var v := fposmod((y + 0.5) / (image.get_height() * 0.5), 1.0)
		for x in image.get_width():
			var u := (x + 0.5) / image.get_width()
			var nap := noise.get_noise_2d(x, y)
			var cross_thread := sin(TAU * (u * 74.0 + v * 44.0))
			var facing := Color("#46594e").lerp(Color("#657262"), 0.20 + 0.10 * sin(TAU * (u + 0.08 * v)))
			var wool := Color("#78624a").lerp(facing, smoothstep(0.38, 0.405, v))
			# On the underside, the arm that leans on the board is polished
			# broadly. Only a small edge of the other cuff catches the table.
			var arc := (u - (0.38 if first else 0.49)) / (0.18 if first else 0.09)
			var length := (v - (0.74 if first else 0.84)) / (0.23 if first else 0.12)
			var wear := exp(-2.0 * (arc * arc + length * length)) * (0.67 if first else 0.34)
			wool = wool.lerp(Color("#88907b"), wear * (0.88 + 0.12 * nap))
			var welt := exp(-pow((v - 0.409) / 0.019, 2.0)) + 0.65 * exp(-pow((v - 0.894) / 0.012, 2.0))
			wool = wool.darkened(clampf(welt * 0.35, 0.0, 0.4))
			var stitches := exp(-pow((v - 0.466) / 0.007, 2.0)) * smoothstep(-0.4, 0.7, sin(TAU * u * 34.0))
			wool = wool.lerp(Color("#aaa086"), 0.75 * stitches)
			wool = wool.lerp(Color("#c8bda2"), 0.88 * smoothstep(0.948, 0.968, v))
			wool *= 1.0 + (0.055 - wear * 0.035) * nap + 0.015 * cross_thread
			wool.a = 1.0
			image.set_pixel(x, y, wool)
	image.generate_mipmaps()
	var texture := PortableCompressedTexture2D.new()
	texture.set_keep_compressed_buffer(true)
	texture.create_from_image(image, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	texture.resource_name = "Bottle-green fulled wool, worn at the counting table"
	var finish := StandardMaterial3D.new()
	finish.resource_name = "Merrow's wool cuffs and turned linen edges"
	finish.albedo_texture = texture
	finish.roughness = 0.91
	return finish
