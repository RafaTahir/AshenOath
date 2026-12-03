extends SceneTree
## A moving load from the existing opening yard. Invoked by prepare_wagon.py.
const OUT := "res://assets/narrative_props/prologue/brams_departing_wagon.scn"
const YARD := "res://assets/narrative_props/prologue/bram_breakfast_yard.res"
const SHRINE := "res://assets/narrative_props/prologue/shrine_still_life.res"
const TRIM := "res://assets_external/environment/village/T_WoodTrim_"
# Triangle runs from bake_breakfast_yard.gd before its final indexing.
const GROUND_FACES := 18 * 24 * 2 + 105 * 7
const WALL_FACES := 2 * 12 + 43 * 18 + 145
const BARREL_FACES := 20 * (12 + 1 + 6)
const CRATE_FACES := 12 + 6 * 18
var scene_root := Node3D.new()
var cart := Node3D.new()
var axle_z := 0.0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		quit(ERR_INVALID_PARAMETER)
		return
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var original := load(YARD) as ArrayMesh
	var shrine := load(SHRINE) as ArrayMesh
	var wood := _wood_trim()
	if original == null or shrine == null or wood == null:
		quit(ERR_FILE_CANT_READ)
		return
	scene_root.name = "BramsDepartingWagon"
	var backdrop := ArrayMesh.new()
	_copy_surface(original, 0, 0, GROUND_FACES + WALL_FACES, Vector3.ZERO, backdrop)
	_extend_ground(original, backdrop)
	_mesh(scene_root, "Yard", backdrop)
	_marker(scene_root, "Window", Vector3(-1.55, 1.66, -1.74))
	_add(scene_root, "Cart", cart)
	cart.position = Vector3(0.0, -.014 - float(layout.rim_bottom), .58)
	cart.set_meta("wheel_radius", float(layout.rim_radius))
	axle_z = float(layout.axle_z)
	for label: String in ["Bed", "Gate", "LeftWheel", "RightWheel"]:
		var part: Dictionary = layout[label]
		var node := _mesh(cart, label, _wagon(part, wood))
		node.position = _cart_point(_vec(part.origin))
	for key: String in ["seat", "board_edge"]:
		var mark := _marker(cart, "Seat" if key == "seat" else "BoardEdge", _cart_point(_vec(layout[key])))
		print(mark.name, " (cart local) ", mark.position)
	var after_wall := GROUND_FACES + WALL_FACES
	for i in 2:
		var barrel := ArrayMesh.new()
		var base := Vector3(-.93, 0, -.95) if i == 0 else Vector3(-1.51, 0, -1.12)
		_copy_surface(original, 0, after_wall + i * BARREL_FACES, BARREL_FACES, base, barrel)
		var label := "SaltBarrel%d" % (i + 1)
		_freight(label, barrel, layout.cargo[label], 0.)
	var crate := ArrayMesh.new()
	_copy_surface(original, 0, after_wall + 2 * BARREL_FACES, CRATE_FACES, Vector3(1.02,.04,-1.18), crate)
	var box := _freight("IronFittingsCrate", crate, layout.cargo.IronFittingsCrate, PI)
	var bundle := _shrine_feathers(shrine)
	for row in 2:
		for col in 3:
			var feathers := _mesh(box, "BoundShrineFeathers%d" % (1 + row * 3 + col), bundle)
			# Each sits across the existing crate's closed top away from its projecting stiles.
			feathers.position = Vector3((col - 1) * .195 + row * .035, .52 * (.49 + .48),
					(row - .5) * .157 + .015 * (col % 2))
			feathers.rotation.y = -.22 + .18 * col - .12 * row
	_freight("TokenSack", _meal_sack(), layout.cargo.TokenSack, .22)
	var packed := PackedScene.new()
	var error := packed.pack(scene_root)
	if error == OK:
		error = ResourceSaver.save(packed, OUT, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Departure wagon ", error_string(error), " • axle resting at ", cart.position,
			" • rim radius ", layout.rim_radius)
	scene_root.free()
	quit(error)

