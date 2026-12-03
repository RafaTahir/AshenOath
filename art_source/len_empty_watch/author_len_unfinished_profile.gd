extends SceneTree
## The empty-grave watchman. His sallet keeps its own iron, crown and rim.
## Five uneven suggestions of a face rest behind a break in its front.

const RIG := "res://assets_external/characters_prepared/monsters/5da1537a47b82ffbd14adf0d.scn"
const EMPTY_HANDS := "res://assets/characters/gravebound_reaped_armour.res"
const BODY := "res://assets/characters/len_empty_watch_plate.res"
const PROFILE := "res://assets/characters/len_unfinished_profile.scn"
# The perimeter is convex, counterclockwise in the face's x/y plane.
# x is measured in helmet half-widths and y from the bottom of its rim.
const OPENING := [
	Vector2(-0.68, 0.49), Vector2(-0.57, 0.37), Vector2(-0.26, 0.28),
	Vector2(0.10, 0.265), Vector2(0.47, 0.34), Vector2(0.65, 0.46),
	Vector2(0.67, 0.58), Vector2(0.47, 0.665), Vector2(0.05, 0.70),
	Vector2(-0.43, 0.685), Vector2(-0.65, 0.61),
]

var surface: Array
var rig_bind := -1
var shell_triangles: Array[PackedInt32Array] = []
var bounds: AABB
var positions := PackedVector3Array()
var profile_points := PackedVector3Array()
var profile_colors := PackedColorArray()
var movement := PackedVector3Array()
var profile_indices := PackedInt32Array()


func _initialize() -> void:
	var native: Node = load(RIG).instantiate()
	var plate := native.find_child("M04_FittedArmourAssembly", true, false) as MeshInstance3D
	var body := load(EMPTY_HANDS) as ArrayMesh
	var ok := plate != null and body != null and _bake(body, plate.skin)
	native.free()
	quit(0 if ok else 1)


