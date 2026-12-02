extends RefCounted

const FITTED := "res://assets_external/characters_prepared/opening/tor_forge_apron.res"
const CLOTHING_SURFACE := 1

static func attach(owner: Node3D) -> void:
	var body := owner.find_child("C04_MotionFittedAssembly", true, false) as MeshInstance3D
	if body == null or body.skin == null or body.mesh == null or body.mesh.resource_path == FITTED:
		return
	if not ResourceLoader.exists(FITTED, "ArrayMesh"):
		return
	var fitted := load(FITTED) as ArrayMesh
	if fitted == null or fitted.get_surface_count() != body.mesh.get_surface_count():
		return
	body.mesh = fitted
	body.set_surface_override_material(CLOTHING_SURFACE, fitted.surface_get_material(CLOTHING_SURFACE))
