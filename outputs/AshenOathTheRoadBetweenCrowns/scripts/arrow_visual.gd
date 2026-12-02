extends RefCounted

const LENGTH := 0.76
# Surface order belongs to the retained Kael hunting arrow GLB.
const FLIGHTS := 2
const FEATHER_COLORS := {
	"standard_arrow": Color("#b9afa0"),
	"bodkin_arrow": Color("#72808b"),
	"ashfire_arrow": Color("#a5543e"),
}
static var _dyed_feathers := {}

static func flight_color(family: String) -> Color:
	return FEATHER_COLORS.get(family, FEATHER_COLORS.standard_arrow)

static func shaft_mesh(root: Node3D) -> MeshInstance3D:
	if root is MeshInstance3D:
		return root as MeshInstance3D
	var meshes := root.find_children("*", "MeshInstance3D", true, false)
	return meshes[0] as MeshInstance3D if not meshes.is_empty() else null

static func dye_flights(model: Node3D, family: String) -> void:
	var shaft := shaft_mesh(model)
	if shaft == null or shaft.mesh == null or shaft.mesh.get_surface_count() <= FLIGHTS:
		return
	if not _dyed_feathers.has(family):
		var feather := shaft.mesh.surface_get_material(FLIGHTS) as StandardMaterial3D
		if feather == null:
			return
		var dyed := feather.duplicate(false) as StandardMaterial3D
		dyed.albedo_color = flight_color(family)
		_dyed_feathers[family] = dyed
	shaft.set_surface_override_material(FLIGHTS, _dyed_feathers[family])


static func attach(parent: Node3D, model: Node3D, at_tip: bool = false) -> Node3D:
	var anchor := Node3D.new()
	parent.add_child(anchor)
	anchor.add_child(model)
	model.rotation = Vector3(-PI * 0.5, 0, 0)
	model.scale = Vector3.ONE * 0.25
	model.position = Vector3.ZERO
	var bounds: AABB = preload("res://scripts/character_role_contract.gd")._visible_bounds(model)
	if bounds.size.z > 0.0001:
		model.scale *= LENGTH / bounds.size.z
		bounds = preload("res://scripts/character_role_contract.gd")._visible_bounds(model)
	model.position = Vector3(-bounds.get_center().x, -bounds.get_center().y, -bounds.position.z if at_tip else -bounds.end.z)
	return anchor
