extends Node3D

const Shutter = preload("res://scripts/builders/novel/flour_store_shutter.gd")
const Woodwork = preload("res://scripts/prop_craft_geometry.gd")
const Held = preload("res://scripts/held_prop_geometry.gd")
const EYE := Vector3(-0.26, 2.53, 1.00)
const FOCUS := Vector3(0.59, 2.25, -1.04)
const SILT := Color("#e1d9c1")

## All positions are in the authored house, underneath its front roof planes.
## Only the optional inspection needs interior faces on the exterior house kit.
static func fit(house: Node3D, shutter: Shutter) -> Node3D:
	if not is_instance_valid(house) or not is_instance_valid(shutter) or shutter.get_parent() != house: return null
	var shell := house.get_node_or_null("AuthoredHouse") as MeshInstance3D
	if shell == null or shell.mesh == null or not shell.is_visible_in_tree() or not shutter.is_visible_in_tree(): return null
	if not is_instance_valid(shutter.sash) or house.has_node("FlourStoreLoftInterior"): return null
	var bounds := shell.transform * shell.mesh.get_aabb()
	if not bounds.has_point(EYE) or not bounds.has_point(FOCUS): return null
	var gap := shutter.sash.position.x
	if not (is_equal_approx(gap, Shutter.OPEN_GAP) or is_equal_approx(gap, Shutter.FINGER_GAP)): return null
	var room := new()
	room.name = "FlourStoreLoftInterior"
	house.add_child(room)
	room._line_room()
	room._bed()
	room._sill(shutter.position, gap)
	room._mark("BedAndSill", FOCUS)
	room._mark("InteriorEye", EYE)
	return room

func _line_room() -> void:
	var plaster := Woodwork.material(Color("#aa9b83"), "plaster")
	var pine := Woodwork.material(Color("#877058"))
	var board := Woodwork.material(Color("#79624d"))
	for i in 10:
		_box("Floorboard", Vector3(-1.80 + i * 0.40, 1.78, 0), Vector3(0.395, 0.055, 3.19), pine if i % 3 == 0 else board)
	var front := SurfaceTool.new()
	front.begin(Mesh.PRIMITIVE_TRIANGLES)
	var left := Vector3(-2, 2.15, -1.57)
	var right := Vector3(2, 2.15, -1.57)
	var sill_left := Vector3(left.x, 1.78, left.z)
	var sill_right := Vector3(right.x, 1.78, right.z)
	for vertex: Vector3 in [sill_left, left, right, sill_left, right, sill_right, left, Vector3(0, 3.18, -1.57), right]:
		front.set_normal(Vector3.BACK)
		front.add_vertex(vertex)
	_mesh("InnerGable", front.commit(), Vector3.ZERO, plaster)
	for side in [-1.0, 1.0]:
		var slope := _box("RoofLining", Vector3(side * 1.00, 2.665, 0), Vector3(2.25, 0.040, 3.19), board)
		slope.rotation.z = side * atan2(-1.03, 2.0)
		_box("Eaves", Vector3(side * 1.985, 1.96, 0), Vector3(0.035, 0.39, 3.19), plaster)
	_box("GablePost", Vector3(-0.02, 2.48, -1.53), Vector3(0.076, 1.38, 0.060), board)
	# A short-range, shadowless bounce keeps the folded cloth legible at night.
	var bounce := OmniLight3D.new()
	bounce.name = "WindowBounce"
	bounce.light_color = Color("#e0d3bb")
	bounce.light_energy = 0.76
	bounce.omni_range = 2.70
	bounce.shadow_enabled = false
	bounce.position = Vector3(0.25, 2.65, -0.81)
	add_child(bounce)

