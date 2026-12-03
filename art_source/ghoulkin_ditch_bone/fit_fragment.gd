extends SceneTree

const DONOR := "res://assets_external/characters_prepared/monsters/167225684a08f30a29e2ea17.scn"
const OUT := "res://assets/characters/wychwood_hunters/m01_ditch_bone.res"
const COURSES := 27
const SIDES := 20

var hide: PackedVector3Array
var bind_ids: PackedInt32Array
var bind_weights: PackedFloat32Array
var stride: int
var faces: Array[Vector3i] = []

func _initialize() -> void:
	var actor := (load(DONOR) as PackedScene).instantiate()
	var body := actor.find_child("M01_Connected_Anatomy_SkinnedAssembly", true, false) as MeshInstance3D
	var error := ERR_INVALID_DATA
	if body != null:
		for surface in body.mesh.get_surface_count():
			var material := body.mesh.surface_get_material(surface)
			if material != null and material.resource_name == "M01_PeatSkin":
				_read_hide(body.mesh.surface_get_arrays(surface))
				error = _fit()
				break
	actor.free()
	if error != OK: push_error("Could not fit the ditch fragment to the prepared Ghoulkin: " + error_string(error))
	quit(error)

func _read_hide(arrays: Array) -> void:
	hide = arrays[Mesh.ARRAY_VERTEX]
	bind_ids = arrays[Mesh.ARRAY_BONES]
	bind_weights = arrays[Mesh.ARRAY_WEIGHTS]
	stride = int(bind_ids.size() / hide.size())
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in range(0, indices.size(), 3):
		var face := Vector3i(indices[i], indices[i+1], indices[i+2])
		var lo := hide[face.x].min(hide[face.y]).min(hide[face.z])
		var hi := hide[face.x].max(hide[face.y]).max(hide[face.z])
		if hi.x >= -.08 and lo.x <= .09 and hi.y >= 1.02 and lo.y <= 1.20:
			faces.append(face)

func _contact(x: float, y: float) -> Dictionary:
	var ray := Vector3(x, y, .55)
	var nearest := -INF
	var face := Vector3i(-1, -1, -1)
	var bary := Vector3.ZERO
	for tri in faces:
		var point: Variant = Geometry3D.ray_intersects_triangle(ray, Vector3.FORWARD, hide[tri.x], hide[tri.y], hide[tri.z])
		if point is Vector3 and point.z > nearest:
			nearest = point.z
			face = tri
			bary = Geometry3D.get_triangle_barycentric_coords(point, hide[tri.x], hide[tri.y], hide[tri.z])
	if face.x < 0: return {}
	var blend := {}
	for corner in 3:
		for joint in stride:
			var slot := face[corner] * stride + joint
			var amount := maxf(bary[corner], 0.0) * bind_weights[slot]
			if amount > .00001:
				var id := bind_ids[slot]
				blend[id] = float(blend.get(id, 0.0)) + amount
	var ranked := blend.keys()
	ranked.sort_custom(func(a,b): return blend[a] > blend[b])
	var ids := PackedInt32Array([0,0,0,0])
	var weights := PackedFloat32Array([0,0,0,0])
	var total := 0.0
	for i in mini(4, ranked.size()):
		ids[i] = ranked[i]
		weights[i] = blend[ids[i]]
		total += weights[i]
	if total <= 0.0: return {}
	for i in 4: weights[i] /= total
	return {"point":Vector3(x, y, nearest), "ids":ids, "weights":weights}

func _fit() -> int:
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var ids := PackedInt32Array()
	var weights := PackedFloat32Array()
	var indices := PackedInt32Array()
	for i in COURSES:
		var t := float(i) / (COURSES-1)
		# The narrower shaft disappears under the left rib. Only the smooth
		# curve and its worn, blunt joint show through the shroud's front split.
		var mid := Vector2(.047 - .065*t + .009*sin(PI*t), 1.166 - .089*t)
		var tangent := Vector2(-.065 + .009*PI*cos(PI*t), -.089).normalized()
		var across := Vector2(-tangent.y, tangent.x)
		var end := smoothstep(.63, .86, t) * (1.0 - .71*smoothstep(.89, 1.0, t))
		var width := .0046 + .0021*sin(PI*t) + .0072*end
		var thickness := .0039 + .0028*end
		var seat := -.010 + .014*smoothstep(.04,.27,t) - .011*smoothstep(.91,1.0,t)
		for j in SIDES:
			var angle := TAU*j/SIDES
			var lobe := .0019*end*cos(angle*2.0)
			var xy := mid + across*(width*cos(angle)) + tangent*lobe
			var sample := _contact(xy.x, xy.y)
			if sample.is_empty(): return ERR_INVALID_DATA
			var point: Vector3 = sample.point
			point.z += seat + thickness*sin(angle)
			vertices.append(point)
			ids.append_array(sample.ids)
			weights.append_array(sample.weights)
			var stain := .39*(1.0 - sin(PI*t)) + .15*(.5+.5*cos(angle))
			var grain := .045*sin(3.0*angle + t*7.0) + .025*sin(angle*7.0 - t*16.0)
			colors.append(Color("#b1a78b").lerp(Color("#534c3e"), clampf(stain+grain,0.0,1.0)))
			if i == 0: continue
			var b := i*SIDES + j
			var c := i*SIDES + (j+1)%SIDES
			indices.append_array(PackedInt32Array([b-SIDES,b,c-SIDES,c-SIDES,b,c]))
	# Generate normals from the projected surface, including its two shallow lobes.
	var normals := PackedVector3Array()
	normals.resize(vertices.size())
	for i in range(0, indices.size(), 3):
		var a := indices[i]
		var b := indices[i+1]
		var c := indices[i+2]
		var normal := (vertices[c]-vertices[a]).cross(vertices[b]-vertices[a])
		normals[a] += normal
		normals[b] += normal
		normals[c] += normal
	for i in normals.size(): normals[i] = normals[i].normalized()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_BONES] = ids
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = indices
	var bone := ArrayMesh.new()
	bone.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var cortex := StandardMaterial3D.new()
	cortex.vertex_color_use_as_albedo = true
	cortex.vertex_color_is_srgb = true
	cortex.roughness = .76
	bone.surface_set_material(0, cortex)
	bone.resource_name = "Animal bone under the ditch Ghoulkin's ribs"
	return ResourceSaver.save(bone, OUT, ResourceSaver.FLAG_COMPRESS)
