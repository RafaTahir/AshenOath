extends Node3D

const Table = preload("res://scripts/builders/novel/tabletop.gd")
const Joinery = preload("res://scripts/prop_craft_geometry.gd")
const Held = preload("res://scripts/held_prop_geometry.gd")
const ArchiveSeats = preload("res://scripts/builders/novel/cinematic_memory_props.gd")
const MOUNT := "ValeCopyPlace"
# The baked west reading table is 78 cm high, centred at (-4.2, 0, 6.4).
# Work at its aisle-facing corner, clear of its chair, books and Vale's feet.
const TABLE_CORNER := Vector3(-3.99, 0.781, 7.01)
const STOOL := Vector3(-3.32, 0.043, 6.95)
const TABLETOP_FOCUS := Vector3(-4.005, 0.835, 7.005)
const PLACE_FOCUS := Vector3(-3.73, 0.61, 6.98)

static func project(layer: Node) -> void:
	var existing := layer.get_node_or_null(MOUNT)
	var state: Node = layer.game.story_state
	if not state.get_flag("novel_done_north_drain", false):
		if existing != null: existing.free()
		return
	if existing != null: return
	var archive := layer.game.zone_root.find_child("RecordHallAuthoredArchive", true, false) as MeshInstance3D
	if archive == null or archive.mesh == null or not archive.is_visible_in_tree(): return
	var place := new()
	place.name = MOUNT
	layer.add_child(place)
	place.global_transform = archive.global_transform
	place._furnish()

func _furnish() -> void:
	var seat := ArchiveSeats.place_stool(self, STOOL.x, STOOL.z, -0.18)
	seat.position.y = STOOL.y
	var top := Node3D.new()
	top.name = "ReturnedPenAndLamp"
	add_child(top)
	top.position = TABLE_CORNER
	var rest := Table.box(top, Vector3(0.086, 0.011, 0.04), Vector3(0.086, 0.022, 0.033), Color("#765039"))
	rest.rotation.y = -0.17
	var reed := Node3D.new()
	reed.name = "SecondPen"
	top.add_child(reed)
	reed.position = Vector3(0.081, 0.023, 0.030)
	reed.rotation = Vector3(0.15, -0.32, 0)
	# A pen on a low rest lies with its writing end touching the dry table.
	_taper(reed, Vector3(0, 0, -0.011), 0.175, 0.006, 0.0048, Color("#c49e60")).rotation.x = PI / 2.0
	_taper(reed, Vector3(0, 0, 0.094), 0.035, 0.0048, 0.0008, Color("#513a27")).rotation.x = PI / 2.0
	var lamp := Node3D.new()
	top.add_child(lamp)
	lamp.position = Vector3(-0.104, 0, -0.084)
	var bowl := MeshInstance3D.new()
	bowl.mesh = Held.vessel(0.069, 0.044, 0.053, 0.005)
	bowl.material_override = Joinery.material(Color("#95684b"), "clay")
	bowl.position.y = 0.0265
	lamp.add_child(bowl)
	_taper(lamp, Vector3(0, 0.040, 0), 0.003, 0.059, 0.059, Color("#615133"))
	_taper(lamp, Vector3(0.040, 0.053, 0.012), 0.029, 0.004, 0.005, Color("#504236"))
	var flame := SphereMesh.new()
	flame.radius = 0.009
	flame.height = 0.035
	flame.radial_segments = 8
	flame.rings = 4
	var wick := Table.part(lamp, flame, Vector3(0.040, 0.081, 0.012), Color("#ffcb77"))
	var ember := wick.material_override.duplicate() as StandardMaterial3D
	ember.emission_enabled = true
	ember.emission = Color("#ffc16b")
	wick.material_override = ember

static func _taper(parent: Node3D, at: Vector3, length: float, lower: float, upper: float, tint: Color) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.radial_segments = 10
	shape.rings = 1
	shape.height = length
	shape.bottom_radius = lower
	shape.top_radius = upper
	return Table.part(parent, shape, at, tint)
