extends SceneTree
## C06's coarse hair has been smoothed with water. Several locks have fallen
## forward again. The original groom remains visible at the roots and temples.

const ACTOR := "farmer_toma|res://assets_external/design_pack_v1/humans/C06_Farmer_Toma.glb"
const OUTPUT := "res://assets/characters/toma_field_forelock.res"
const ROWS := 13
const WIDTH := [-1.0, -.63, -.26, -.06, .22, .58, 1.0, .02]
const HEIGHT := [-.27, .50, .76, .54, 1.0, .55, -.27, -.73]
# Cross-scalp position at root and tip (m), pitch from the crown at each end
# (degrees), half-width and lift (mm), and sideways drift in the middle (mm).
# The part is just off-centre. A heavy pair breaks away towards the left brow.
const LOCKS := [
	[-.036,-.066, 7,57, 9.8,3.8, -4.0], [-.035,-.057,18,62, 8.4,4.0, -2.0],
	[-.026,-.047, 5,64,10.6,5.0, -5.0], [-.020,-.040,24,68, 7.9,4.2, -4.4],
	[-.013,-.029,10,72,10.4,6.2, -5.0], [-.008,-.018,28,68, 8.0,5.2, -4.6],
	[ .003,-.006,12,60, 9.7,4.4, -2.4], [ .013, .009,21,58, 8.6,3.8, -1.3],
	[ .021, .026, 4,54,10.0,4.2,  2.2], [ .027, .039,17,58, 8.8,4.8,  3.8],
	[ .034, .052, 8,61,10.2,4.6,  4.0], [ .044, .064,22,54, 8.1,3.8,  3.1],
	[-.020,-.035,43,70, 4.0,2.9, -2.3], [-.015,-.023,47,71, 3.5,2.5, -1.3],
	[ .021, .032,35,59, 3.9,2.6,  1.9]
]

var support: Array[PackedVector3Array] = []
var head := -1
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colours := PackedColorArray()
var bones := PackedInt32Array()
var weights := PackedFloat32Array()
var near_indices := PackedInt32Array()
var far_indices := PackedInt32Array()

func _initialize() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var actor: Node = load(str(catalog[ACTOR].path)).instantiate()
	var body := actor.find_child("C06_MotionFittedAssembly", true, false) as MeshInstance3D
	for i in body.skin.get_bind_count():
		if body.skin.get_bind_name(i) == &"Head":
			head = i
	# The unfitted forehead and fitted hair cap together define the contact
	# along the whole stroke, including where its tip leaves the old hairline.
	_add_support(body.mesh.surface_get_arrays(0))
	_add_support(body.mesh.surface_get_arrays(1))
	actor.free()
	if head < 0 or support.is_empty():
		push_error("Farmer Toma's head bind and scalp are needed to fit his forelock.")
		quit(1)
		return
	for i in LOCKS.size():
		if not _lock(LOCKS[i], i):
			push_error("Toma's forelock missed its native scalp contact on lock %d." % i)
			quit(1)
			return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = near_indices
	var material := StandardMaterial3D.new()
	material.resource_name = "Toma's coarse, water-combed field brown"
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = .82
	material.metallic_specular = .24
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {.023: far_indices})
	mesh.surface_set_material(0, material)
	mesh.surface_set_name(0, "ForwardCombedForelock")
	mesh.resource_name = "Toma's loose forelock"
	var error := ResourceSaver.save(mesh, OUTPUT, ResourceSaver.FLAG_COMPRESS)
	if error == OK:
		print("Built ", OUTPUT)
	else:
		push_error(error_string(error))
	quit(error)

func _add_support(arrays: Array) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in range(0, indices.size(), 3):
		var a := points[indices[i]]
		var b := points[indices[i + 1]]
		var c := points[indices[i + 2]]
		var high := a.max(b).max(c)
		if high.y > 1.739 and high.z > -.041:
			support.append(PackedVector3Array([a,b,c]))

func _surface(x: float, pitch: float) -> Vector3:
	var origin := Vector3(x, 1.704, -.018)
	var ray := Vector3(0, cos(pitch), sin(pitch))
	var farthest := 0.0
	for tri in support:
		var hit: Variant = Geometry3D.ray_intersects_triangle(origin, ray, tri[0], tri[1], tri[2])
		if hit != null:
			farthest = maxf(farthest, (Vector3(hit) - origin).dot(ray))
	return origin + ray * farthest if farthest > 0.0 else Vector3.INF

func _lock(spec: Array, id: int) -> bool:
	var first := vertices.size()
	var tone := Color("#503622").lerp(Color("#67472f"), .28 + .32 * sin(1.9 * id))
	var centres := PackedVector3Array()
	for j in ROWS:
		var t := float(j) / (ROWS - 1)
		var pitch := deg_to_rad(lerpf(spec[2], spec[3], t))
		var x := lerpf(spec[0], spec[1], t) + .001 * float(spec[6]) * sin(PI * t)
		centres.append(_surface(x, pitch))
		if not centres[j].is_finite(): return false
	for j in ROWS:
		var t := float(j) / (ROWS - 1)
		var pitch := deg_to_rad(lerpf(spec[2], spec[3], t))
		var centre := centres[j]
		var along := (centres[mini(ROWS - 1,j+1)] - centres[maxi(0,j-1)]).normalized()
		var outside := centre - Vector3(0, 1.704, -.018)
		outside = outside.slide(along).normalized()
		var across := outside.cross(along).normalized()
		if across.x < 0: across = -across
		var taper := maxf(.018, pow(maxf(0, sin(PI * pow(t,.83))), .64))
		var lift := .001 * float(spec[5]) * taper
		var embed := lerpf(-.0018, .0006, smoothstep(0,.26,t))
		# Just the loose ends break from the wetted undercoat.
		var flick := .0028 * smoothstep(.66,.88,t) * (1.0 - .83 * smoothstep(.90,1.0,t))
		for k in WIDTH.size():
			var w := float(WIDTH[k])
			var h := float(HEIGHT[k])
			var x := centre.x + across.x * w * .001 * float(spec[4]) * taper
			var seated := _surface(x, pitch)
			if not seated.is_finite(): return false
			vertices.append(seated + outside * (embed + flick + h * lift))
			var normal := (outside + across * w * .80).normalized() if k != 7 else -outside
			normals.append(normal)
			var colour := tone.lerp(Color("#332419"), .37 if k in [0,3,6,7] else .03)
			if k == 4 or k == 2:
				colour = colour.lerp(Color("#926c4a"), taper * (.26 if k == 4 else .12))
			colours.append(colour)
			bones.append_array(PackedInt32Array([head,0,0,0]))
			weights.append_array(PackedFloat32Array([1,0,0,0]))
	_connect(near_indices, first, [0,1,2,3,4,5,6,7,0], 1)
	_connect(far_indices, first, [0,2,4,6,7,0], 3)
	return true

func _connect(target: PackedInt32Array, first: int, ring: Array, step: int) -> void:
	for row in range(0, ROWS-1, step):
		var a := first + row * WIDTH.size()
		var b := first + mini(row+step, ROWS-1) * WIDTH.size()
		for col in ring.size()-1:
			var left := int(ring[col])
			var right := int(ring[col+1])
			target.append_array(PackedInt32Array([a+left,a+right,b+left, a+right,b+right,b+left]))
