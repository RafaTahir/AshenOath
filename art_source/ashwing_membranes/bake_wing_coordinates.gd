extends SceneTree
## The wing and throat share the same native atlas cell. Give the old tears
## continuous addresses on the two wings, independent of the flight animation.

const CATALOG := "res://data/prepared_actors.json"
const ACTOR := "ashwing_boss|res://assets_external/design_pack_v1/creatures/M07_Ashwing_Carrion_Drake.glb"
const OUTPUT := "res://assets/characters/ashwing_membranes.res"

func _initialize() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
	var actor := (load(str(catalog[ACTOR].path)) as PackedScene).instantiate()
	var body := actor.find_child("M07_CompiledPrivateBody", true, false) as MeshInstance3D
	var source := body.mesh as ArrayMesh
	var arrays := source.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var wing := PackedVector2Array()
	wing.resize(points.size())
	for i in points.size():
		# Skin coordinates in the glTF's bind pose; the fragment shader selects
		# its original membrane tile. Coordinates stay continuous at UV seams.
		wing[i] = Vector2((points[i].x + 4.5) / 9.0, (points[i].z + 2.0) / 4.0)
	arrays[Mesh.ARRAY_TEX_UV2] = wing
	var expanded := ArrayMesh.new()
	var flags := source.surface_get_format(0)
	expanded.add_surface_from_arrays(source.surface_get_primitive_type(0), arrays, [], {}, flags)
	var native: Dictionary = source.get("_surfaces")[0]
	var surface: Dictionary = expanded.get("_surfaces")[0]
	if native.has("lods"):
		surface["lods"] = native["lods"]
	var fitted := ArrayMesh.new()
	fitted.set("_surfaces", [surface])
	fitted.surface_set_name(0, source.surface_get_name(0))
	fitted.surface_set_material(0, source.surface_get_material(0))
	fitted.custom_aabb = source.custom_aabb
	fitted.shadow_mesh = source.shadow_mesh
	fitted.resource_name = "Ashwing – fitted flight membranes"
	var err := ResourceSaver.save(fitted, OUTPUT, ResourceSaver.FLAG_COMPRESS)
	actor.free()
	print("Baked Ashwing's membrane coordinates: ", error_string(err))
	quit(err)
