extends SceneTree

## Cook only the garment from its editable pattern. Body aliases, face morphs
## and animation libraries belong to the original prepared C02.
const ASSET := "res://assets/characters/rook_cart_coat.res"
const SOURCE := "rook|res://assets_external/design_pack_v1/humans/C02_Rook.glb"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		quit(1)
		return
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var donor: Node = load(catalog[SOURCE].path).instantiate()
	var body := donor.find_child("C02_MotionFittedAssembly", true, false) as MeshInstance3D
	if body == null or body.skin == null:
		donor.free()
		quit(1)
		return
	var pattern: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var slots := {}
	for bind in body.skin.get_bind_count():
		slots[str(body.skin.get_bind_name(bind))] = bind
	donor.free()
	var bones_by_vertex: Array[PackedInt32Array] = []
	var weights_by_vertex: Array[PackedFloat32Array] = []
	for weights: Array in pattern.skin:
		var bones := PackedInt32Array([0, 0, 0, 0])
		var amounts := PackedFloat32Array([0., 0., 0., 0.])
		for i in weights.size():
			var name: String = pattern.joints[int(weights[i][0])]
			if not slots.has(name):
				push_error("Rook's coat requires a missing bind, " + name)
				quit(1)
				return
			bones[i] = slots[name]
			amounts[i] = weights[i][1]
		bones_by_vertex.append(bones)
		weights_by_vertex.append(amounts)
	var fabric := StandardMaterial3D.new()
	fabric.resource_name = "Reed wool, faded linen and darned seams"
	fabric.vertex_color_use_as_albedo = true
	fabric.vertex_color_is_srgb = true
	fabric.roughness = 0.94
	fabric.albedo_texture = weave()
	fabric.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	fabric.cull_mode = BaseMaterial3D.CULL_DISABLED
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(fabric)
	for i in pattern.triangles.size():
		var patch: Array = pattern.triangles[i]
		var shade: Array = pattern.colors[i]
		var dye := Color8(int(shade[0]), int(shade[1]), int(shade[2]))
		for corner: int in [0, 2, 1]:
			var idx := int(patch[corner])
			var p: Array = pattern.positions[idx]
			var n: Array = pattern.normals[idx]
			var uv: Array = pattern.uv[idx]
			surface.set_bones(bones_by_vertex[idx])
			surface.set_weights(weights_by_vertex[idx])
			surface.set_normal(Vector3(n[0],n[1],n[2]).normalized())
			surface.set_color(dye)
			surface.set_uv(Vector2(uv[0],uv[1]))
			surface.add_vertex(Vector3(p[0],p[1],p[2]))
	surface.index()
	var mesh := surface.commit()
	mesh.resource_name = "Rook's short cart coat"
	mesh.surface_set_name(0,"Cut wool, linen and loading shoulder")
	var err := ResourceSaver.save(mesh, ASSET, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if err != OK: push_error("Could not write Rook's coat, " + error_string(err))
	quit(0 if err == OK else 1)


func weave() -> ImageTexture:
	# A small repeating cloth weave disappears into its mips at village distance.
	# The cut and colour of the panels carry the design beyond that point.
	var cloth := Image.create(64,64,false,Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var warp := sin(TAU * x / 4.0)
			var weft := cos(TAU * y / 4.0)
			var crossing := posmod(floori(float(x) / 4.0) + floori(float(y) / 4.0), 2)
			var thread := warp * 0.040 + weft * 0.018 if crossing == 0 else weft * 0.037 + warp * 0.016
			var dyed := 0.898 + thread + 0.030 * sin(TAU * (x + y) / 32.0) + 0.010 * sin(TAU * (x - 2*y) / 16.0)
			cloth.set_pixel(x,y,Color(dyed,dyed,dyed))
	cloth.generate_mipmaps()
	var texture := ImageTexture.create_from_image(cloth)
	texture.resource_name = "Reed yarn weave"
	return texture
