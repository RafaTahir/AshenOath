extends Node3D

const Carriers = preload("res://scripts/views/greyfen_household_baskets.gd")
const RADIUS := 0.112
const FLOOR_RADIUS := RADIUS * 0.91
const CENTERS := [Vector3(-0.205, 0.132, -0.053), Vector3(0.008, 0.139, -0.089),
	Vector3(0.206, 0.136, -0.029), Vector3(-0.108, 0.172, 0.105), Vector3(0.109, 0.195, 0.108)]

static var _head_mesh: ArrayMesh
var basket: Node3D
var heads: Array[MeshInstance3D] = []


static func dress(station: Node3D):
	var load_piece = new()
	load_piece.name = "Workpiece"
	station.add_child(load_piece)
	load_piece._build()
	return load_piece


func _build() -> void:
	basket = Node3D.new()
	basket.name = "GateProduceBasket"
	add_child(basket)
	var wicker := Carriers.make_carrier(basket, "Cabbage")
	wicker.scale = Vector3.ONE * 1.49
	if _head_mesh == null: _head_mesh = _make_head()
	for i in CENTERS.size():
		var head := MeshInstance3D.new()
		head.name = "Cabbage%d" % (i + 1)
		head.mesh = _head_mesh
		head.position = CENTERS[i]
		head.rotation = Vector3(0.17 * (i - 2), 1.79 * i, -0.11 * (i % 3))
		basket.add_child(head)
		heads.append(head)


## Pale ribs and curled darker leaf edges make the turn visible even at the
## game's ordinary shoulder camera distance. All five heads share one mesh.
static func _make_head() -> ArrayMesh:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.87
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	for row in 11:
		for col in 24:
			for corner: Vector2i in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,0),Vector2i(1,1),Vector2i(0,1)]:
				var angle := TAU * float(col + corner.x) / 24.0
				var lat := PI * (float(row + corner.y) / 11.0 - 0.5)
				var normal := Vector3(cos(angle) * cos(lat), sin(lat), sin(angle) * cos(lat))
				var tint := Color("#506b42").lerp(Color("#c0cf82"), smoothstep(-0.8, 0.96, normal.y))
				_vertex(surface, normal, RADIUS * 0.94, tint)
	for leaf in 7:
		for row in 7:
			for col in 8:
				for corner: Vector2i in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,0),Vector2i(1,1),Vector2i(0,1)]:
					var across := float(col + corner.x) / 4.0 - 1.0
					var up := float(row + corner.y) / 7.0
					var spread := 0.23 + 0.46 * sin(up * 2.14)
					var angle := 2.39996 * leaf + across * spread + 0.19 * up
					var tip := 0.55 + 0.12 * (leaf % 3) - 0.37 * absf(across) + 0.034 * cos(across * 13.0 + leaf)
					var lat := lerpf(-1.34, tip, up)
					var normal := Vector3(cos(angle) * cos(lat), sin(lat), sin(angle) * cos(lat))
					var rib := 1.0 - smoothstep(0.0, lerpf(0.25, 0.14, up), absf(across))
					var lip := smoothstep(0.75, 1.0, up) * (0.60 + 0.40 * cos(11.0 * across))
					var tint := Color("#516d43").lerp(Color("#8faa67"), up + 0.035 * (leaf % 3))
					tint = tint.lerp(Color("#c6cf91"), rib * (0.77 - 0.42 * up))
					_vertex(surface, normal, RADIUS * (0.977 + 0.006 * leaf + 0.018 * rib + 0.036 * lip), tint)
	surface.index()
	return surface.commit()


static func _vertex(surface: SurfaceTool, normal: Vector3, radius: float, tint: Color) -> void:
	surface.set_normal(normal)
	surface.set_color(tint)
	surface.add_vertex(normal * Vector3(1.025, 0.91, 0.98) * radius)
