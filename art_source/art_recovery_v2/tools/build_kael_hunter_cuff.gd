extends SceneTree
## Bake a thin, open leather facing on Kael's existing left green sleeve.
## Run with Godot --headless --path <game project> --script <this file>.

const CAST := "res://data/prepared_actors.json"
const P01 := "kael|res://assets_external/design_pack_v1/humans/P01_Kael.glb"
const BODY := ^"Armature/Skeleton3D/P01_MotionFittedAssembly"
const OUTPUT := "res://assets_external/characters_prepared/opening/kael_hunter_cuff.res"
const ALONG := [0.0, 0.009, 0.025, 0.052, 0.085, 0.14, 0.22, 0.32, 0.43, 0.53, 0.64, 0.75, 0.84, 0.92, 0.96, 0.983, 1.0]
const ARC_STEPS := 52
const RESOLUTION := 256
const SCUFFS := [
	Vector4(0.30, 0.33, 0.43, 0.38), Vector4(0.40, 0.35, 0.49, 0.38),
	Vector4(0.36, 0.39, 0.48, 0.44), Vector4(0.51, 0.62, 0.64, 0.61),
	Vector4(0.61, 0.625, 0.69, 0.61), Vector4(0.70, 0.66, 0.76, 0.68)
]

var sleeve: Array
var triangles := PackedInt32Array()
var elbow: Vector3
var wrist: Vector3
var bad_fit := false

