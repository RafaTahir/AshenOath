extends SceneTree
## The wheel abrades the exposed face of a single shell edge. The original
## M10 uses the same atlas island on its carapace, pincers and leg joints.
## Trace the connected plate itself and lay the rub along its outer bevel.

const ACTOR := "millback|res://assets_external/design_pack_v1/creatures/M10_Millback.glb"
const OUT := "res://assets/characters/millback_wheel_wear.res"
const REAR := -0.88
const RUN := 1.49
const LOW := 0.465
const RISE := 0.27

var points := PackedVector3Array()
var normals := PackedVector3Array()
var uv := PackedVector2Array()
var binds := PackedInt32Array()
var weights := PackedFloat32Array()
var faces := PackedInt32Array()


func _initialize() -> void:
	var records: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var actor: Node = load(str(records[ACTOR].path)).instantiate()
	var body := actor.find_child("M10_RuntimeAssembly", true, false) as MeshInstance3D
	if body != null and body.skin != null:
		for bind in body.skin.get_bind_count():
			if body.skin.get_bind_name(bind) == &"Body":
				_trace_plate(body.mesh.surface_get_arrays(0), bind)
				break
	actor.free()
	if faces.is_empty():
		push_error("Millback's prepared carapace and its Body bind are required for the wheel rub.")
		quit(1)
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_BONES] = binds
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _rubbed_chitin())
	mesh.surface_set_name(0, "LimestoneAcrossTheGrowthRings")
	mesh.resource_name = "Millback's wheel-worn carapace"
	var error := ResourceSaver.save(mesh, OUT, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if error != OK: push_error(error_string(error))
	quit(error)


func _trace_plate(surface: Array, bind: int) -> void:
	var native: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
	var native_normals: PackedVector3Array = surface[Mesh.ARRAY_NORMAL]
	var index: PackedInt32Array = surface[Mesh.ARRAY_INDEX]
	var bones: PackedInt32Array = surface[Mesh.ARRAY_BONES]
	var slots := int(bones.size() / native.size())
	var connections := {}
	var outside := Vector3(INF, 0.0, 0.0)
	var keys := PackedVector3Array()
	for p: Vector3 in native: keys.append(p.snappedf(0.00005))
	for i in range(0, index.size(), 3):
		var a := index[i]
		var b := index[i + 1]
		var c := index[i + 2]
		if bones[a * slots] != bind or bones[b * slots] != bind or bones[c * slots] != bind: continue
		for j: int in [a, b, c]:
			var key := keys[j]
			if key.x < outside.x: outside = key
			if not connections.has(key): connections[key] = []
		connections[keys[a]].append(keys[b])
		connections[keys[b]].append(keys[c])
		connections[keys[c]].append(keys[a])
	var connected := {}
	var pending: Array[Vector3] = [outside]
	while not pending.is_empty():
		var next: Vector3 = pending.pop_back()
		if not connections.has(next) or connected.has(next): continue
		connected[next] = true
		for neighbour: Vector3 in connections[next]:
			if not connected.has(neighbour): pending.append(neighbour)
	var cut := {}
	for i in range(0, index.size(), 3):
		if not connected.has(keys[index[i]]): continue
		var a := native[index[i]]
		var b := native[index[i + 1]]
		var c := native[index[i + 2]]
		var lo := a.min(b).min(c)
		var hi := a.max(b).max(c)
		if hi.z < REAR or lo.z > REAR + RUN or hi.y < LOW or lo.y > LOW + RISE or lo.x > -0.22: continue
		var normal := native_normals[index[i]] + native_normals[index[i + 1]] + native_normals[index[i + 2]]
		if normal.x > -0.15 or normal.y < 0.15: continue
		for k in 3:
			var j := index[i + k]
			if not cut.has(j):
				cut[j] = points.size()
				var p := native[j]
				# Keep the original creases and exact rigid skin binding. The
				# same submillimetre lift on both sides leaves each seam closed.
				points.append(p + Vector3(-0.00085, 0.00075, 0.0))
				normals.append(native_normals[j])
				uv.append(Vector2((p.z - REAR) / RUN, (p.y - LOW) / RISE))
				binds.append_array(PackedInt32Array([bind, 0, 0, 0]))
				weights.append_array(PackedFloat32Array([1.0, 0.0, 0.0, 0.0]))
			faces.append(cut[j])


func _rubbed_chitin() -> StandardMaterial3D:
	var w := 384
	var h := 128
	var base := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var rough := Image.create_empty(w, h, false, Image.FORMAT_L8)
	var grain := FastNoiseLite.new()
	grain.seed = 731
	grain.frequency = 1.0
	var slate := Color("#687a77")
	var lime := Color("#bbb89d")
	var growth := Color("#87725a")
	for y in h:
		for x in w:
			var u := (x + 0.5) / w
			var v := (y + 0.5) / h
			var grit := grain.get_noise_2d(u * 122.0, v * 74.0)
			var seam := grain.get_noise_2d(u * 4.2, v * 12.0)
			var arc := 0.44 + 0.095 * sin(u * 3.9 - 0.55) + 0.029 * sin(u * 12.0) + 0.010 * seam
			var d := v - arc
			var ends := smoothstep(0.025, 0.20, u) * (1.0 - smoothstep(0.73, 0.985, u))
			var nick := smoothstep(0.43, 0.48, u) * (1.0 - smoothstep(0.49, 0.56, u))
			var width := (0.105 + 0.053 * sin(u * 8.4 - 0.5) + 0.011 * grit) * ends * (1.0 - 0.58 * nick)
			var bed := (1.0 - smoothstep(width * 0.74, width + 0.013, absf(d + 0.017 * seam))) * ends
			# Debris polishes lengthwise. Short brown cuts in the sweep
			# expose older growth, with scattered pale grit on their crests.
			var streak := 0.5 + 0.5 * sin(d * 232.0 + 2.8 * seam + 2.3 * sin(u * 6.2))
			var polish := clampf(0.43 + 0.25 * streak + 0.30 * seam + 0.16 * grit, 0.0, 1.0)
			var score := smoothstep(0.74, 0.96, streak) * smoothstep(-0.02, 0.35, seam) * 0.55
			var color := slate.lerp(lime, polish).lerp(growth, score)
			var second := 1.0 - smoothstep(0.007, 0.025, absf(d - 0.135 - 0.016 * sin(u * 15.0)))
			var taper := smoothstep(0.21, 0.28, u) * (1.0 - smoothstep(0.57, 0.7, u))
			var fleck := second * taper * smoothstep(-0.28, 0.17, seam + 0.3 * grit)
			color = color.lerp(growth.lerp(lime, 0.32), fleck * 0.7)
			color.a = maxf(bed, fleck)
			base.set_pixel(x, y, color)
			rough.set_pixel(x, y, Color.WHITE * lerpf(0.63, 0.26, bed * polish))
	base.generate_mipmaps()
	rough.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.resource_name = "Wet mineral polish and exposed limestone"
	mat.albedo_texture = ImageTexture.create_from_image(base)
	mat.roughness_texture = ImageTexture.create_from_image(rough)
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.roughness = 1.0
	mat.metallic = 0.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.40
	mat.texture_repeat = false
	return mat
