extends SceneTree
## Sculpt close-cropped silver coils on Vale's existing cap. One opaque
## surface shares her Head bind, with lighter index sets for distant shots.

const SOURCE := "res://assets_external/characters_prepared/characters/ae95719dd448b9118c0d59d7.scn"
const OUTPUT := "res://assets/characters/vale_silver_coils.res"
const STEPS := 10
var rng := RandomNumberGenerator.new()
var centers := PackedVector3Array()
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var bones := PackedInt32Array()
var weights := PackedFloat32Array()
var detailed := PackedInt32Array()
var middle := PackedInt32Array()
var distant := PackedInt32Array()

func _initialize() -> void:
	rng.seed = 920531
	var actor := (load(SOURCE) as PackedScene).instantiate()
	var body := actor.find_child("C09_MotionFittedAssembly", true, false) as MeshInstance3D
	var head_bind := -1
	var rig := body.get_node(body.skeleton) as Skeleton3D
	for bind in body.skin.get_bind_count():
		var name := str(body.skin.get_bind_name(bind))
		if name == "" and body.skin.get_bind_bone(bind) >= 0:
			name = str(rig.get_bone_name(body.skin.get_bind_bone(bind)))
		if name == "Head":
			head_bind = bind
			break
	if head_bind == -1:
		actor.free()
		quit(1)
		return
	seed_cap(body.mesh.surface_get_arrays(1), head_bind)
	if centers.is_empty():
		printerr("Vale's scalp surface is missing from its prepared clothing atlas")
		actor.free()
		quit(1)
		return
	var surface := []
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX] = vertices
	surface[Mesh.ARRAY_NORMAL] = normals
	surface[Mesh.ARRAY_COLOR] = colors
	surface[Mesh.ARRAY_BONES] = bones
	surface[Mesh.ARRAY_WEIGHTS] = weights
	surface[Mesh.ARRAY_INDEX] = detailed
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface, [], {0.003: middle, 0.011: distant})
	var silver := StandardMaterial3D.new()
	silver.resource_name = "Vale's silver coils"
	silver.vertex_color_use_as_albedo = true
	silver.roughness = 0.88
	mesh.surface_set_material(0, silver)
	mesh.resource_name = "Vale – close coiled silver crop"
	var result := ResourceSaver.save(mesh, OUTPUT, ResourceSaver.FLAG_COMPRESS)
	actor.free()
	quit(result)

func seed_cap(arrays: Array, head_bind: int) -> void:
	var pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var joints: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var source_normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var source_indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var stride := joints.size() / pos.size()
	var triangles: Array[Vector3i] = []
	var cumulative := PackedFloat64Array()
	var area := 0.0
	var center := Vector3(0, 1.684, -0.021)
	for i in range(0, source_indices.size(), 3):
		var tri := Vector3i(source_indices[i], source_indices[i + 1], source_indices[i + 2])
		# The brows and clothes share this material. Only the retained scalp tile follows Head directly.
		if joints[tri.x * stride] != head_bind or joints[tri.y * stride] != head_bind or joints[tri.z * stride] != head_bind:
			continue
		if minf(uv[tri.x].x, minf(uv[tri.y].x, uv[tri.z].x)) < 0.25 or maxf(uv[tri.x].x, maxf(uv[tri.y].x, uv[tri.z].x)) > 0.5:
			continue
		var a := pos[tri.x]
		var b := pos[tri.y]
		var c := pos[tri.z]
		if (a + b + c - center * 3).dot(source_normals[tri.x] + source_normals[tri.y] + source_normals[tri.z]) < 0.0:
			continue
		area += (b - a).cross(c - a).length() * 0.5
		triangles.append(tri)
		cumulative.append(area)
	if triangles.is_empty():
		return
	for attempt in 4200:
		if centers.size() >= 210:
			break
		var tri := triangles[mini(cumulative.bsearch(rng.randf() * area), triangles.size() - 1)]
		var s := sqrt(rng.randf())
		var t := rng.randf()
		var w := Vector3(1 - s, s * (1 - t), s * t)
		var p := pos[tri.x] * w.x + pos[tri.y] * w.y + pos[tri.z] * w.z
		var n := (source_normals[tri.x] * w.x + source_normals[tri.y] * w.y + source_normals[tri.z] * w.z).normalized()
		var gap := rng.randf_range(0.009, 0.014)
		var crowded := false
		for old in centers:
			if old.distance_squared_to(p) < gap * gap:
				crowded = true
				break
		if crowded: continue
		centers.append(p)
		sculpt_lock(p, n, head_bind)

func sculpt_lock(root: Vector3, normal: Vector3, head_bind: int) -> void:
	var across := normal.cross(Vector3.FORWARD)
	if across.length_squared() < 0.04:
		across = normal.cross(Vector3.UP)
	across = across.normalized()
	var along := normal.cross(across)
	var phase := atan2(root.x, root.z + 0.022) + rng.randf_range(-1.15, 1.15)
	var span := rng.randf_range(3.6, 6.55)
	var width := rng.randf_range(0.0016, 0.0028)
	var radius := rng.randf_range(0.0038, 0.0068)
	var temple := smoothstep(0.045, 0.088, absf(root.x))
	var gray := rng.randf_range(0.10, 0.72) + 0.19 * temple
	var tone := Color("#82847c").lerp(Color("#bcbab0"), gray)
	var start := vertices.size()
	for step in STEPS + 1:
		var t := float(step) / STEPS
		var arc := phase + t * span
		var envelope := sin(PI * t)
		var rad := radius * (0.58 + 0.48 * t)
		var path := across * (cos(arc) * rad) + along * (sin(arc) * rad * 0.78 + t * radius * 0.43)
		var tangent := (-across * sin(arc) + along * (0.78 * cos(arc) + 0.09)).normalized()
		var side := normal.cross(tangent).normalized()
		for j in 3:
			var edge := float(j - 1)
			var crown := 1.0 - absf(edge)
			vertices.append(root + path + side * (edge * width * (0.15 + 0.85 * envelope))
					+ normal * (0.0006 + envelope * (0.0014 + crown * 0.0013)))
			normals.append((normal + side * edge * 0.75).normalized())
			colors.append(tone.darkened(0.11 * (1.0 - envelope) + 0.06 * absf(edge)).srgb_to_linear())
			bones.append_array(PackedInt32Array([head_bind, 0, 0, 0]))
			weights.append_array(PackedFloat32Array([1, 0, 0, 0]))
	append_strip(detailed, start, 1)
	append_strip(middle, start, 2)
	if centers.size() % 2 == 0:
		append_strip(distant, start, 5)

func append_strip(indices: PackedInt32Array, start: int, stride: int) -> void:
	for step in range(0, STEPS, stride):
		for col in 2:
			var a := start + step * 3 + col
			var b := a + stride * 3
			indices.append_array(PackedInt32Array([a, a + 1, b, a + 1, b + 1, b]))
