extends Node3D

const Craft = preload("res://scripts/prop_craft_geometry.gd")
const Held = preload("res://scripts/held_prop_geometry.gd")
const ARROWS := [Vector3(-0.032, 0, 0), Vector3(0, 0, 0.012), Vector3(0.032, 0, -0.012)]
const LOAVES := [Vector3.ZERO, Vector3(0.008, 0.023, -0.008), Vector3(-0.004, 0.046, 0.004)]
const BOTTLES := [Vector3(0, 0, -0.045), Vector3(-0.048, 0, 0.044), Vector3(0.048, 0, 0.044)]

var item_id := ""
var parts: Array[MultiMeshInstance3D] = []

func show_supply(entry: Dictionary) -> void:
	var id := str(entry.item_id)
	if item_id != id:
		for part in parts:
			part.hide()
			part.queue_free()
		parts.clear()
		item_id = id
		_make_goods()
	var supply := maxi(0, int(entry.stock_remaining))
	var full := maxi(1, int(entry.get("stock", entry.cap)))
	var samples := clampi(ceili(3.0 * supply / full), 0, 3)
	visible = samples > 0
	for part in parts:
		part.multimesh.visible_instance_count = samples

func _make_goods() -> void:
	if item_id.ends_with("_arrow"):
		_batch(Craft.box(Vector3(0.010, 0.010, 0.31)), Color("#765635"), ARROWS, Vector3(0, 0.009, 0))
		var flight := Color("#b9afa0")
		if item_id == "bodkin_arrow": flight = Color("#72808b")
		if item_id == "ashfire_arrow": flight = Color("#a5543e")
		_batch(Craft.box(Vector3(0.022, 0.018, 0.045)), flight, ARROWS, Vector3(0, 0.012, 0.12))
	elif item_id == "travel_bread":
		var bread := SphereMesh.new()
		bread.radius = 0.10
		bread.height = 0.025
		bread.radial_segments = 16
		bread.rings = 5
		_batch(bread, Color("#a97441"), LOAVES, Vector3(0, 0.013, 0), Vector3(1, 1, 1.6))
		_batch(Held.bread_scores(), Color("#694225"), LOAVES, Vector3(0, 0.013, 0))
	else:
		var glaze := Color("#5c7659") if item_id != "redroot_potion" else Color("#986553")
		_batch(Held.vessel(0.029, 0.037, 0.089), glaze, BOTTLES, Vector3(0, 0.045, 0))
		var cork := CylinderMesh.new()
		cork.top_radius = 0.022
		cork.bottom_radius = 0.021
		cork.height = 0.016
		cork.radial_segments = 10
		cork.rings = 1
		_batch(cork, Color("#a68155"), BOTTLES, Vector3(0, 0.093, 0))

func _batch(mesh: Mesh, color: Color, offsets: Array, center: Vector3, stretch := Vector3.ONE) -> void:
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = mesh
	instances.instance_count = offsets.size()
	for index in offsets.size():
		var offset: Vector3 = offsets[index]
		instances.set_instance_transform(index, Transform3D(Basis.from_scale(stretch), offset + center))
	var group := MultiMeshInstance3D.new()
	group.multimesh = instances
	group.material_override = Craft.material(color)
	group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(group)
	parts.append(group)