func _cart_point(point: Vector3) -> Vector3:
	return point - Vector3(0., 0., axle_z)

func _vec(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func _add(parent: Node, label: String, node: Node3D) -> void:
	node.name = label
	parent.add_child(node)
	node.owner = scene_root

func _mesh(parent: Node, label: String, mesh: ArrayMesh) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	_add(parent, label, instance)
	return instance

func _marker(parent: Node, label: String, position: Vector3) -> Marker3D:
	var pin := Marker3D.new()
	_add(parent, label, pin)
	pin.position = position
	return pin

func _wood_trim() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.resource_name = "Greyfen wagon • weathered wood trim"
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_texture = _texture("BaseColor", 768)
	mat.normal_texture = _texture("Normal", 512)
	mat.roughness_texture = _texture("Roughness", 384)
	if mat.albedo_texture == null or mat.normal_texture == null or mat.roughness_texture == null:
		return null
	mat.normal_enabled = true
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	return mat

func _texture(label: String, limit: int) -> PortableCompressedTexture2D:
	var img := Image.load_from_file(TRIM + label + ".png")
	if img == null or img.is_empty():
		return null
	var ratio := minf(1., float(limit) / maxi(img.get_width(), img.get_height()))
	img.resize(maxi(1, roundi(img.get_width() * ratio)), maxi(1, roundi(img.get_height() * ratio)), Image.INTERPOLATE_LANCZOS)
	img.convert(Image.FORMAT_RGB8)
	img.generate_mipmaps(label == "Normal")
	var tex := PortableCompressedTexture2D.new()
	tex.set_keep_compressed_buffer(true)
	tex.create_from_image(img, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY, label == "Normal", .88)
	return tex

func _wagon(part: Dictionary, wood: StandardMaterial3D) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(wood)
	for id: int in part.i:
		var i := id * 3
		var t := id * 2
		st.set_normal(Vector3(part.n[i], part.n[i+1], part.n[i+2]))
		st.set_uv(Vector2(part.uv[t], part.uv[t+1]))
		st.add_vertex(Vector3(part.p[i], part.p[i+1], part.p[i+2]))
	st.generate_tangents()
	st.index()
	return st.commit()

func _copy_surface(source: ArrayMesh, id: int, start: int, count: int, pivot: Vector3, out: ArrayMesh) -> void:
	var data := source.surface_get_arrays(id)
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = data[Mesh.ARRAY_COLOR]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var uv := PackedVector2Array()
	if data[Mesh.ARRAY_TEX_UV] != null:
		uv = data[Mesh.ARRAY_TEX_UV]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(source.surface_get_material(id).duplicate() as Material)
	for i in range(3 * start, 3 * (start + count)):
		var j := indices[i]
		st.set_normal(normals[j])
		st.set_color(colors[j])
		if not uv.is_empty():
			st.set_uv(uv[j])
		st.add_vertex(vertices[j] - pivot)
	st.index()
	st.commit(out)

func _extend_ground(original: ArrayMesh, mesh: ArrayMesh) -> void:
	# Continue the exact original jagged forward edge; the window wall and the
	# back/side limits of the yard remain in their familiar positions.
	var data := original.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var colors: PackedColorArray = data[Mesh.ARRAY_COLOR]
	var last_row := 17 * 24 * 6
	var row := PackedVector3Array()
	for x in 25:
		var corner := last_row + mini(x, 23) * 6 + (2 if x == 24 else 5)
		row.append(points[ids[corner]])
	var rng := RandomNumberGenerator.new()
	rng.seed = 14077
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(original.surface_get_material(0).duplicate() as Material)
	for z in 15:
		var next := PackedVector3Array()
		for x in 25:
			var at := row[x]
			next.append(Vector3(at.x + rng.randf_range(-.012, .012),
					-.014 + rng.randf_range(-.003, .004), at.z + .32 + rng.randf_range(-.014,.014)))
		for x in 24:
			var shade := colors[ids[last_row + x * 6]].lightened(rng.randf_range(.0,.014))
			for p: Vector3 in [row[x], row[x+1], next[x+1], row[x], next[x+1], next[x]]:
				surface.set_color(shade)
				surface.add_vertex(p)
		row = next
	surface.generate_normals()
	surface.index()
	surface.commit(mesh)

func _freight(label: String, mesh: ArrayMesh, support: Dictionary, yaw: float) -> MeshInstance3D:
	var cargo := _mesh(cart, label, mesh)
	var up := _vec(support.normal).normalized()
	var frame := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, yaw)
	var floor_point := _cart_point(_vec(support.point))
	cargo.transform = Transform3D(frame, floor_point - up * mesh.get_aabb().position.y)
	print(label, " cargo center (cart local) ", cargo.transform * mesh.get_aabb().get_center())
	return cargo