func _bed() -> void:
	var wood := Woodwork.material(Color("#694d39"))
	var ticking := Woodwork.material(Color("#c1b398"), "cloth")
	var wool := Woodwork.material(Color("#727e79"), "cloth")
	var fold := Woodwork.material(Color("#839087"), "cloth")
	_box("Bedframe", Vector3(0.64, 1.91, -0.57), Vector3(0.81, 0.105, 1.78), wood)
	for x in [0.29, 0.99]:
		for z in [-1.40, 0.23]:
			_box("BedFoot", Vector3(x, 1.86, z), Vector3(0.070, 0.12, 0.070), wood)
	_box("Mattress", Vector3(0.64, 2.014, -0.57), Vector3(0.77, 0.13, 1.73), ticking)
	var pillow := _box("Bolster", Vector3(0.64, 2.115, -1.26), Vector3(0.61, 0.105, 0.25), ticking)
	pillow.rotation.y = 0.035
	_box("SpareBlanket", Vector3(0.62, 2.115, -0.67), Vector3(0.72, 0.078, 0.43), wool)
	var flap := _mesh("WoolFold", Held.cloth(), Vector3(0.64, 2.159, -0.68), fold)
	flap.rotation = Vector3(-PI / 2.0, 0.025, 0)
	flap.scale = Vector3(2.97, 1.56, 0.50)
	_box("WovenHem", Vector3(0.62, 2.151, -0.49), Vector3(0.69, 0.009, 0.014), ticking)

func _sill(window: Vector3, gap: float) -> void:
	# The outer boards and cord stay on their original hinges. On this side of
	# the plaster wall we see the inner reveal and the same opening past it.
	var wood := Woodwork.material(Color("#6f5641"))
	var recess := Woodwork.material(Color("#493e34"))
	var face := Vector3(window.x, window.y, -1.540)
	_box("InnerReveal", face, Vector3(0.57, 0.33, 0.024), recess)
	for side in [-1.0, 1.0]:
		_box("InnerJamb", face + Vector3(side * 0.304, 0, 0.023), Vector3(0.047, 0.366, 0.085), wood)
	_box("Lintel", face + Vector3(0, 0.182, 0.023), Vector3(0.65, 0.046, 0.085), wood)
	_box("Sill", face + Vector3(0, -0.188, 0.046), Vector3(0.71, 0.047, 0.16), wood)
	var light := StandardMaterial3D.new()
	light.albedo_color = Color("#cec0a0")
	light.emission_enabled = true
	light.emission = Color("#c5b291")
	light.emission_energy_multiplier = 0.43
	_box("LightBetweenShutters", face + Vector3(gap * 0.5, 0, 0.018), Vector3(gap, 0.316, 0.006), light)
	var spill := StandardMaterial3D.new()
	spill.albedo_color = Color(0.91, 0.85, 0.71, 0.27)
	spill.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var trace := _box("LightOnTheSill", face + Vector3(gap * 0.5, -0.1640, 0.059), Vector3(gap, 0.0006, 0.091), spill)
	trace.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flour(face + Vector3(0, -0.162, 0.062))

func _flour(at: Vector3) -> void:
	# Static soft-edged smudges carry the same detail with motion reduced.
	var flour := StandardMaterial3D.new()
	flour.vertex_color_use_as_albedo = true
	flour.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flour.cull_mode = BaseMaterial3D.CULL_DISABLED
	flour.roughness = 1.0
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for patch: Vector4 in [Vector4(-0.20, 0.018, 0.080, 0.025), Vector4(-0.095, 0.023, 0.053, 0.018),
			Vector4(0.11, 0.012, 0.096, 0.030), Vector4(0.23, -0.007, 0.055, 0.019)]:
		for i in 9:
			for index in [-1, i, (i + 1) % 9]:
				var vertex := Vector3(patch.x, 0, patch.y)
				var tint := SILT
				tint.a = 0.60 if index < 0 else 0.0
				if index >= 0:
					var angle := TAU * float(index) / 9.0
					vertex += Vector3(cos(angle) * patch.z, 0, sin(angle) * patch.w)
				surface.set_normal(Vector3.UP)
				surface.set_color(tint)
				surface.add_vertex(vertex)
	var dust := _mesh("FlourOnTheSill", surface.commit(), at, flour)
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _mark(title: String, at: Vector3) -> void:
	var mark := Marker3D.new()
	mark.name = title
	mark.position = at
	add_child(mark)

func _box(title: String, at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	return _mesh(title, Woodwork.box(size), at, material)

func _mesh(title: String, mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = title
	part.mesh = mesh
	part.material_override = material
	part.position = at
	add_child(part, true)
	return part
