extends SceneTree

## Clip a salt-and-pepper groom against Tor's existing animated chin and cheeks.
## The undercoat, bare scalp, brow tile and expression rig remain the native C04.
const INDEX := "res://data/prepared_actors.json"
const TOR := "blacksmith_tor|res://assets_external/design_pack_v1/humans/C04_Blacksmith_Tor.glb"
const OUT := "res://assets/characters/tor_silver_beard.res"
const CENTER_Z := -0.019
const END_ANGLE := 1.37
const BIN := 0.006
const COLUMNS := 108
const ROWS := 17

class Patch:
	var indices: Vector3i
	var a: Vector3
	var ab: Vector3
	var ac: Vector3
	var surface: int

class Contact:
	var point: Vector3
	var normal: Vector3
	var joints: PackedInt32Array
	var weights: PackedFloat32Array

var source: Array[Array] = []
var levels := {}
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colours := PackedColorArray()
var joints := PackedInt32Array()
var weights := PackedFloat32Array()
var triangles := PackedInt32Array()
var rng := RandomNumberGenerator.new()

func _initialize() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(INDEX))
	var actor: Node = load(str(catalog[TOR].path)).instantiate()
	var body := actor.find_child("C04_MotionFittedAssembly", true, false) as MeshInstance3D
	source = [body.mesh.surface_get_arrays(0), body.mesh.surface_get_arrays(1)]
	_index_face()
	actor.free()
	rng.seed = 411503
	for col in COLUMNS:
		for row in ROWS:
			_cut_lock(col, row)
	if vertices.is_empty():
		push_error("No clipped locks could be cut against C04's lower face.")
		quit(1)
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_BONES] = joints
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = triangles
	var hair := StandardMaterial3D.new()
	hair.resource_name = "Tor — charcoal roots and oxidised silver tips"
	hair.vertex_color_use_as_albedo = true
	hair.vertex_color_is_srgb = true
	hair.roughness = 0.88
	hair.metallic_specular = 0.25
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, hair)
	mesh.resource_name = "Tor — cropped silver-black beard"
	var result := ResourceSaver.save(mesh, OUT, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if result != OK:
		push_error(error_string(result))
	quit(result)


func _index_face() -> void:
	for surface in source.size():
		var arrays := source[surface]
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		for i in range(0, indices.size(), 3):
			var ix := Vector3i(indices[i], indices[i + 1], indices[i + 2])
			var a := points[ix.x]
			var b := points[ix.y]
			var c := points[ix.z]
			var low := minf(a.y, minf(b.y, c.y))
			var high := maxf(a.y, maxf(b.y, c.y))
			if low > 1.681 or high < 1.573:
				continue
			# The clothing atlas puts the fitted beard and brows on the same tile.
			# At the lower face only the existing solidified beard uses that tile.
			if surface == 1 and (uv[ix.x].x < 0.25 or uv[ix.x].x > 0.5 or uv[ix.x].y > 0.5):
				continue
			var patch := Patch.new()
			patch.indices = ix
			patch.a = a
			patch.ab = b - a
			patch.ac = c - a
			patch.surface = surface
			for band in range(floori(low / BIN), floori(high / BIN) + 1):
				if not levels.has(band):
					levels[band] = []
				levels[band].append(patch)


func _contact(angle: float, y: float) -> Contact:
	var radial := Vector3(sin(angle), 0, cos(angle))
	var side := Vector3(cos(angle), 0, -sin(angle))
	var axis := Vector3(0, y, CENTER_Z)
	var farthest := 0.043
	var nearest: Patch
	var blend := Vector3.ZERO
	for patch: Patch in levels.get(floori(y / BIN), []):
		var x := side.dot(axis - patch.a)
		var dy := y - patch.a.y
		var ab := side.dot(patch.ab)
		var ac := side.dot(patch.ac)
		var area := ab * patch.ac.y - ac * patch.ab.y
		if absf(area) < 1.0e-10:
			continue
		var u := (x * patch.ac.y - dy * ac) / area
		var v := (ab * dy - x * patch.ab.y) / area
		if u < 0 or v < 0 or u + v > 1:
			continue
		var distance := radial.dot(patch.a + u * patch.ab + v * patch.ac - axis)
		if distance > farthest:
			nearest = patch
			farthest = distance
			blend = Vector3(1 - u - v, u, v)
	if nearest == null:
		return null
	var hit := Contact.new()
	hit.point = axis + radial * farthest
	var arrays := source[nearest.surface]
	var vn: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var bi: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var bw: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var stride := bi.size() / vn.size()
	var influences := {}
	for j in 3:
		var idx := nearest.indices[j]
		hit.normal += blend[j] * vn[idx]
		for k in stride:
			var slot := idx * stride + k
			var amount := blend[j] * bw[slot]
			if amount > 0.00001:
				influences[bi[slot]] = float(influences.get(bi[slot], 0)) + amount
	hit.normal = hit.normal.normalized()
	if radial.dot(hit.normal) < 0:
		hit.normal = -hit.normal
	var keys := influences.keys()
	keys.sort_custom(func(a, b): return influences[a] > influences[b])
	var total := 0.0
	for i in 4:
		hit.joints.append(int(keys[i]) if i < keys.size() else 0)
		var weight := float(influences[keys[i]]) if i < keys.size() else 0.0
		hit.weights.append(weight)
		total += weight
	if total <= 0.0:
		return null
	for i in 4:
		hit.weights[i] /= total
	return hit


func _cut_lock(col: int, row: int) -> void:
	var angle := lerpf(-END_ANGLE, END_ANGLE, (col + rng.randf_range(0.08, 0.92)) / COLUMNS)
	var side := absf(angle)
	var lower := 1.580 + 0.019 * smoothstep(0.28, 1.10, side) + 0.024 * smoothstep(1.03, 1.46, side)
	var upper := 1.615 + 0.035 * smoothstep(0.29, 0.91, side) + 0.027 * smoothstep(0.92, 1.43, side)
	var level := (row + rng.randf_range(0.08, 0.92)) / ROWS
	var y := lerpf(lower, upper, level)
	# Both lip corners and the central speech opening stay clear as the jaw moves.
	var edge := minf(level * 1.5, 1.0 - level)
	if rng.randf() > lerpf(0.52, 1.0, smoothstep(0.0, 0.14, edge)):
		return
	var drop := rng.randf_range(0.0033, 0.0059)
	var sweep := signf(angle) * lerpf(-0.019, 0.004, smoothstep(0.78, 1.32, side)) + rng.randf_range(-0.007, 0.007)
	var root := _contact(angle, y)
	var middle := _contact(angle + sweep * 0.43, y - drop * 0.44)
	var tip := _contact(angle + sweep, y - drop)
	if root == null or middle == null or tip == null:
		return
	# A tuft cannot bridge a deep fold in the existing surface.
	if root.point.distance_to(middle.point) > 0.007 or middle.point.distance_to(tip.point) > 0.007:
		return
	var direction := (tip.point - root.point).normalized()
	var width_axis := direction.cross(middle.normal).normalized()
	if width_axis.length_squared() < 0.5:
		return
	var width := rng.randf_range(0.00053, 0.00120)
	var band := exp(-pow((side - 0.91) / 0.30, 2)) * (0.46 + 0.54 * (1 - level))
	var chin := exp(-pow((angle + 0.10) / 0.29, 2)) * (1 - smoothstep(0.16, 0.79, level))
	var silver_share := 0.13 + 0.64 * band + 0.34 * chin + 0.042 * sin(angle * 14 + level * 6)
	var silver := rng.randf() < silver_share
	var pigment := Color("#c1beb0").lerp(Color("#86857e"), rng.randf()) if silver else Color("#222223").lerp(Color("#4c4742"), rng.randf())
	_lock(root, middle, tip, width_axis, width, 0.0, pigment)
	# Occasional paired strokes break the even spacing of the clipped growth.
	if rng.randf() < 0.29:
		_lock(root, middle, tip, width_axis, width * 0.54, width * 1.28, pigment.darkened(rng.randf_range(0.08, 0.26)))


func _lock(root: Contact, middle: Contact, tip: Contact, side: Vector3, width: float, shift: float, pigment: Color) -> void:
	var first := vertices.size()
	var dark := pigment.darkened(0.32)
	_vertex(root, side * (shift - width * 0.48), 0.00031, dark, -side * 0.15)
	_vertex(root, side * (shift + width * 0.48), 0.00031, dark, side * 0.15)
	_vertex(middle, side * (shift - width * 0.65), 0.00063, pigment.darkened(0.12), -side * 0.30)
	_vertex(middle, side * shift, 0.00110, pigment, Vector3.ZERO)
	_vertex(middle, side * (shift + width * 0.65), 0.00064, pigment.darkened(0.08), side * 0.30)
	_vertex(tip, side * (shift * 0.58), 0.00053, pigment, Vector3.ZERO)
	for face: Vector3i in [Vector3i(0, 1, 3), Vector3i(0, 3, 2), Vector3i(1, 4, 3), Vector3i(2, 3, 5), Vector3i(3, 4, 5)]:
		var a := first + face.x
		var b := first + face.y
		var c := first + face.z
		if (vertices[b] - vertices[a]).cross(vertices[c] - vertices[a]).dot(middle.normal) > 0:
			triangles.append_array(PackedInt32Array([a, c, b]))
		else:
			triangles.append_array(PackedInt32Array([a, b, c]))


func _vertex(where: Contact, offset: Vector3, height: float, colour: Color, tilt: Vector3) -> void:
	vertices.append(where.point + offset + where.normal * height)
	normals.append((where.normal + tilt).normalized())
	colours.append(colour)
	joints.append_array(where.joints)
	weights.append_array(where.weights)
