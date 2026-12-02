extends RefCounted

## Leave the Use point on the open side. The rear plank sits inside the
## refuge wall at z=-5.5, away from the sleeping places and records table.
const SITE_OFFSET := Vector3(0.15, 0.0, -1.05)
const BASE_HEIGHT := 0.075
const WOOD := Color("#67503c")
const END_GRAIN := Color("#80634a")
const STONE := Color("#6f6354")
const WOOL := Color("#716962")
const WET_HEM := Color("#5c5653")

static var materials: Dictionary = {}
static var timber: BoxMesh
static var wool_mesh: ArrayMesh

static func dress(stand: Node3D) -> Node3D:
	var box := Node3D.new()
	box.name = "WarmingBox"
	stand.add_child(box)
	box.position = SITE_OFFSET
	if timber == null:
		timber = BoxMesh.new()
	for i in 3:
		_board(box, Vector3(0.0, 0.038, -0.29 + 0.29 * i), Vector3(1.36, 0.074, 0.282), WOOD)
	for side: float in [-1.0, 1.0]:
		_board(box, Vector3(side * 0.69, 0.111, 0.0), Vector3(0.045, 0.22, 0.92), END_GRAIN)
	_board(box, Vector3(0.0, 0.14, -0.44), Vector3(1.36, 0.21, 0.046), WOOD)
	_board(box, Vector3(0.0, 0.095, 0.44), Vector3(1.36, 0.092, 0.046), END_GRAIN)
	_board(box, Vector3(-0.42, 0.115, -0.17), Vector3(0.43, 0.08, 0.29), STONE)
	var wool := MeshInstance3D.new()
	wool.name = "DampWool"
	if wool_mesh == null:
		wool_mesh = _make_wool()
	wool.mesh = wool_mesh
	box.add_child(wool)
	draw_clear(wool, 0.0)
	return box

static func draw_clear(wool: Node3D, amount: float) -> void:
	# Gather from the exposed front edge. The far end hangs over the left board.
	var lift := smoothstep(0.0, 0.48, amount)
	var lay_down := smoothstep(0.52, 1.0, amount)
	wool.position = Vector3(-0.58 - amount * 0.09, lift * 0.12 - lay_down * 0.26, -amount * 0.10)
	wool.scale = Vector3(1.0 - amount * 0.73, 1.0 - amount * 0.10, 1.0 - amount * 0.30)

static func _board(parent: Node3D, at: Vector3, size: Vector3, colour: Color) -> void:
	var node := MeshInstance3D.new()
	node.mesh = timber
	node.scale = size
	node.position = at
	node.material_override = _material(colour)
	parent.add_child(node)

static func _material(colour: Color) -> StandardMaterial3D:
	if not materials.has(colour):
		var material := StandardMaterial3D.new()
		material.albedo_color = colour
		material.roughness = 0.96
		if colour == WOOL or colour == WET_HEM:
			material.cull_mode = BaseMaterial3D.CULL_DISABLED
		materials[colour] = material
	return materials[colour]

static func _make_wool() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	# The top bends at the lip. Its dark, uneven hem hangs outside the timber.
	var profile := [Vector2(-0.28, 0.36), Vector2(0.13, 0.44),
		Vector2(0.365, 0.405), Vector2(0.455, 0.245), Vector2(0.475, 0.18)]
	var strips := 10
	for band in 2:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_material(_material(WOOL if band == 0 else WET_HEM))
		var first_row := 0 if band == 0 else 3
		var last_row := 3 if band == 0 else 4
		for row in range(first_row, last_row):
			for col in strips:
				for corner: Vector2i in [Vector2i(0,0), Vector2i(1,0), Vector2i(0,1), Vector2i(1,0), Vector2i(1,1), Vector2i(0,1)]:
					var u := float(col + corner.x) / float(strips)
					var section: Vector2 = profile[row + corner.y]
					var ripple := sin(u * TAU * 2.4 + section.x * 1.8)
					surface.add_vertex(Vector3(1.15 * u, section.y + 0.028 * ripple, section.x + 0.012 * ripple))
		surface.generate_normals()
		surface.index()
		surface.commit(mesh)
	return mesh
