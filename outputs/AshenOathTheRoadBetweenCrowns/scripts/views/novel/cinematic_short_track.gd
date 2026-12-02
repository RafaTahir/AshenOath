extends RefCounted

const Terrain = preload("res://scripts/core/wychwood_ground_geometry.gd")
const MUD_TEXTURE = preload("res://assets_external/textures/runtime/wet_mud_albedo.jpg")
# Positive Z is up the south bank. The feet approach the river, heel to toe.
const FOOTSTEPS: Array[Vector2] = [
	Vector2(-0.14, 0.92), Vector2(0.013, 0.64),
	Vector2(-0.092, 0.37), Vector2(0.052, 0.094)
]
const COLUMNS := 38
const ROWS := 76
static var _bank_mesh: ArrayMesh

static func dress(layer: Node, root: Node3D) -> void:
	var zone := layer.game.zone_root as Node3D
	var river := zone.get_node_or_null("LivingRiverSection") as Node3D
	var bank := MeshInstance3D.new()
	bank.name = "WetGroundAtTheLastPrint"
	if _bank_mesh == null: _bank_mesh = _make_bank()
	bank.mesh = _bank_mesh
	root.add_child(bank)
	# The interaction stands back on dry ground. Put the marks on the actual
	# south shore so water in both frames belongs to the running river.
	var shore := zone if river == null else river
	var center := 0.0 if river == null else float(river.get_meta("river_center_z", 0.0))
	var span := Terrain.RIVER_SPAN if river == null else float(river.get_meta("river_span", Terrain.RIVER_SPAN))
	bank.global_transform = shore.global_transform
	bank.global_position = shore.to_global(Vector3(shore.to_local(root.global_position).x, 0, center + span * 0.5))
	_mark(bank, "SmallHeels", Vector3(-0.035, 0.068, 0.43))
	_mark(bank, "LastHeel", Vector3(FOOTSTEPS.back().x, 0.044, 0.104))

static func _mark(bank: Node3D, label: String, at: Vector3) -> void:
	var mark := Marker3D.new()
	mark.name = label
	bank.add_child(mark)
	mark.position = at

static func _make_bank() -> ArrayMesh:
	var clay := StandardMaterial3D.new()
	clay.albedo_texture = MUD_TEXTURE
	clay.vertex_color_use_as_albedo = true
	clay.roughness = 0.81
	var earth := SurfaceTool.new()
	earth.begin(Mesh.PRIMITIVE_TRIANGLES)
	earth.set_material(clay)
	for row in range(ROWS + 1):
		var v := float(row) / ROWS
		var z := lerpf(-0.13, 1.16, v)
		for col in range(COLUMNS + 1):
			var u := 2.0 * col / COLUMNS - 1.0
			var x := u * (0.33 + 0.038 * sin(z * 7.4)) + 0.019 * sin(z * 9.0)
			var floor_height := lerpf(-0.278, 0.064, smoothstep(-0.11, 0.025, z))
			floor_height += 0.021 * smoothstep(0.07, 0.91, z)
			floor_height += 0.004 * sin(x * 24.0 + z * 9.0) * cos(z * 17.0)
			# Feather the clay down into the existing textured bank.
			floor_height -= 0.16 * maxf(smoothstep(0.64, 1.0, absf(u)), smoothstep(0.96, 1.16, z))
			var impression := _sole_impression(Vector2(x, z))
			var shade := 0.61 - 0.24 * impression.x + 0.09 * impression.y
			earth.set_color(Color(shade, shade * 0.94, shade * 0.83))
			earth.set_uv(Vector2(x, z) * 0.22)
			earth.add_vertex(Vector3(x, floor_height - 0.028 * impression.x + 0.010 * impression.y, z))
	for row in ROWS:
		for col in COLUMNS:
			var a := row * (COLUMNS + 1) + col
			var b := a + COLUMNS + 1
			for vertex: int in [a, a + 1, b, a + 1, b + 1, b]: earth.add_index(vertex)
	earth.generate_normals()
	return earth.commit()

# X holds the hollow, Y the raised lip. A separate heel and the narrower
# instep give the small shoes a direction even in a motionless frame.
static func _sole_impression(point: Vector2) -> Vector2:
	var stamp := Vector2.ZERO
	for i in FOOTSTEPS.size():
		var left := -1.0 if i % 2 == 0 else 1.0
		var p := (point - FOOTSTEPS[i]).rotated(left * 0.13)
		if absf(p.x) > 0.073 or absf(p.y) > 0.135: continue
		var heel := ((p - Vector2(0, 0.058)) / Vector2(0.034, 0.034)).length()
		var ball := ((p - Vector2(0, -0.040)) / Vector2(0.045, 0.062)).length()
		var waist := ((p - Vector2(left * 0.013, 0.008)) / Vector2(0.021, 0.036)).length()
		var edge := minf(heel, minf(ball, waist))
		stamp.x = maxf(stamp.x, 1.0 - smoothstep(0.66, 1.0, edge))
		stamp.y = maxf(stamp.y, (1.0 - smoothstep(0.08, 0.30, absf(edge - 1.09))) * (0.68 + 0.32 * sin(70.0 * p.y)))
	return stamp
