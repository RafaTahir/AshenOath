extends MultiMeshInstance3D
## One group of the original modeled arrows. At low stock each visible nock is one arrow.
const Ammo = preload("res://scripts/models/ammo_loadout_model.gd")
const ArrowVisual = preload("res://scripts/arrow_visual.gd")
const SEATS := [
	Vector3(-0.018, 0.097, 0.009), Vector3(0.019, 0.107, -0.016),
	Vector3(0.022, 0.099, 0.022), Vector3(-0.028, 0.111, -0.024)]
const TURNS := [
	Vector3(181, 0, -1), Vector3(177, 37, 2),
	Vector3(181, 76, 2), Vector3(178, 110, -2)]

var inventory: Node

func fit(model: Node3D) -> void:
	var shaft := ArrowVisual.shaft_mesh(model)
	if shaft == null or shaft.mesh == null:
		push_error("Kael's modeled arrow has no shaft mesh to seat in the quiver")
		return
	var model_mesh := shaft.mesh.duplicate(false) as ArrayMesh
	var feather := model_mesh.surface_get_material(ArrowVisual.FLIGHTS).duplicate(false) as StandardMaterial3D
	feather.albedo_color = Color.WHITE
	feather.vertex_color_use_as_albedo = true
	model_mesh.surface_set_material(ArrowVisual.FLIGHTS, feather)
	var seated := MultiMesh.new()
	seated.transform_format = MultiMesh.TRANSFORM_3D
	seated.use_colors = true
	seated.mesh = model_mesh
	seated.instance_count = SEATS.size()
	for i in SEATS.size():
		var rotation_euler: Vector3 = TURNS[i] * (PI / 180.0)
		var basis := Basis.from_euler(rotation_euler).scaled(Vector3.ONE * 0.30)
		seated.set_instance_transform(i, Transform3D(basis, SEATS[i]))
	seated.visible_instance_count = 0
	multimesh = seated

func observe(value: Node) -> void:
	if inventory != value:
		if is_instance_valid(inventory) and inventory.changed.is_connected(_refresh):
			inventory.changed.disconnect(_refresh)
		inventory = value
		if inventory != null:
			inventory.changed.connect(_refresh)
	_refresh()

func _refresh() -> void:
	if multimesh == null:
		return
	var filled := 0
	if is_instance_valid(inventory):
		# Deal one per carried family before adding extras. A lone ashfire feather
		# stays visible even when the other three seats could be filled with hunting arrows.
		for layer in SEATS.size():
			for family in Ammo.FAMILY_IDS:
				if Ammo.quantity(inventory.items.get(family, 0)) <= layer:
					continue
				multimesh.set_instance_color(filled, ArrowVisual.flight_color(family).srgb_to_linear())
				filled += 1
				if filled == SEATS.size():
					break
			if filled == SEATS.size():
				break
	multimesh.visible_instance_count = filled
