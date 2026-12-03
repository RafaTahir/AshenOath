extends RefCounted

const LENGTH := 0.76
const ROAD_FLIGHTS := "res://assets/characters/kaels_road_fletching.res"
const FEATHER_FINISH = preload("res://scripts/views/kaels_road_fletching.gdshader")
# Surface order belongs to the retained Kael hunting arrow GLB.
const FLIGHTS := 2
const FEATHER_COLORS := {
	"standard_arrow": Color("#b9afa0"),
	"bodkin_arrow": Color("#72808b"),
	"ashfire_arrow": Color("#a5543e"),
}
static var _dyed_feathers := {}
static var _held_road_arrow: ArrayMesh
static var _held_finishes := {}

static func flight_color(family: String) -> Color:
	return FEATHER_COLORS.get(family, FEATHER_COLORS.standard_arrow)

static func reserve_wear(family: String, position: int) -> float:
	if family!="standard_arrow": return 0.
	if position==1: return .5
	if position==2: return 1.
	return 0.

static func fit_road_flights(model: Node3D) -> bool:
	var shaft:=shaft_mesh(model)
	if shaft==null or not shaft.mesh is ArrayMesh or shaft.mesh.get_surface_count()<=FLIGHTS: return false
	if _held_road_arrow==null:
		if not ResourceLoader.exists(ROAD_FLIGHTS,"ArrayMesh"): return false
		var stock:=load(ROAD_FLIGHTS) as ArrayMesh
		if stock==null: return false
		var vane:=stock.surface_find_by_name("RoadFlights")
		if vane<0: return false
		# Keep the full original hunting arrow in his hand. Only its feather
		# surface is shared with the shortened, quiver-only display mesh.
		var source:=shaft.mesh as ArrayMesh
		_held_road_arrow=ArrayMesh.new()
		for i in source.get_surface_count():
			var art:=stock if i==FLIGHTS else source
			var part:=vane if i==FLIGHTS else i
			_held_road_arrow.add_surface_from_arrays(art.surface_get_primitive_type(part),art.surface_get_arrays(part))
			_held_road_arrow.surface_set_name(i,art.surface_get_name(part))
			_held_road_arrow.surface_set_material(i,art.surface_get_material(part))
	shaft.mesh=_held_road_arrow
	return true

static func show_held_flights(model: Node3D, family: String, wear: float) -> void:
	var shaft:=shaft_mesh(model)
	if shaft==null: return
	if _held_road_arrow==null or shaft.mesh!=_held_road_arrow:
		dye_flights(model,family)
		return
	var key:=family+str(wear)
	if not _held_finishes.has(key):
		var mat:=ShaderMaterial.new()
		mat.shader=FEATHER_FINISH
		mat.set_shader_parameter("in_hand",true)
		mat.set_shader_parameter("hand_dye",flight_color(family))
		mat.set_shader_parameter("hand_wear",wear)
		_held_finishes[key]=mat
	shaft.set_surface_override_material(FLIGHTS,_held_finishes[key])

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
