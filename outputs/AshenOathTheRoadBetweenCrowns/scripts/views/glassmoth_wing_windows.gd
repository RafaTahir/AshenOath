extends RefCounted

const WINDOWS := "res://assets/characters/glassmoth_wing_windows.res"
const MEMBRANE := "M11_BoundedWingMembrane"


static func dress(actor: Node3D) -> void:
	var body := actor.find_child("M11_RuntimeAssembly", true, false) as MeshInstance3D
	if body == null or body.mesh == null or not ResourceLoader.exists(WINDOWS): return
	for surface in body.mesh.get_surface_count():
		var native := body.get_active_material(surface) as BaseMaterial3D
		if native == null or native.resource_name != MEMBRANE: continue
		if native.resource_path == WINDOWS: return
		var windows := load(WINDOWS) as BaseMaterial3D
		if windows != null: body.set_surface_override_material(surface, windows)
		return
