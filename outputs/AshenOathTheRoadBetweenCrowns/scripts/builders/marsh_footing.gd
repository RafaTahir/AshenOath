extends RefCounted

const ORIGIN := Vector3(-3.70, 0.0, 7.35)
const OUTLINE := [
	Vector2(-0.88, -0.43), Vector2(-0.31, -0.73), Vector2(0.57, -0.60), Vector2(0.92, -0.14),
	Vector2(0.83, 0.40), Vector2(0.26, 0.71), Vector2(-0.47, 0.58), Vector2(-0.88, 0.18)
]
const MUD := Color(0.25, 0.22, 0.16)
const EDGE := Color(0.49, 0.50, 0.42)
const WORN := Color(0.86, 0.85, 0.71)

static func build(context: ZoneBuildContext) -> void:
	var stone := StaticBody3D.new()
	stone.name = "PaleMooringStone"
	stone.position = ORIGIN
	stone.collision_layer = 1
	stone.collision_mask = 0
	classify(context,stone,"stone")
	context.add_node(stone)

	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hull := PackedVector3Array()
	for i in OUTLINE.size():
		var next := (i + 1) % OUTLINE.size()
		var foot := _point(i, 1.0, -0.018)
		var lip := _point(i, 0.85, 0.085)
		var flat := _point(i, 0.56, 0.104)
		var next_foot := _point(next, 1.0, -0.018)
		var next_lip := _point(next, 0.85, 0.085)
		var next_flat := _point(next, 0.56, 0.104)
		_quad(surface, lip, foot, next_foot, next_lip, EDGE, MUD)
		_quad(surface, flat, lip, next_lip, next_flat, WORN, EDGE)
		_vertex(surface, Vector3(0.0, 0.104, 0.0), WORN)
		_vertex(surface, flat, WORN)
		_vertex(surface, next_flat, WORN)
		hull.append_array(PackedVector3Array([foot, lip, flat]))
	# Two transfers of clay sit on the stone itself, left by heels going toward the mooring.
	_heel_mark(surface, Vector2(-0.20, 0.11), -0.18, 0.82)
	_heel_mark(surface, Vector2(0.14, -0.14), 0.12, 0.62)
	surface.generate_normals()
	surface.index()
	var visual := MeshInstance3D.new()
	visual.name = "BootWornStone"
	visual.mesh = surface.commit()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.80
	visual.material_override = material
	stone.add_child(visual)

	var shape := ConvexPolygonShape3D.new()
	shape.points = hull
	var solid := CollisionShape3D.new()
	solid.shape = shape
	stone.add_child(solid)
	var worn_face := Marker3D.new()
	worn_face.name = "LifeAttention_PaleStone"
	worn_face.position.y = 0.104
	context.construction_host().write_construction_tag(worn_face,"attention_anchor","mooring_stone")
	context.construction_host().write_construction_tag(worn_face,"geometry_verified",true)
	visual.add_child(worn_face)

static func _heel_mark(surface: SurfaceTool, center: Vector2, angle: float, amount: float) -> void:
	var stain := WORN.lerp(MUD, amount)
	for section in 6:
		var strips: Array[Vector3] = []
		for index in [section, section + 1]:
			var t := float(index) / 6.0
			var arc := lerpf(0.14, PI - 0.38, t)
			var outer := Vector2(cos(arc) * 0.102, sin(arc) * 0.14)
			var thickness := 0.045 + 0.17 * sin(PI * t)
			for edge: Vector2 in [outer * (1.0 - thickness), outer]:
				var spot := center + edge.rotated(angle)
				strips.append(Vector3(spot.x, 0.106, spot.y))
		_quad(surface, strips[0], strips[1], strips[3], strips[2], stain, stain.lightened(0.09))

static func _point(index: int, radius: float, height: float) -> Vector3:
	var edge: Vector2 = OUTLINE[index]
	return Vector3(edge.x * radius, height, edge.y * radius)

static func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, inner: Color, outer: Color) -> void:
	_vertex(surface, a, inner)
	_vertex(surface, b, outer)
	_vertex(surface, c, outer)
	_vertex(surface, a, inner)
	_vertex(surface, c, outer)
	_vertex(surface, d, inner)

static func _vertex(surface: SurfaceTool, point: Vector3, color: Color) -> void:
	surface.set_color(color)
	surface.add_vertex(point)

## The mill threshold and pale mooring stone both support grounded actors.
static func classify(context: ZoneBuildContext, body: StaticBody3D, surface: String) -> void:
	var host:=context.construction_host()
	host.write_construction_tag(body,"walkable_support",true)
	host.write_construction_tag(body,"footstep_surface",surface)
	host.write_construction_tag(body,"impact_surface",surface)
