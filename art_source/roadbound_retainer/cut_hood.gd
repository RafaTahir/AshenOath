extends RefCounted
## Open-front wool hood on the retained human Deserter. Each horizontal
## cutting station runs from one cheek, around the back, to the other cheek.
const N := 40
# height, width radius, depth radius, depth center, opening half angle (radians).
const CUT := [
	[1.305, .307, .198, -.013, .095], [1.322, .306, .198, -.013, .095],
	[1.387, .311, .190, -.015, .13], [1.442, .300, .181, -.018, .17],
	[1.488, .266, .168, -.024, .19], [1.535, .179, .150, -.016, .22],
	[1.573, .137, .144, -.007, .39], [1.608, .129, .149, -.002, .65],
	[1.658, .137, .152, -.003, .73], [1.718, .138, .154, -.008, .70],
	[1.758, .129, .151, -.008, .55], [1.785, .119, .151, -.013, .25],
	[1.793, .116, .149, -.012, .00], [1.818, .100, .142, -.023, .00],
	[1.839, .073, .110, -.042, .00], [1.850, .047, .067, -.077, .00],
	[1.845, .006, .008, -.118, .00],
]

static func cut(out: ArrayMesh, skin: Skin, to_native: Transform3D) -> bool:
	var bind := {}
	for i in skin.get_bind_count(): bind[str(skin.get_bind_name(i))] = i
	for x: String in ["Head", "neck_01", "spine_03", "clavicle_l", "clavicle_r"]:
		if not bind.has(x): return false
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var left_lip := PackedVector3Array()
	var right_lip := PackedVector3Array()
	for row: int in CUT.size():
		var ring: Array = CUT[row]
		for j in N + 1:
			var t := float(j) / N
			var theta := lerpf(float(ring[4]), TAU - float(ring[4]), t)
			var pos := _cut_point(ring, theta)
			if row <= 12 and j == 0: left_lip.append(pos)
			if row <= 12 and j == N: right_lip.append(pos)
			var next_row: Array = CUT[mini(row + 1, CUT.size() - 1)]
			var prev_row: Array = CUT[maxi(row - 1, 0)]
			var rising := _cut_point(next_row,lerpf(float(next_row[4]),TAU-float(next_row[4]),t))- _cut_point(prev_row,lerpf(float(prev_row[4]),TAU-float(prev_row[4]),t))
			var around := _cut_point(ring, theta + .007) - _cut_point(ring, theta - .007)
			# Increasing angle moves toward +X at the face. The outside at
			# the front of the hood faces +Z in the Deserter's bind frame.
			var normal := around.cross(rising).normalized()
			var ridge := 0.50 + 0.50 * sin(theta * 6.0 + 0.62 + pos.y * 2.2)
			var wool := Color("#887752").lerp(Color("#aa956e"), ridge * .43)
			if row == 0: wool = Color("#594b3a")
			if row == 1: wool = Color("#937c55")
			_vertex(surface, pos, normal, wool, Vector2(t * 9.0, (pos.y - 1.3) * 9.0), bind, to_native)
	var shape := surface.commit_to_arrays()
	var fine := _rings(1)
	shape[Mesh.ARRAY_INDEX] = fine
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, shape, [], {0.016:_rings(2), 0.055:_rings(4)})
	var mat := StandardMaterial3D.new()
	mat.resource_name = "Road wool, turned edge and dry linen stitching"
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.95
	mat.albedo_texture = _cloth()
	out.surface_set_material(out.get_surface_count()-1, mat)
	out.surface_set_name(out.get_surface_count()-1, "ShoulderHood")
	# A continuous turned facing gives the aperture a readable thickness,
	# while the forehead, cheekbones and mouth are plainly visible inside.
	var facing := SurfaceTool.new()
	facing.begin(Mesh.PRIMITIVE_TRIANGLES)
	right_lip.reverse()
	left_lip.append_array(right_lip.slice(1))
	_welt(facing, left_lip, bind, to_native)
	facing.set_material(mat)
	facing.commit(out)
	out.surface_set_name(out.get_surface_count()-1, "HoodFacing")
	return true

static func _cut_point(ring: Array, theta: float) -> Vector3:
	var y := float(ring[0])
	var cape := 1.0 - smoothstep(1.34, 1.62, y)
	var sides := pow(absf(sin(theta)), 1.8)
	var fold := 1.0 + (0.024 + 0.045 * cape) * sin(6.0 * theta + 0.62 + 2.2*y)
	var dx := sin(theta) * float(ring[1]) * fold
	var dz := cos(theta) * float(ring[2]) * fold + float(ring[3])
	var drape := sides * cape * (0.083 + (0.009 if dx > 0 else -0.015)) - 0.014 * cape * cos(theta)
	return Vector3(dx, y + drape, dz)

static func _rings(step: int) -> PackedInt32Array:
	var result := PackedInt32Array()
	for row in CUT.size() - 1:
		for j in range(0,N,step):
			var a := row * (N + 1) + j
			var b := a + step
			var c := a + N + 1
			var d := b + N + 1
			result.append_array(PackedInt32Array([a,c,b,b,c,d]))
	return result

static func _vertex(st: SurfaceTool, v: Vector3, n: Vector3, color: Color, uv: Vector2, bind: Dictionary, fit: Transform3D) -> void:
	var head := smoothstep(1.54, 1.65, v.y)
	var collar := (1.0-head) * smoothstep(1.48,1.61,v.y)
	var shoulder := (1.0-head-collar) * smoothstep(.075,.30,absf(v.x)) * .88
	st.set_bones(PackedInt32Array([bind.Head,bind.neck_01,bind.spine_03,bind["clavicle_l" if v.x > 0.0 else "clavicle_r"]]))
	st.set_weights(PackedFloat32Array([head,collar,maxf(0.0,1.0-head-collar-shoulder),shoulder]))
	st.set_color(color)
	st.set_uv(uv)
	st.set_normal((fit.basis * n).normalized())
	st.add_vertex(fit * v)

static func _welt(st: SurfaceTool, path: PackedVector3Array, bind: Dictionary, fit: Transform3D) -> void:
	const SIDES := 8
	for i in path.size():
		var position := path[i]
		var along := path[mini(i+1,path.size()-1)] - path[maxi(i-1,0)]
		along = along.normalized()
		var forward := Vector3.FORWARD.slide(along).normalized()
		var side := along.cross(forward).normalized()
		for j in SIDES:
			var t := TAU * float(j) / SIDES
			var n := cos(t)*forward + sin(t)*side
			_vertex(st, position+n*.0058, n, Color("#b29972") if j in [0,1,7] else Color("#736048"), Vector2(float(j)/SIDES, i*.24), bind, fit)
	for i in path.size()-1:
		for j in SIDES:
			var a := i*SIDES+j
			var b := i*SIDES+(j+1)%SIDES
			for k: int in [a,a+SIDES,b,b,a+SIDES,b+SIDES]: st.add_index(k)

static func _cloth() -> PortableCompressedTexture2D:
	var image := Image.create_empty(96, 96, false, Image.FORMAT_RGB8)
	for y in 96:
		for x in 96:
			var nap := 0.92 + 0.025 * sin(TAU*float(x+y)/6.0) + 0.024 * cos(TAU*float(2*y-x)/12.0)
			image.set_pixel(x,y,Color(nap,nap,nap))
	image.generate_mipmaps()
	var texture := PortableCompressedTexture2D.new()
	texture.set_keep_compressed_buffer(true)
	texture.create_from_image(image, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	return texture
