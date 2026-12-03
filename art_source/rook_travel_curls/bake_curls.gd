extends SceneTree

## Short, close curls on the same hairline as Rook's retained head. Pressure
## from his travel cap lays the left side flat; the right has room to spring.
const ACTOR := "rook|res://assets_external/design_pack_v1/humans/C02_Rook.glb"
const TARGET := "res://assets/characters/rook_travel_curls.res"
const SAMPLES := 232
const SIDES := 4

var rng := RandomNumberGenerator.new()
var shell := PackedVector3Array()
var shell_normals := PackedVector3Array()
var triangles := PackedInt32Array()
var cumulative := PackedFloat64Array()
var roots := PackedVector3Array()
var position := PackedVector3Array()
var normal := PackedVector3Array()
var tone := PackedColorArray()
var bones := PackedInt32Array()
var weights := PackedFloat32Array()
var indices := PackedInt32Array()
var distant := PackedInt32Array()

func _initialize() -> void:
	rng.seed = 492001
	var actors: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var actor: Node = load(str(actors[ACTOR].path)).instantiate()
	var body := actor.find_child("C02_MotionFittedAssembly", true, false) as MeshInstance3D
	var mesh := body.mesh as ArrayMesh
	var slot := mesh.surface_find_by_name("Rook_C02_AuthoredClothesAtlas")
	var head := -1
	for i in body.skin.get_bind_count():
		if body.skin.get_bind_name(i) == &"Head": head = i
	if slot < 0 or head < 0:
		push_error("The C02 groom and Head binding are required to cut Rook's curls.")
		actor.free()
		quit(1)
		return
	var source := mesh.surface_get_arrays(slot)
	actor.free()
	_find_hair(source)
	if cumulative.is_empty():
		push_error("Missing crown on Rook's existing hair surface.")
		quit(1)
		return
	for attempt in SAMPLES * 16:
		if roots.size() >= SAMPLES: break
		var tri := cumulative.bsearch(rng.randf() * cumulative[-1])
		var a := triangles[tri * 3]
		var b := triangles[tri * 3 + 1]
		var c := triangles[tri * 3 + 2]
		var u := sqrt(rng.randf())
		var v := rng.randf()
		var bary := Vector3(1.0 - u, u * (1.0 - v), u * v)
		var center := shell[a] * bary.x + shell[b] * bary.y + shell[c] * bary.z
		if not _spaced(center): continue
		var outward := (shell_normals[a] * bary.x + shell_normals[b] * bary.y + shell_normals[c] * bary.z).normalized()
		roots.append(center)
		_cut(center, outward, head)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = position
	arrays[Mesh.ARRAY_NORMAL] = normal
	arrays[Mesh.ARRAY_COLOR] = tone
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = indices
	var curls := ArrayMesh.new()
	curls.resource_name = "Rook's cap-flattened curls"
	curls.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {0.009: distant})
	var wool_black := StandardMaterial3D.new()
	wool_black.resource_name = "Soft black curls with warm tips"
	wool_black.vertex_color_use_as_albedo = true
	wool_black.vertex_color_is_srgb = true
	wool_black.roughness = .87
	wool_black.metallic_specular = .23
	curls.surface_set_material(0, wool_black)
	var error := ResourceSaver.save(curls, TARGET, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Baked ", roots.size(), " locks along Rook’s own hairline: ", error_string(error))
	quit(error)

func _find_hair(source: Array) -> void:
	shell = source[Mesh.ARRAY_VERTEX]
	shell_normals = source[Mesh.ARRAY_NORMAL]
	var original: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	# The crown and the two brows share a material. Flood only the crown,
	# welding UV seams for adjacency without changing the source resource.
	var high := 0
	var linked := {}
	for i in range(0, original.size(), 3):
		var face := [original[i], original[i + 1], original[i + 2]]
		for index: int in face:
			if shell[index].y > shell[high].y: high = index
			if shell[index].y < 1.63: continue
			var key := shell[index].snappedf(.00004)
			if not linked.has(key): linked[key] = []
			linked[key].append(i)
	var visited := {}
	var fringe: Array = linked.get(shell[high].snappedf(.00004), []).duplicate()
	var total_area := 0.
	while not fringe.is_empty():
		var i: int = fringe.pop_back()
		if visited.has(i): continue
		visited[i] = true
		var a := original[i]
		var b := original[i + 1]
		var c := original[i + 2]
		var area := (shell[b] - shell[a]).cross(shell[c] - shell[a]).length() * .5
		if area > .00000001:
			total_area += area
			cumulative.append(total_area)
			triangles.append_array(PackedInt32Array([a, b, c]))
		for index: int in [a, b, c]:
			var key := shell[index].snappedf(.00004)
			if linked.has(key):
				fringe.append_array(linked[key])
				linked.erase(key)

func _spaced(point: Vector3) -> bool:
	for other: Vector3 in roots:
		if point.distance_squared_to(other) < .0063 * .0063: return false
	return true

func _cut(root_point: Vector3, outward: Vector3, head: int) -> void:
	var down := Vector3.DOWN.slide(outward).normalized()
	if down.length_squared() < .1: down = Vector3.BACK.slide(outward).normalized()
	var side := down.cross(outward).normalized()
	var pressure := smoothstep(-.012, .070, root_point.x) * smoothstep(1.66, 1.73, root_point.y)
	var flatten := lerpf(1., .28, pressure)
	var radius := rng.randf_range(.0032, .0057)
	var thickness := rng.randf_range(.0010, .00175)
	var phase := rng.randf_range(-PI, PI)
	var twist := rng.randf_range(.7, 1.16) * TAU
	var sweep := down.rotated(outward, rng.randf_range(-.65, .65))
	var pigment := Color("#25211e").lerp(Color("#42372e"), rng.randf_range(0., .68))
	var rows := 10
	var start := position.size()
	var centers := PackedVector3Array()
	for row in rows:
		var t := float(row) / (rows - 1)
		var wave := phase + twist * t
		var lift := sin(PI * t) * (.0055 + radius * .6) * flatten - .00045
		var curl := side * cos(wave) * radius + down * sin(wave) * radius * flatten
		centers.append(root_point + curl + sweep * (t - .5) * radius * (1.45 + pressure) + outward * lift)
	for row in rows:
		var t := float(row) / (rows - 1)
		var along := (centers[mini(rows - 1, row + 1)] - centers[maxi(0, row - 1)]).normalized()
		var cross_section := along.cross(outward).normalized()
		var top := cross_section.cross(along).normalized()
		var width := thickness * (.27 + .73 * pow(maxf(0., sin(PI * t)), .43))
		for i in SIDES:
			var angle := TAU * i / SIDES
			var n := cross_section * cos(angle) + top * sin(angle)
			position.append(centers[row] + n * width)
			normal.append(n)
			tone.append(pigment.lightened(.045 * t).darkened(.20 * (1. - t)))
			bones.append_array(PackedInt32Array([head, 0, 0, 0]))
			weights.append_array(PackedFloat32Array([1., 0., 0., 0.]))
	for row in rows - 1:
		_link(indices, start + row * SIDES, start + (row + 1) * SIDES)
	for row in range(0, rows - 1, 3):
		_link(distant, start + row * SIDES, start + (row + 3) * SIDES)

func _link(buffer: PackedInt32Array, here: int, next: int) -> void:
	for i in SIDES:
		var j := (i + 1) % SIDES
		buffer.append_array(PackedInt32Array([here + i, here + j, next + i, here + j, next + j, next + i]))
