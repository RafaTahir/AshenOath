extends SceneTree
## Fit an undyed cloth band to the actual motion-fitted C05 scalp and low coil.
## Godot --headless --path <game project> --script <this file>

const CAST := "res://data/prepared_actors.json"
const C05 := "widow_elna|res://assets_external/design_pack_v1/humans/C05_Widow_Elna.glb"
const BODY := ^"Armature/Skeleton3D/C05_MotionFittedAssembly"
const OUTPUT := "res://assets_external/characters_prepared/opening/elna_linen_band.res"
const SEGMENTS := 104
const SECTION := [-1.0, -0.85, -0.58, -0.15, 0.24, 0.60, 0.86, 1.0]
const ROLL := [0.0013, 0.0029, 0.0022, 0.0027, 0.0029, 0.0022, 0.0030, 0.0013]
const HEM_LIGHT := [0.86, 0.97, 0.93, 0.97, 1.0, 0.96, 1.0, 0.90]
const LOCKS := [
	[1.02, 0.23, 0.031, 0.00165, Color("#797c79")],
	[1.12, 0.28, 0.025, 0.00125, Color("#92958e")],
	[1.25, 0.24, 0.031, 0.00105, Color("#989b94")],
	[-1.07, -0.26, 0.034, 0.00158, Color("#747976")],
	[-1.18, -0.22, 0.027, 0.00118, Color("#949790")]
]

var triangles := PackedVector3Array()
var head_bones := PackedInt32Array([0, 0, 0, 0])
var head_weights := PackedFloat32Array([1.0, 0.0, 0.0, 0.0])
var unsupported := false

func _initialize() -> void:
	var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CAST))
	var original := load(str(index[C05]["path"])) as PackedScene
	var elna := original.instantiate()
	var body := elna.get_node(BODY) as MeshInstance3D
	var rig := body.get_parent() as Skeleton3D
	var head := rig.find_bone("Head")
	var bind := -1
	for i in body.skin.get_bind_count():
		if body.skin.get_bind_name(i) == &"Head" or (head >= 0 and body.skin.get_bind_bone(i) == head):
			bind = i
			break
	if bind < 0:
		push_error("Elna's original Head skin binding is required for her band.")
		elna.free()
		quit(1)
		return
	head_bones[0] = bind
	# The private anatomy supplies the bare hairline where the parted groom
	# exposes it. Only the C05 hair tile of the second surface belongs here.
	_collect(body.mesh.surface_get_arrays(0), false)
	_collect(body.mesh.surface_get_arrays(1), true)
	var mesh := _band()
	_temple_strands(mesh)
	elna.free()
	if unsupported:
		push_error("The band pattern lost contact with Elna's fitted head.")
		quit(1)
		return
	mesh.resource_name = "Elna's undyed linen band and tucked temple hair"
	var result := ResourceSaver.save(mesh, OUTPUT, ResourceSaver.FLAG_COMPRESS)
	if result == OK:
		print("Built ", OUTPUT)
	else:
		push_error(error_string(result))
	quit(result)

func _collect(arrays: Array, only_hair: bool) -> void:
	var p: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var ix: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in range(0, ix.size(), 3):
		var a := ix[i]
		var b := ix[i + 1]
		var c := ix[i + 2]
		if only_hair and int(uv[a].x * 4.0) != 1:
			continue
		if minf(p[a].y, minf(p[b].y, p[c].y)) < 1.748 and maxf(p[a].y, maxf(p[b].y, p[c].y)) > 1.639:
			triangles.append_array(PackedVector3Array([p[a], p[b], p[c]]))

func _height(angle: float) -> float:
	# Above the brows at the hairline, descending to just above the actual coil.
	return 1.704 + 0.025 * cos(angle) + 0.0014 * sin(2.0 * angle + 0.45)

func _contact(angle: float, height: float, lift: float) -> Vector3:
	var outward := Vector3(sin(angle), 0.0, cos(angle))
	var centre := Vector3(0.0, height, -0.013)
	var start := centre + 0.25 * outward
	var distance_sq := INF
	var contact := Vector3.ZERO
	for i in range(0, triangles.size(), 3):
		var hit: Variant = Geometry3D.segment_intersects_triangle(start, centre,
				triangles[i], triangles[i + 1], triangles[i + 2])
		if hit is Vector3:
			var d := start.distance_squared_to(hit)
			if d < distance_sq:
				distance_sq = d
				contact = hit
	if distance_sq == INF:
		unsupported = true
	return contact + outward * lift

