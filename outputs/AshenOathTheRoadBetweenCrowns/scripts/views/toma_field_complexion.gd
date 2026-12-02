extends RefCounted

const FINISH := "res://assets/characters/toma_field_complexion.res"
const SKIN := "res://assets_external/design_pack_v1/humans/textures/color_ebe5dd3db2f7a3e896d2250fdab4b4b3eb694005ebdf3a1cd396b85701fb7cb1.png"

static func attach(owner: Node3D) -> void:
	var body := owner.find_child("C06_MotionFittedAssembly", true, false) as MeshInstance3D
	if body == null or body.mesh == null:
		return
	var original := body.get_active_material(0) as StandardMaterial3D
	if original == null or original.albedo_texture == null or original.albedo_texture.resource_path != SKIN:
		return
	var complexion := load(FINISH) as StandardMaterial3D
	if complexion != null:
		body.set_surface_override_material(0, complexion)