func _shrine_feathers(original: ArrayMesh) -> ArrayMesh:
	var shape := original.surface_find_by_name("Feather")
	var binding := original.surface_find_by_name("Thread")
	var data := original.surface_get_arrays(shape)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var bounds := AABB(points[0], Vector3.ZERO)
	for point in points:
		bounds = bounds.expand(point)
	var pivot := bounds.get_center()
	pivot.y = bounds.position.y
	var feather_indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var thread_indices: PackedInt32Array = original.surface_get_arrays(binding)[Mesh.ARRAY_INDEX]
	var bundle := ArrayMesh.new()
	_copy_surface(original, shape, 0, feather_indices.size() / 3, pivot, bundle)
	# The three original dressing-cord turns are the final tubes in the shrine
	# still life. Each has 23 intervals around four-sided thread.
	const TIES := 3 * 23 * 4 * 2
	_copy_surface(original, binding, thread_indices.size() / 3 - TIES, TIES, pivot, bundle)
	return bundle

func _meal_sack() -> ArrayMesh:
	# Only the bag's closed weight is visible. No tokens are scattered or shown.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = .98
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(mat)
	var rings: Array[PackedVector3Array] = []
	var profile := [Vector2(.0,.78),Vector2(.018,1.0),Vector2(.061,.98),Vector2(.113,.77),
			Vector2(.15,.44),Vector2(.178,.17),Vector2(.197,.18),Vector2(.219,.39)]
	for k in profile.size():
		var layer: Vector2 = profile[k]
		var row := PackedVector3Array()
		for j in 32:
			var angle := TAU * j / 32.
			var fold := 1. + (.035 + .10 * k / 7.) * cos(7. * angle + .3 * k) + .045 * sin(3. * angle)
			row.append(Vector3(.143 * cos(angle) * layer.y * fold - .022 * k / 7.,
					layer.x + minf(layer.x, .006) * cos(6. * angle),
					.111 * sin(angle) * layer.y * fold + .012 * k / 7.))
		rings.append(row)
	for k in range(rings.size() - 1):
		for j in 32:
			var nxt := (j + 1) % 32
			var hue := Color("#a59675").darkened(.05 + .052 * (.5 + .5 * cos(7. * TAU * j / 32. + .3 * k)))
			_quad(st, rings[k][j], rings[k][nxt], rings[k+1][nxt], rings[k+1][j], hue)
	for j in 32:
		var nxt := (j + 1) % 32
		for p: Vector3 in [rings[0][nxt], rings[0][j], Vector3.ZERO,
				rings[-1][j], rings[-1][nxt], Vector3(-.023,.203,.013)]:
			st.set_color(Color("#897c62"))
			st.add_vertex(p)
		var a := rings[5][j]
		var b := rings[5][nxt]
		var pull := Vector3(-.016,.0,.009)
		var ap := Vector3((a.x-pull.x)*1.09 + pull.x,a.y,(a.z-pull.z)*1.09 + pull.z)
		var bp := Vector3((b.x-pull.x)*1.09 + pull.x,b.y,(b.z-pull.z)*1.09 + pull.z)
		_quad(st, ap, bp, bp + Vector3.UP * .008, ap + Vector3.UP * .008, Color("#74674d"))
	st.generate_normals()
	st.index()
	return st.commit()

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	for p: Vector3 in [a,b,c,a,c,d]:
		st.set_color(col)
		st.add_vertex(p)
