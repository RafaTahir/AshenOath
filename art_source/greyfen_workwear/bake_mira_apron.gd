extends SceneTree
## Run with Godot --headless --path <game> --script <absolute path to this file>.
## Drafted in metres on the front of Mira's retained sage work apron.

const SOURCE := "res://assets_external/characters_prepared/opening/cd7669b118baf13b26544ba4.scn"
const OUTPUT := "res://assets/characters/mira_stillroom_apron.res"
const SAGE := Color("#9a9d7c")
const OLIVE := Color("#687053")
const SELVEDGE := Color("#56604a")
const RUSSET := Color("#926f55")
const FLAX := Color("#c4ba99")
const BARK := Color("#69513d")
const CELL := 0.04

var points: PackedVector3Array
var binds: PackedInt32Array
var influences: PackedFloat32Array
var lanes: int
var bins := {}
var tool := SurfaceTool.new()
var outside_pattern := false

func _initialize() -> void:
	var actor := (load(SOURCE) as PackedScene).instantiate()
	var body := actor.find_child("C03_MotionFittedAssembly", true, false) as MeshInstance3D
	var cloth := body.mesh.surface_get_arrays(1)
	points = cloth[Mesh.ARRAY_VERTEX]
	binds = cloth[Mesh.ARRAY_BONES]
	influences = cloth[Mesh.ARRAY_WEIGHTS]
	lanes = binds.size() / points.size()
	index_apron(cloth[Mesh.ARRAY_INDEX])

	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# The lower hem is folded double, with the original sage canvas visible between bands.
	band(Vector2(0, 0.388), 0.375, 0.029, -0.009, OLIVE, 0.0025)
	band(Vector2(0, 0.405), 0.375, 0.006, -0.009, RUSSET, 0.0032)
	running_stitches(Vector2(-0.18, 0.389), Vector2(0.18, 0.38), 16, 0.0022, FLAX, 0.004)
	# Loose hand and folded bottom corners make each pocket hang differently.
	pocket(Vector2(-0.085, 0.90), Vector2(0.146, 0.175), -0.006, OLIVE, true)
	pocket(Vector2(0.079, 0.913), Vector2(0.132, 0.147), 0.008, SAGE, false)
	band(Vector2(0, 1.366), 0.247, 0.021, 0.004, OLIVE, 0.0025)
	running_stitches(Vector2(-0.115, 1.364), Vector2(0.115, 1.368), 11, 0.002, FLAX, 0.0038)

	if outside_pattern:
		actor.free()
		quit(1)
		return
	var linen := StandardMaterial3D.new()
	linen.resource_name = "Washed sage, root bark and flax"
	linen.vertex_color_use_as_albedo = true
	linen.roughness = 0.98
	linen.cull_mode = BaseMaterial3D.CULL_DISABLED
	tool.set_material(linen)
	tool.index()
	tool.generate_normals()
	var mesh := tool.commit()
	mesh.resource_name = "Mira Fen – sorting pockets and folded apron hem"
	mesh.surface_set_name(0, "Worn sage linen")
	var result := ResourceSaver.save(mesh, OUTPUT, ResourceSaver.FLAG_COMPRESS)
	actor.free()
	quit(result)

func index_apron(indices: PackedInt32Array) -> void:
	for i in range(0, indices.size(), 3):
		var tri := Vector3i(indices[i], indices[i + 1], indices[i + 2])
		var a := points[tri.x]
		var b := points[tri.y]
		var c := points[tri.z]
		# Surface 1 contains both the front apron and the braid at the back of the head.
		if minf(a.z, minf(b.z, c.z)) < 0.115:
			continue
		var low := Vector2(a.x, a.y).min(Vector2(b.x, b.y)).min(Vector2(c.x, c.y))
		var high := Vector2(a.x, a.y).max(Vector2(b.x, b.y)).max(Vector2(c.x, c.y))
		for ix in range(floori(low.x / CELL), floori(high.x / CELL) + 1):
			for iy in range(floori(low.y / CELL), floori(high.y / CELL) + 1):
				var key := Vector2i(ix, iy)
				if not bins.has(key):
					bins[key] = []
				bins[key].append(tri)