func _vertex(st: SurfaceTool, point: Vector3, uv: Vector2, color: Color) -> void:
	st.set_bones(head_bones)
	st.set_weights(head_weights)
	st.set_color(color)
	st.set_uv(uv)
	st.add_vertex(point)

func _quad(st: SurfaceTool, lower_left: int, lower_right: int, upper_right: int, upper_left: int) -> void:
	for i in [lower_left, upper_left, upper_right, lower_left, upper_right, lower_right]:
		st.add_index(i)

func _band() -> ArrayMesh:
	var cloth := SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SEGMENTS + 1:
		var u := float(i) / SEGMENTS
		var a := u * TAU
		var centre := _height(a)
		var half_width := 0.0073 + 0.0016 * cos(a) + 0.0003 * sin(2.0 * a + 0.4)
		for j in SECTION.size():
			var t := float(SECTION[j])
			# A pressed diagonal fold near the back tucks into the coil, leaving
			# both the forehead and silhouette free of a bow or visible hardware.
			var tuck := exp(-pow((a - 2.84 - t * 0.035) / 0.081, 2.0))
			var lip := float(ROLL[j]) + 0.00145 * tuck
			var point := _contact(a, centre + half_width * t, lip)
			var light := float(HEM_LIGHT[j]) * (1.0 - tuck * 0.055)
			_vertex(cloth, point, Vector2(9.0 * u, (1.0 - t) * 0.5), Color(light, light, light))
			if i > 0 and j > 0:
				var at := i * SECTION.size() + j
				_quad(cloth, at - SECTION.size() - 1, at - 1, at, at - SECTION.size())
	cloth.generate_normals()
	cloth.generate_tangents()
	cloth.set_material(_linen())
	return cloth.commit()

func _temple_strands(mesh: ArrayMesh) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var next := 0
	for lock in LOCKS:
		var first := next
		for i in 11:
			var t := float(i) / 10.0
			var a: float = lock[0] + lock[1] * t + signf(lock[1]) * sin(t * TAU) * 0.032
			var height := _height(float(lock[0])) - 0.004 - float(lock[2]) * t
			var width := float(lock[3]) * (0.12 + 0.88 * pow(1.0 - t, 0.60))
			for j in 3:
				var across := float(j - 1)
				var ridge := (1.0 - absf(across)) * 0.00065
				var lift := 0.0008 + sin(PI * t) * 0.0008 + ridge * (1.0 - t)
				# The lock starts below the linen, follows the temple and tapers
				# back into the hair. Never cross the outer end of the brow.
				var point := _contact(a + across * width / 0.085, height, lift)
				var color: Color = lock[4]
				_vertex(st, point, Vector2(across * 0.5 + 0.5, t), color.darkened(0.11 * absf(across)))
				next += 1
			if i > 0:
				var at := first + i * 3
				_quad(st, at, at + 1, at - 2, at - 3)
				_quad(st, at + 1, at + 2, at - 1, at - 2)
	var hair := StandardMaterial3D.new()
	hair.resource_name = "Iron grey with silver at the temples"
	hair.vertex_color_use_as_albedo = true
	hair.vertex_color_is_srgb = true
	hair.roughness = 0.83
	hair.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.generate_normals()
	st.set_material(hair)
	st.commit(mesh)

func _linen() -> StandardMaterial3D:
	var cloth := StandardMaterial3D.new()
	cloth.resource_name = "Elna's plain undyed flax"
	cloth.roughness = 0.95
	cloth.vertex_color_use_as_albedo = true
	cloth.vertex_color_is_srgb = true
	var weave := Image.create_empty(128, 64, false, Image.FORMAT_RGB8)
	var flax := Color("#cec3a7")
	for y in 64:
		for x in 128:
			var u := float(x) / 128.0
			var v := float(y) / 64.0
			var warp := cos(TAU * (u * 20.0 + 0.08 * sin(TAU * v)))
			var weft := cos(TAU * (v * 9.0 + 0.07 * sin(TAU * u * 2.0)))
			var over := 0.5 + 0.5 * cos(TAU * u * 10.0) * cos(TAU * v * 4.0)
			var slub := maxf(0.0, cos(TAU * (u * 3.0 + v))) * 0.018
			var light := 0.91 + 0.068 * lerpf(warp, weft, over) + slub
			weave.set_pixel(x, y, Color(flax.r * light, flax.g * light, flax.b * light))
	weave.generate_mipmaps()
	var texture := PortableCompressedTexture2D.new()
	texture.set_keep_compressed_buffer(true)
	texture.create_from_image(weave, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	texture.resource_name = "Plain linen weave"
	cloth.albedo_texture = texture
	return cloth
