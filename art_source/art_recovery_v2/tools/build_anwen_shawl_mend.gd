extends SceneTree
## Bake a tailored repair directly against the outer face of Anwen's prepared wool.
## Run with Godot --headless --path <game project> --script <this file>.

const CAST_INDEX := "res://data/prepared_actors.json"
const C01 := "anwen|res://assets_external/design_pack_v1/humans/C01_Anwen.glb"
const OUTFIT := ^"C01_Anwen_Rig/Skeleton3D/Anwen_Review_body"
const DESTINATION := "res://assets_external/characters_prepared/opening/anwen_shawl_mend.res"
const WOOL := Color("#525550")
const WORN_EDGE := Color("#62655b")
const THREAD := Color("#b3a793")
const DARK_THREAD := Color("#8c8877")

var cloth: Array
var candidates := PackedInt32Array()
var surface := SurfaceTool.new()
var vertex_count := 0
var bad_contact := false

func _initialize() -> void:
	var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CAST_INDEX))
	var scene := load(str(index[C01]["path"])) as PackedScene
	var anwen := scene.instantiate()
	var body := anwen.get_node(OUTFIT) as MeshInstance3D
	cloth = body.mesh.surface_get_arrays(0)
	_gather_cloth()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_patch()
	_sewing()
	if bad_contact:
		push_error("The C01 wool pattern no longer meets its shoulder repair.")
		anwen.free()
		quit(1)
		return
	var material := StandardMaterial3D.new()
	material.resource_name = "Worn ash wool and flax darning thread"
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.98
	surface.set_material(material)
	var mesh := surface.commit()
	mesh.resource_name = "Anwen's hand-mended shawl"
	var result := ResourceSaver.save(mesh, DESTINATION, ResourceSaver.FLAG_COMPRESS)
	anwen.free()
	if result != OK:
		push_error("Could not write %s: %s" % [DESTINATION, error_string(result)])
	else:
		print("Built ", DESTINATION)
	quit(result)