func _bake(body: ArrayMesh, native_skin: Skin) -> bool:
	for bind in native_skin.get_bind_count():
		if String(native_skin.get_bind_name(bind)).to_lower() == "head":
			rig_bind = bind
			break
	if rig_bind < 0: return false
	surface = body.surface_get_arrays(0)
	positions = surface[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = surface[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = surface[Mesh.ARRAY_WEIGHTS]
	var stride := int(bones.size() / positions.size())
	var helmet := PackedByteArray()
	helmet.resize(positions.size())
	var count := 0
	for i in positions.size():
		if bones[i * stride] == rig_bind and weights[i * stride] > 0.999:
			helmet[i] = 1
			bounds = AABB(positions[i], Vector3.ZERO) if count == 0 else bounds.expand(positions[i])
			count += 1
	if count == 0 or bounds.size.x < 0.05 or bounds.size.y < 0.07: return false
	var records: Array = body.get("_surfaces").duplicate(true)
	var iron: Dictionary = records[0]
	if iron.vertex_count > 65535 or iron.index_data.size() != 2 * int(iron.index_count): return false
	iron.index_data = _separate_helmet(iron.index_data, helmet, true)
	if shell_triangles.is_empty() or iron.index_data.is_empty(): return false
	iron.index_count = iron.index_data.size() / 2
	for lod in range(1, iron.lods.size(), 2):
		iron.lods[lod] = _separate_helmet(iron.lods[lod], helmet, false)
	for record: Dictionary in records:
		record.erase("material")
	var retained_body := ArrayMesh.new()
	retained_body.set("_surfaces", records)
	retained_body.resource_name = "Len · empty-handed watch"
	var root := Node3D.new()
	root.name = "LensUnfinishedProfile"
	_install_child(root, "OpenedSallet", _cut_sallet())
	_install_child(root, "InsideTheSallet", _shadow())
	_install_child(root, "UnfinishedFace", _face())
	var packed := PackedScene.new()
	var result := packed.pack(root)
	root.free()
	if result != OK: return false
	if ResourceSaver.save(retained_body, BODY, ResourceSaver.FLAG_COMPRESS) != OK: return false
	if ResourceSaver.save(packed, PROFILE, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES) != OK: return false
	print("Baked Len's empty-handed plate and unfinished profile.")
	return true


func _install_child(root: Node3D, label: String, mesh: ArrayMesh) -> void:
	var piece := MeshInstance3D.new()
	piece.name = label
	piece.mesh = mesh
	root.add_child(piece)
	piece.owner = root


func _separate_helmet(data: PackedByteArray, helmet: PackedByteArray, record_faces: bool) -> PackedByteArray:
	var kept := PackedByteArray()
	for p in range(0, data.size(), 6):
		var a := data.decode_u16(p)
		var b := data.decode_u16(p + 2)
		var c := data.decode_u16(p + 4)
		if helmet[a] > 0 and helmet[b] > 0 and helmet[c] > 0:
			if record_faces: shell_triangles.append(PackedInt32Array([a,b,c]))
		else:
			kept.append_array(data.slice(p, p + 6))
	return kept


func _xy(unit: Vector2) -> Vector2:
	return Vector2(bounds.get_center().x + unit.x * bounds.size.x * 0.5, bounds.position.y + unit.y * bounds.size.y)


func _plane_dist(p: Vector3, plane: Vector4) -> float:
	return Vector3(plane.x, plane.y, plane.z).dot(p) + plane.w


func _cut_sallet() -> ArrayMesh:
	var planes: Array[Vector4] = [
		Vector4(0.0, 0.0, 1.0, -(bounds.position.z + 0.54 * bounds.size.z)),
	]
	for i in OPENING.size():
		var a := _xy(OPENING[i])
		var b := _xy(OPENING[(i + 1) % OPENING.size()])
		var n := Vector2(-(b.y - a.y), b.x - a.x).normalized()
		planes.append(Vector4(n.x, n.y, 0.0, -n.dot(a)))
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var normals: PackedVector3Array = surface[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = surface[Mesh.ARRAY_TEX_UV]
	for tri in shell_triangles:
		var polygon: Array = []
		for j in tri:
			polygon.append([positions[j], normals[j], uvs[j]])
		for plane in planes:
			var inside: Array = []
			var outside: Array = []
			for i in polygon.size():
				var a: Array = polygon[i]
				var b: Array = polygon[(i + 1) % polygon.size()]
				var da := _plane_dist(a[0], plane)
				var db := _plane_dist(b[0], plane)
				if da >= 0.0: inside.append(a)
				else: outside.append(a)
				if (da >= 0.0) != (db >= 0.0):
					var t := da / (da - db)
					var edge: Array = [(a[0] as Vector3).lerp(b[0], t),
						(a[1] as Vector3).lerp(b[1], t).normalized(), (a[2] as Vector2).lerp(b[2], t)]
					inside.append(edge)
					outside.append(edge)
			for i in range(1, outside.size() - 1):
				for v: Array in [outside[0], outside[i], outside[i + 1]]:
					builder.set_normal(v[1])
					builder.set_uv(v[2])
					builder.set_bones(PackedInt32Array([rig_bind,0,0,0]))
					builder.set_weights(PackedFloat32Array([1.0,0.0,0.0,0.0]))
					builder.add_vertex(v[0])
			polygon = inside
			if polygon.size() < 3: break
	builder.index()
	builder.generate_tangents()
	var mesh := builder.commit()
	mesh.resource_name = "Original pitted sallet with a broken face opening"
	return mesh


## Project from the front surface of the actual retained helmet, so even the
## high bridge of the incomplete nose stays behind the lip of the opening.
func _beneath(unit: Vector2, inset: float) -> Vector3:
	var xy := _xy(unit)
	var depth := -INF
	for tri in shell_triangles:
		var a := positions[tri[0]]
		var b := positions[tri[1]]
		var c := positions[tri[2]]
		var axis_b := Vector2(b.x - a.x, b.y - a.y)
		var axis_c := Vector2(c.x - a.x, c.y - a.y)
		var area := axis_b.cross(axis_c)
		if absf(area) < 0.00000001: continue
		var ray := xy - Vector2(a.x, a.y)
		var w_b := ray.cross(axis_c) / area
		var w_c := axis_b.cross(ray) / area
		if w_b >= -0.0001 and w_c >= -0.0001 and w_b + w_c <= 1.0001:
			depth = maxf(depth, a.z + w_b * (b.z - a.z) + w_c * (c.z - a.z))
	if depth < bounds.get_center().z:
		depth = bounds.end.z - (unit.x * unit.x * 0.20 + 0.10) * bounds.size.z
	return Vector3(xy.x, xy.y, depth - inset * bounds.size.z)


func _shadow() -> ArrayMesh:
	var points := PackedVector3Array([_beneath(Vector2(-0.04,0.48), 0.24)])
	var indices := PackedInt32Array()
	for uv: Vector2 in OPENING:
		var broad := Vector2(uv.x * 1.12, 0.49 + (uv.y - 0.49) * 1.14)
		points.append(_beneath(broad, 0.17))
	for i in OPENING.size():
		indices.append_array(PackedInt32Array([0, 1 + (i + 1) % OPENING.size(), 1 + i]))
	var arrays := _rigged_arrays(points, indices)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := StandardMaterial3D.new()
	material.resource_name = "Unlit depth of weathered iron"
	material.albedo_color = Color("#343936")
	material.roughness = 0.99
	material.metallic_specular = 0.12
	mesh.surface_set_material(0, material)
	return mesh


func _rigged_arrays(points: PackedVector3Array, indices: PackedInt32Array) -> Array:
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	bones.resize(points.size() * 4)
	weights.resize(points.size() * 4)
	var normals := PackedVector3Array()
	normals.resize(points.size())
	for i in range(0, indices.size(), 3):
		var a := indices[i]
		var b := indices[i + 1]
		var c := indices[i + 2]
		var n := (points[c] - points[a]).cross(points[b] - points[a])
		normals[a] += n
		normals[b] += n
		normals[c] += n
	for i in points.size():
		bones[i * 4] = rig_bind
		weights[i * 4] = 1.0
		normals[i] = normals[i].normalized()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays


func _trace(outline: Array, ridge: Vector2, warmth: Color, gather: Vector3, recess: float) -> void:
	var start := profile_points.size()
	var peak := _beneath(ridge, recess)
	profile_points.append(peak)
	profile_colors.append(warmth.srgb_to_linear())
	movement.append(gather)
	var inner := Color("#656c65").lerp(warmth, 0.39).srgb_to_linear()
	var border := Color("#404641").srgb_to_linear()
	for ring in 2:
		for i in outline.size():
			var point: Vector2 = outline[i]
			var shaped := ridge.lerp(point, 0.60) if ring == 0 else point
			profile_points.append(_beneath(shaped, recess + (0.024 if ring == 0 else 0.076)))
			profile_colors.append(inner if ring == 0 else border)
			movement.append(gather * (0.87 if ring == 0 else 0.56))
	var n := outline.size()
	for i in n:
		var a := start + 1 + i
		var b := start + 1 + (i + 1) % n
		_face_triangle(start, a, b)
		_face_triangle(a, a + n, b + n)
		_face_triangle(a, b + n, b)


func _face_triangle(a: int, b: int, c: int) -> void:
	if (profile_points[b] - profile_points[a]).cross(profile_points[c] - profile_points[a]).z > 0.0:
		profile_indices.append_array(PackedInt32Array([a,c,b]))
	else:
		profile_indices.append_array(PackedInt32Array([a,b,c]))


func _face() -> ArrayMesh:
	# The two arches stop short of one another. A partial bridge and the folds
	# below it catch the sky independently; there is no sculpted eye or mouth.
	_trace([Vector2(-.60,.555),Vector2(-.45,.623),Vector2(-.17,.641),Vector2(-.015,.604),Vector2(-.14,.566),Vector2(-.39,.551)],
		Vector2(-.28,.605), Color("#929386"), Vector3(.004,-.002,.001), .069)
	_trace([Vector2(.10,.573),Vector2(.23,.622),Vector2(.48,.595),Vector2(.565,.551),Vector2(.41,.549),Vector2(.23,.565)],
		Vector2(.30,.588), Color("#868b80"), Vector3(-.003,.002,.001), .093)
	_trace([Vector2(-.09,.556),Vector2(.035,.578),Vector2(.079,.492),Vector2(.131,.451),Vector2(.036,.427),Vector2(-.087,.455),Vector2(-.041,.499)],
		Vector2(.009,.475), Color("#a29e8d"), Vector3(.002,.003,.002), .042)
	_trace([Vector2(-.56,.482),Vector2(-.37,.520),Vector2(-.15,.486),Vector2(-.175,.455),Vector2(-.32,.431),Vector2(-.44,.372)],
		Vector2(-.36,.479), Color("#82877c"), Vector3(.004,.004,.001), .099)
	_trace([Vector2(.125,.411),Vector2(.25,.461),Vector2(.48,.486),Vector2(.432,.404),Vector2(.26,.348),Vector2(.106,.331)],
		Vector2(.279,.406), Color("#787f76"), Vector3(-.004,.003,.001), .110)
	var arrays := _rigged_arrays(profile_points, profile_indices)
	arrays[Mesh.ARRAY_COLOR] = profile_colors
	var target := []
	target.resize(Mesh.ARRAY_MAX)
	target[Mesh.ARRAY_VERTEX] = movement
	var still_normals := PackedVector3Array()
	still_normals.resize(movement.size())
	target[Mesh.ARRAY_NORMAL] = still_normals
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	mesh.add_blend_shape("HearingHisName")
	var shapes: Array[Array] = [target]
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes)
	var material := StandardMaterial3D.new()
	material.resource_name = "Ash-grey traces behind Len's sallet"
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.96
	material.metallic_specular = 0.16
	mesh.surface_set_material(0, material)
	return mesh
