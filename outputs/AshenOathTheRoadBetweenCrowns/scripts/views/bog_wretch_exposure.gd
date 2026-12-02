extends RefCounted

## Change the two named surfaces on the M03 rig. Neither a health phase nor
## a damage flash is an exposure receipt. The replacement uses the same skin.
const OPEN_BINDINGS := "OpenedPeatBindings"
const AMBER := "m03_opaqueambercore"
const ROOTS := "m03_peatrootligature"
const AMBER_SHADER := preload("res://shaders/bog_memory_amber.gdshader")
static var _invisible: StandardMaterial3D

static func show_core(enemy: Node3D, dropped: bool = false) -> void:
	if not is_instance_valid(enemy) or str(enemy.enemy_id) != "bog_wretch" or not is_instance_valid(enemy.visual_root): return
	for body: MeshInstance3D in enemy.visual_root.find_children("*", "MeshInstance3D", true, false):
		if body.name == OPEN_BINDINGS:
			if dropped: body.hide()
			continue
		var mesh := body.mesh as ArrayMesh
		if mesh == null: continue
		for surface in mesh.get_surface_count():
			var source := mesh.surface_get_material(surface)
			var identity := (mesh.surface_get_name(surface) + " " + (str(source.resource_name) if source != null else "")).to_lower()
			if AMBER in identity:
				if dropped:
					body.set_surface_override_material(surface, _hidden_material())
				else:
					_reveal_amber(body, surface)
			elif ROOTS in identity:
				if dropped:
					body.set_surface_override_material(surface, _hidden_material())
				elif not body.has_node(OPEN_BINDINGS):
					_part_roots(body, mesh, surface, enemy.animation_driver)

static func _reveal_amber(body: MeshInstance3D, surface: int) -> void:
	var old := body.get_active_material(surface)
	if old == null or old.resource_name == "ExposedBogAmber": return
	var exposed: Material
	if old is ShaderMaterial and old.shader == AMBER_SHADER:
		var amber := old.duplicate() as ShaderMaterial
		amber.set_shader_parameter("exposure_light", 0.70)
		exposed = amber
	elif old is BaseMaterial3D:
		var native := old.duplicate() as BaseMaterial3D
		native.emission_enabled = true
		native.emission = Color("#e3a146")
		native.emission_energy_multiplier = 0.70
		exposed = native
	else:
		return
	exposed.resource_name = "ExposedBogAmber"
	body.set_surface_override_material(surface, exposed)

static func _hidden_material() -> StandardMaterial3D:
	if _invisible == null:
		_invisible = StandardMaterial3D.new()
		_invisible.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_invisible.albedo_color = Color.TRANSPARENT
	return _invisible

static func _part_roots(body: MeshInstance3D, mesh: ArrayMesh, surface: int, driver: Node) -> void:
	if not is_instance_valid(driver) or not is_instance_valid(driver.skeleton): return
	var arrays := mesh.surface_get_arrays(surface)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if points.is_empty(): return
	var material := body.get_active_material(surface)
	var indices := PackedInt32Array()
	if arrays[Mesh.ARRAY_INDEX] != null: indices = arrays[Mesh.ARRAY_INDEX]
	if indices.is_empty():
		for i in points.size(): indices.append(i)
	# M03's small chest ligatures cross an amber face 13 cm wide. Release the
	# crossing bark and spread its remaining ends; no other hide is redrawn.
	var edges := PackedInt32Array()
	for i in range(0, indices.size() - 2, 3):
		var mid_x := (points[indices[i]].x + points[indices[i + 1]].x + points[indices[i + 2]].x) / 3.0
		if absf(mid_x) < 0.023: continue
		edges.append(indices[i])
		edges.append(indices[i + 1])
		edges.append(indices[i + 2])
	var parted := MeshInstance3D.new()
	parted.name = OPEN_BINDINGS
	body.add_child(parted)
	if not edges.is_empty():
		for i in points.size():
			var point := points[i]
			point.x += signf(point.x) * 0.028
			point.y -= 0.012
			points[i] = point
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_INDEX] = edges
		for custom in range(Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM3 + 1): arrays[custom] = null
		var opened := ArrayMesh.new()
		var flags := mesh.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		opened.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		opened.surface_set_material(0, material)
		parted.mesh = opened
		parted.skin = body.skin
		parted.skeleton = parted.get_path_to(driver.skeleton)
		parted.custom_aabb = mesh.get_aabb()
		parted.layers = body.layers
	body.set_surface_override_material(surface, _hidden_material())