func fitted(p: Vector2, lift: float, tone: Color) -> Array:
	var depth := -INF
	var triangle := Vector3i.ZERO
	var blend := Vector3.ZERO
	var bin_id := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
	for face: Vector3i in bins.get(bin_id, []):
		var a := points[face.x]
		var b := points[face.y]
		var c := points[face.z]
		var ab := Vector2(b.x - a.x, b.y - a.y)
		var ac := Vector2(c.x - a.x, c.y - a.y)
		var ap := p - Vector2(a.x, a.y)
		var area := ab.cross(ac)
		if absf(area) < 0.00000001:
			continue
		var v := ap.cross(ac) / area
		var w := ab.cross(ap) / area
		var u := 1.0 - v - w
		var z := u * a.z + v * b.z + w * c.z
		if minf(u, minf(v, w)) >= -0.00002 and z > depth:
			depth = z
			blend = Vector3(u, v, w)
			triangle = face
	if not is_finite(depth):
		if not outside_pattern:
			printerr("Apron pattern falls outside the prepared cloth at ", p)
		outside_pattern = true
		return [Vector3.ZERO, PackedInt32Array([0, 0, 0, 0]), PackedFloat32Array([1, 0, 0, 0]), tone]
	var mixture := {}
	for corner in 3:
		var start := triangle[corner] * lanes
		for lane in lanes:
			var amount := blend[corner] * influences[start + lane]
			if amount <= 0.00001:
				continue
			var bone := binds[start + lane]
			mixture[bone] = float(mixture.get(bone, 0.0)) + amount
	var order := mixture.keys()
	order.sort_custom(func(a: int, b: int) -> bool: return mixture[a] > mixture[b])
	var bones := PackedInt32Array([0, 0, 0, 0])
	var weights := PackedFloat32Array([0, 0, 0, 0])
	var total := 0.0
	for i in mini(order.size(), 4):
		bones[i] = order[i]
		weights[i] = mixture[order[i]]
		total += weights[i]
	for i in 4:
		weights[i] /= total
	return [Vector3(p.x, p.y, depth + lift), bones, weights, tone.srgb_to_linear()]

func sheet(cols: int, rows: int, sample: Callable) -> void:
	var verts := []
	for row in rows + 1:
		for col in cols + 1:
			verts.append(sample.call(float(col) / cols, float(row) / rows))
	for row in rows:
		for col in cols:
			var a := row * (cols + 1) + col
			for n: int in [a, a + cols + 1, a + 1, a + 1, a + cols + 1, a + cols + 2]:
				var v: Array = verts[n]
				tool.set_bones(v[1])
				tool.set_weights(v[2])
				tool.set_color(v[3])
				tool.add_vertex(v[0])

func band(center: Vector2, width: float, height: float, skew: float, tone: Color, lift: float) -> void:
	sheet(18, 3, func(u: float, v: float) -> Array:
		var p := center + Vector2((u - 0.5) * width, (v - 0.5) * height + (u - 0.5) * skew)
		return fitted(p, lift + sin(PI * v) * 0.0014, tone.darkened(0.12 * (1.0 - v))))

func stroke(start: Vector2, end: Vector2, width: float, tone: Color, lift: float) -> void:
	var across := (end - start).normalized().orthogonal() * width
	sheet(maxi(1, ceili(start.distance_to(end) / 0.014)), 2, func(u: float, v: float) -> Array:
		var p := start.lerp(end, u) + across * (v - 0.5)
		return fitted(p, lift + sin(PI * v) * 0.0008, tone))

func running_stitches(start: Vector2, end: Vector2, count: int, width: float, tone: Color, lift: float) -> void:
	for i in count:
		var a := (float(i) + 0.12) / count
		var b := (float(i) + 0.64 + 0.08 * sin(i * 3.3)) / count
		stroke(start.lerp(end, a), start.lerp(end, b), width, tone, lift)

func pocket(center: Vector2, size: Vector2, skew: float, tone: Color, has_root: bool) -> void:
	sheet(12, 9, func(u: float, v: float) -> Array:
		var cuff := 1.0 - smoothstep(0.0, 0.20, v)
		var x := (u - 0.5) * size.x * (1.0 - 0.20 * cuff)
		var y := (v - 0.5) * size.y + (u - 0.5) * skew + 0.013 * absf(2.0 * u - 1.0) * cuff
		var fullness := sin(PI * u) * sin(PI * v * 0.78)
		var crease := exp(-pow((u - 0.32 - v * 0.10) / 0.08, 2))
		var color := tone.darkened(0.09 * crease + 0.17 * cuff).lightened(0.10 * fullness)
		return fitted(center + Vector2(x, y), 0.004 + 0.012 * fullness - 0.002 * crease, color))
	var top := center + Vector2(0, size.y * 0.5)
	band(top, size.x, 0.017, skew, SELVEDGE if has_root else RUSSET, 0.017)
	running_stitches(top - Vector2(size.x * 0.44, skew * 0.44), top + Vector2(size.x * 0.44, skew * 0.44), 7, 0.0022, FLAX, 0.020)
	# The two tactile marks can be told apart even when the cloth is the same colour.
	var mark := center + Vector2(0.003, 0.012)
	if has_root:
		stroke(mark + Vector2(-0.012, -0.026), mark + Vector2(0.012, 0.026), 0.004, FLAX, 0.017)
		stroke(mark + Vector2(-0.004, -0.009), mark + Vector2(-0.022, 0.000), 0.004, FLAX, 0.017)
		stroke(mark + Vector2(0.002, 0.003), mark + Vector2(0.020, 0.012), 0.004, FLAX, 0.017)
	else:
		for i in 2:
			var offset := Vector2(0, float(i) * 0.014)
			stroke(mark + offset + Vector2(-0.020, -0.004), mark + offset + Vector2(0.018, 0.002), 0.005, BARK, 0.017)
