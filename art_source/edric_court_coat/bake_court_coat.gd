extends SceneTree

## Cut pattern -> one native, skinned C08 garment. This is an asset cook only.
const OUT := "res://assets/characters/edric_court_coat.res"
const BODY := "edric|res://assets_external/design_pack_v1/humans/C08_Lord_Edric_Vargan.glb"
const WINE := Color("#774951")
const SHADE := Color("#4c2e39")
const COAL := Color("#3a4049")
const TURN := Color("#59616a")
const BINDING := Color("#7c555a")
const LINEN := Color("#c7beac")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		push_error("Pass the C08 court-coat pattern path.")
		quit(1)
		return
	var pattern: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var actors: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var donor: Node = load(actors[BODY].path).instantiate()
	var body := donor.find_child("C08_MotionFittedAssembly", true, false) as MeshInstance3D
	if body == null or body.skin == null:
		donor.free()
		quit(1)
		return
	var binds := {}
	for i in body.skin.get_bind_count():
		binds[str(body.skin.get_bind_name(i))] = i
	donor.free()
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var texcoords := PackedVector2Array()
	var bone_ids := PackedInt32Array()
	var weights := PackedFloat32Array()
	for v: Array in pattern.vertices:
		points.push_back(Vector3(v[0][0],v[0][1],v[0][2]))
		normals.push_back(Vector3(v[1][0],v[1][1],v[1][2]).normalized())
		texcoords.push_back(Vector2(v[2][0],v[2][1]))
		var total := float(v[4][0]) + float(v[4][1]) + float(v[4][2]) + float(v[4][3])
		for k in 4:
			var bone: String = pattern.joints[int(v[3][k])]
			if not binds.has(bone) or total <= 0.0:
				push_error("Edric's cloth needs a fitted bind for " + bone)
				quit(1)
				return
			bone_ids.push_back(binds[bone])
			weights.push_back(float(v[4][k]) / total)
	var faces := PackedInt32Array()
	for tri: Array in pattern.triangles:
		var a := int(tri[0])
		var b := int(tri[1])
		var c := int(tri[2])
		var clockwise := (points[b]-points[a]).cross(points[c]-points[a]).dot(normals[a]+normals[b]+normals[c]) < 0.0
		faces.append_array(PackedInt32Array([a,b,c] if clockwise else [a,c,b]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = texcoords
	arrays[Mesh.ARRAY_BONES] = bone_ids
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.resource_name = "Edric — fitted court broadcloth"
	mesh.surface_set_name(0,"Pressed front returns, riding skirts and stand collar")
	var cloth := StandardMaterial3D.new()
	cloth.resource_name = "Oxblood wool, pressed charcoal and linen"
	cloth.albedo_texture = _weave()
	cloth.roughness = 0.89
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, cloth)
	var error := ResourceSaver.save(mesh, OUT, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if error != OK:
		push_error(error_string(error))
	quit(0 if error == OK else 1)


func _weave() -> PortableCompressedTexture2D:
	var img := Image.create(512, 1024, false, Image.FORMAT_RGB8)
	for row in 1024:
		var v := (row + 0.5) / 1024.0
		var y := 0.36 + 1.19*clampf((v-0.009)/0.937,0.0,1.0)
		for col in 512:
			var u := (col + 0.5) / 512.0
			var back := u >= 0.5
			var x := 0.38 * clampf((u-(0.509 if back else 0.009))/0.482,0.0,1.0)
			var color := _panel(x, y, back)
			if v >= 0.951:
				color = COAL.lerp(TURN, 0.18 + 0.45*smoothstep(0.96,0.969,v))
				if v > 0.976:
					color = SHADE.lerp(LINEN, smoothstep(0.980,0.986,v))
			# A closely fulled broken twill. Mips merge the separate threads
			# while retaining the broad change from wool to its pressed facing.
			var reversal := 1.0 if posmod(floori(x / 0.0135), 2) == 0 else -1.0
			var diagonal := sin(TAU*(x + reversal*y*0.52)/0.0068)
			var yarn := sin(TAU*y/0.0045)
			var finish := 1.0 + 0.024*diagonal + 0.011*yarn + 0.017*sin(82.0*x + 31.0*y)*sin(17.0*x-61.0*y)
			color *= finish
			color.a = 1
			img.set_pixel(col, row, color)
	img.generate_mipmaps()
	var texture := PortableCompressedTexture2D.new()
	texture.set_keep_compressed_buffer(true)
	texture.create_from_image(img, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	texture.resource_name = "C08 — tailored broadcloth, pressed returns and pick stitches"
	return texture


func _panel(x: float, y: float, back: bool) -> Color:
	var low := 1.0 - smoothstep(0.50,1.11,y)
	var fullness := 0.5 + 0.5*cos(TAU*(x/(0.089 + low*0.036) + 0.11*y))
	var dye := SHADE.lerp(WINE,0.66 + 0.13*fullness - low*0.14*(1.0-fullness))
	if back:
		# The centre-back box pleat opens gently toward the hem.
		var opening := 0.006 + 0.028*low*low
		var crease := 1.0 - smoothstep(0.001,0.004,absf(x-opening))
		dye = dye.darkened(0.26*crease + 0.12*(1.0-smoothstep(opening, opening+0.004, x)))
		return dye
	# Long graphite revers, broadest at the chest and tapering through the belt.
	var breast := smoothstep(1.12,1.42,y)
	var width := 0.026 + 0.032*breast + 0.012*low
	var turn := COAL.lerp(TURN,0.26 + 0.32 * smoothstep(0.002,width,x))
	var face := dye.lerp(turn, 1.0-smoothstep(width-0.0008,width+0.0015,x))
	var cord := 1.0 - smoothstep(0.0004,0.0024,absf(x-width))
	var stitch := (1.0-smoothstep(0.0004,0.00145,absf(x-width+0.005))) * smoothstep(0.31,0.75,sin(TAU*y/0.0084))
	return face.lerp(BINDING, 0.63*cord + 0.42*stitch)