func _gather_cloth() -> void:
	var points: PackedVector3Array = cloth[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = cloth[Mesh.ARRAY_INDEX]
	# Body surface zero contains the actual wool. Only triangles covering the
	# wearer's left upper chest can touch this pattern, in its native bind pose.
	for i in range(0, indices.size(), 3):
		var a := points[indices[i]]
		var b := points[indices[i + 1]]
		var c := points[indices[i + 2]]
		if maxf(a.x, maxf(b.x, c.x)) < 0.045 or minf(a.x, minf(b.x, c.x)) > 0.155:
			continue
		if maxf(a.y, maxf(b.y, c.y)) < 1.35 or minf(a.y, minf(b.y, c.y)) > 1.43:
			continue
		if maxf(a.z, maxf(b.z, c.z)) > 0.055:
			candidates.append_array(indices.slice(i, i + 3))

func _pattern(u: float, v: float) -> Vector2:
	# A bias-cut scrap, with softly clipped corners and its original turned hem.
	var trim := 0.005 * pow(absf(v * 2.0 - 1.0), 4)
	return Vector2(0.055 + 0.080 * u + 0.009 * v + trim * (1.0 - 2.0 * u),
			1.365 + 0.039 * v + 0.012 * u + 0.0015 * sin(u * TAU))

func _patch() -> void:
	for row in 7:
		for col in 11:
			var u := float(col) / 10.0
			var v := float(row) / 6.0
			var hem := minf(minf(u, 1.0 - u) * 10.0, minf(v, 1.0 - v) * 6.0)
			var weave := sin(col * 4.6 + row * 0.8) * 0.045
			_vertex(_pattern(u, v), lerpf(0.0008, 0.0025, clampf(hem, 0, 1)),
					WORN_EDGE.lerp(WOOL, clampf(hem * 0.88 + weave, 0, 1)))
			if row > 0 and col > 0:
				_quad(vertex_count - 13, vertex_count - 12, vertex_count - 1, vertex_count - 2)

func _sewing() -> void:
	# Unequal, overcast stitches catch the turned edges. The shorter ladder of
	# darning thread reinforces the worn middle without drawing an emblem.
	for edge in [0.0, 1.0]:
		var inward := 1.0 if edge == 0.0 else -1.0
		for i in 8:
			var u := 0.06 + float(i) * 0.121
			_stitch(_pattern(u, edge - inward * 0.030),
					_pattern(u + 0.026, edge + inward * (0.12 + 0.018 * sin(i * 4.0))),
					THREAD.lerp(DARK_THREAD, 0.30 + 0.19 * sin(i * 2.4 + edge)))
	for i in 5:
		var u := 0.24 + float(i) * 0.106
		var lift := sin(i * 1.3) * 0.034
		_stitch(_pattern(u, 0.37 + lift), _pattern(u + 0.075, 0.65 + lift),
				DARK_THREAD.lerp(THREAD, 0.4 + 0.15 * sin(i * 2.1)))

func _stitch(start: Vector2, end: Vector2, color: Color) -> void:
	var across := (end - start).normalized().orthogonal()
	for section in 5:
		var t := float(section) / 4.0
		var arch := sin(t * PI)
		var width := 0.0004 + 0.00115 * arch
		for strand_side in [-1.0, 0.0, 1.0]:
			var point := start.lerp(end, t) + across * float(strand_side) * width
			var crown := (1.0 - absf(strand_side)) * 0.0008
			_vertex(point, 0.0028 + arch * (0.0011 + crown),
					color.darkened(absf(strand_side) * 0.14))
		if section > 0:
			var base := vertex_count - 6
			_quad(base, base + 1, base + 4, base + 3)
			_quad(base + 1, base + 2, base + 5, base + 4)

func _quad(a: int, b: int, c: int, d: int) -> void:
	for idx in [a, d, c, a, c, b]:
		surface.add_index(idx)

func _vertex(xy: Vector2, clearance: float, color: Color) -> void:
	var points: PackedVector3Array = cloth[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = cloth[Mesh.ARRAY_NORMAL]
	var joints: PackedInt32Array = cloth[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = cloth[Mesh.ARRAY_WEIGHTS]
	var depth := -INF
	var normal := Vector3.FORWARD
	var ids := PackedInt32Array()
	var factors := Vector3.ZERO
	for i in range(0, candidates.size(), 3):
		var a := points[candidates[i]]
		var b := points[candidates[i + 1]]
		var c := points[candidates[i + 2]]
		var ab := Vector2(b.x - a.x, b.y - a.y)
		var ac := Vector2(c.x - a.x, c.y - a.y)
		var det := ab.cross(ac)
		if absf(det) < 0.0000000001:
			continue
		var ap := xy - Vector2(a.x, a.y)
		var u := ap.cross(ac) / det
		var v := ab.cross(ap) / det
		var w := 1.0 - u - v
		if minf(w, minf(u, v)) < -0.00001:
			continue
		var z := w * a.z + u * b.z + v * c.z
		if z > depth:
			depth = z
			ids = candidates.slice(i, i + 3)
			factors = Vector3(w, u, v)
	if ids.is_empty():
		bad_contact = true
		return
	# Interpolate the source Skin's bind indices, including at triangle seams.
	var influence := {}
	var stride := weights.size() / points.size()
	normal = Vector3.ZERO
	for corner in 3:
		normal += normals[ids[corner]] * factors[corner]
		for j in stride:
			var k := ids[corner] * stride + j
			var weight := weights[k] * factors[corner]
			if weight > 0.0:
				influence[joints[k]] = float(influence.get(joints[k], 0.0)) + weight
	var strongest := influence.keys()
	strongest.sort_custom(func(a, b): return influence[a] > influence[b])
	var bone_ids := PackedInt32Array([0, 0, 0, 0])
	var bone_weights := PackedFloat32Array([0, 0, 0, 0])
	var total := 0.0
	for i in mini(4, strongest.size()):
		bone_ids[i] = strongest[i]
		bone_weights[i] = influence[strongest[i]]
		total += bone_weights[i]
	for i in 4:
		bone_weights[i] /= total
	normal = normal.normalized()
	if normal.z < 0.0:
		normal = -normal
	surface.set_color(color)
	surface.set_normal(normal)
	surface.set_bones(bone_ids)
	surface.set_weights(bone_weights)
	surface.add_vertex(Vector3(xy.x, xy.y, depth + clearance))
	vertex_count += 1