func _initialize() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CAST))
	var original := load(str(catalog[P01]["path"])) as PackedScene
	var actor := original.instantiate()
	var body := actor.get_node(BODY) as MeshInstance3D
	var rig := body.get_parent() as Skeleton3D
	var lower := rig.find_bone("lowerarm_l")
	var hand := rig.find_bone("hand_l")
	if lower < 0 or hand < 0:
		_abort(actor, "Kael's native left forearm and wrist are required.")
		return
	elbow = rig.get_bone_global_rest(lower).origin
	wrist = rig.get_bone_global_rest(hand).origin
	sleeve = body.mesh.surface_get_arrays(2)
	var p: PackedVector3Array = sleeve[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = sleeve[Mesh.ARRAY_INDEX]
	for i in range(0, ix.size(), 3):
		var a := p[ix[i]]
		var b := p[ix[i + 1]]
		var c := p[ix[i + 2]]
		var low := a.min(b).min(c)
		var high := a.max(b).max(c)
		if low.x < wrist.x and high.x > elbow.x and low.y < wrist.y + 0.08 and high.y > wrist.y - 0.08:
			triangles.append_array(ix.slice(i, i + 3))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in ALONG.size():
		for j in ARC_STEPS + 1:
			var t := float(ALONG[i])
			var q := float(j) / ARC_STEPS
			# Keep the opening on the underside; the native green sleeve shows
			# through it. Both ends stop well clear of the wrist and elbow creases.
			var corner := pow(absf(q * 2.0 - 1.0), 5.0)
			var fraction := lerpf(0.36 + corner * 0.066, 0.845 - corner * 0.041, t)
			var centre := elbow.lerp(wrist, fraction)
			var a := lerpf(2.72, TAU + 1.82, q)
			var radial := Vector3(0, cos(a), sin(a))
			var hem := minf(minf(t, 1.0 - t) * 0.112, minf(q, 1.0 - q) * 0.21)
			var lift := lerpf(0.00045, 0.00215, smoothstep(0, 0.0025, hem))
			lift += 0.00065 * exp(-pow((hem - 0.0033) / 0.0014, 2))
			_fit_vertex(st, centre, radial, lift, Vector2(t, q))
			if i > 0 and j > 0 and not bad_fit:
				var at := i * (ARC_STEPS + 1) + j
				for index in [at - ARC_STEPS - 2, at - 1, at, at - ARC_STEPS - 2, at, at - ARC_STEPS - 1]:
					st.add_index(index)
	if bad_fit:
		_abort(actor, "The cuff pattern lost contact with Kael's ranger sleeve.")
		return
	st.generate_tangents()
	st.set_material(_leather())
	var mesh := st.commit()
	mesh.resource_name = "Kael's left hunter cuff"
	var result := ResourceSaver.save(mesh, OUTPUT, ResourceSaver.FLAG_COMPRESS)
	actor.free()
	if result == OK:
		print("Built ", OUTPUT)
	else:
		push_error(error_string(result))
	quit(result)

func _abort(actor: Node, why: String) -> void:
	actor.free()
	push_error(why)
	quit(1)

func _fit_vertex(st: SurfaceTool, centre: Vector3, radial: Vector3, lift: float, uv: Vector2) -> void:
	var p: PackedVector3Array = sleeve[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = sleeve[Mesh.ARRAY_NORMAL]
	var binds: PackedInt32Array = sleeve[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = sleeve[Mesh.ARRAY_WEIGHTS]
	var stride := weights.size() / p.size()
	var from := centre + radial * 0.135
	var nearest := INF
	var point := Vector3.ZERO
	var face := -1
	for i in range(0, triangles.size(), 3):
		var hit: Variant = Geometry3D.segment_intersects_triangle(from, centre,
				p[triangles[i]], p[triangles[i + 1]], p[triangles[i + 2]])
		if hit is Vector3:
			var distance := from.distance_squared_to(hit)
			if distance < nearest:
				nearest = distance
				point = hit
				face = i
	if face < 0:
		bad_fit = true
		return
	var share := Geometry3D.get_triangle_barycentric_coords(point,
			p[triangles[face]], p[triangles[face + 1]], p[triangles[face + 2]])
	var normal := Vector3.ZERO
	var influence := {}
	for corner in 3:
		var index := triangles[face + corner]
		normal += n[index] * share[corner]
		for j in stride:
			var slot := index * stride + j
			var amount := weights[slot] * share[corner]
			if amount > 0.0:
				var bone := binds[slot]
				influence[bone] = float(influence.get(bone, 0.0)) + amount
	var strongest := influence.keys()
	strongest.sort_custom(func(a, b): return influence[a] > influence[b])
	var skin_bones := PackedInt32Array([0, 0, 0, 0])
	var skin_weights := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var total := 0.0
	for j in mini(4, strongest.size()):
		skin_bones[j] = int(strongest[j])
		skin_weights[j] = float(influence[strongest[j]])
		total += skin_weights[j]
	for j in 4:
		skin_weights[j] /= total
	st.set_bones(skin_bones)
	st.set_weights(skin_weights)
	st.set_uv(uv)
	normal = normal.normalized()
	st.set_normal(normal if normal.dot(radial) > 0.0 else -normal)
	st.add_vertex(point + radial * lift)

func _leather() -> StandardMaterial3D:
	var diffuse := Image.create_empty(RESOLUTION, RESOLUTION, false, Image.FORMAT_RGB8)
	var roughness := Image.create_empty(RESOLUTION, RESOLUTION, false, Image.FORMAT_RGB8)
	var normal_map := Image.create_empty(RESOLUTION, RESOLUTION, false, Image.FORMAT_RGB8)
	var height := PackedFloat32Array()
	height.resize(RESOLUTION * RESOLUTION)
	var noise := FastNoiseLite.new()
	noise.seed = 1903
	noise.frequency = 0.055
	var hide := Color("#594638")
	var rubbed := Color("#886c52")
	var binding := Color("#485442")
	for y in RESOLUTION:
		for x in RESOLUTION:
			var uv := Vector2(x + 0.5, y + 0.5) / float(RESOLUTION)
			var grain := noise.get_noise_2d(x * 2.2, y * 4.0)
			var crease := noise.get_noise_2d(x * 0.65, y * 0.35)
			var polish := exp(-pow((uv.x - 0.69) / 0.31, 2) - pow((uv.y - 0.56) / 0.22, 2))
			var rim := minf(minf(uv.x, 1.0 - uv.x), minf(uv.y, 1.0 - uv.y) * 1.85)
			var edge := 1.0 - smoothstep(0.008, 0.037 + 0.010 * crease, rim)
			var scar := 0.0
			for cut in SCUFFS:
				var delta := Vector2(cut.z - cut.x, (cut.w - cut.y) * 1.85)
				var from := Vector2(uv.x - cut.x, (uv.y - cut.y) * 1.85)
				var t := clampf(delta.dot(from) / delta.length_squared(), 0.0, 1.0)
				var distance := (from - t * delta).length()
				scar = maxf(scar, (1.0 - smoothstep(0.0009, 0.0046, distance)) * sin(PI * t))
			var color := hide.lerp(rubbed, clampf(0.17 + grain * 0.17 + crease * 0.27
					+ polish * 0.38 + edge * 0.56 + scar * 0.56, 0, 1))
			# A single narrow olive welt echoes the ranger coat. The near edge
			# stays smooth; only this upper fold needs the small recessed stitches.
			var welt := smoothstep(0.026, 0.034, uv.x) * (1.0 - smoothstep(0.074, 0.082, uv.x))
			var thread := (1.0 - smoothstep(0.004, 0.011, absf(uv.x - 0.059 - 0.0025 * sin(uv.y * 145.0)))) \
					* smoothstep(0.01, 0.44, cos(TAU * uv.y * 34.0))
			color = color.lerp(binding.lightened(maxf(0.0, grain * 0.12)), welt * 0.89)
			color = color.lerp(Color("#a29873"), thread * 0.82)
			diffuse.set_pixel(x, y, color)
			var rough := clampf(0.84 - polish * 0.34 - edge * 0.18 + crease * 0.05 + welt * 0.09, 0.43, 0.97)
			roughness.set_pixel(x, y, Color(rough, rough, rough))
			height[y * RESOLUTION + x] = grain * 0.075 + crease * 0.13 - scar * 0.24 + welt * 0.27 + thread * 0.23
	for y in RESOLUTION:
		for x in RESOLUTION:
			var l := height[y * RESOLUTION + maxi(0, x - 1)]
			var r := height[y * RESOLUTION + mini(RESOLUTION - 1, x + 1)]
			var d := height[mini(RESOLUTION - 1, y + 1) * RESOLUTION + x]
			var u := height[maxi(0, y - 1) * RESOLUTION + x]
			var n := Vector3((l - r) * 1.45, (d - u) * 0.78, 1).normalized()
			normal_map.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))
	var material := StandardMaterial3D.new()
	material.resource_name = "Hand-worn hide with hunter-green binding"
	material.albedo_texture = _texture(diffuse)
	material.roughness = 1.0
	material.roughness_texture = _texture(roughness)
	material.normal_enabled = true
	material.normal_scale = 0.82
	material.normal_texture = _texture(normal_map, true)
	material.texture_repeat = false
	return material

func _texture(image: Image, normal_map: bool = false) -> PortableCompressedTexture2D:
	image.generate_mipmaps(normal_map)
	var texture := PortableCompressedTexture2D.new()
	texture.set_keep_compressed_buffer(true)
	texture.create_from_image(image, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS, normal_map)
	return texture
