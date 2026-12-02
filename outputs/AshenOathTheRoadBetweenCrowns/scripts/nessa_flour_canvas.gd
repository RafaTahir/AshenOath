extends RefCounted

const CLOTHES := "res://assets_external/design_pack_v1/humans/textures/color_79538f82019fcf2377ff900ba856822f4c67fce9760d470f3a5d64a4ec8e7c4e.png"
const FLOUR_CANVAS := "res://assets/characters/nessa_flour_canvas.res"


static func attach(owner: Node3D) -> void:
	var body := owner.find_child("C11_MotionFittedAssembly", true, false) as MeshInstance3D
	if body == null or body.mesh == null or body.skin == null: return
	for surface in body.mesh.get_surface_count():
		var original := body.get_active_material(surface) as BaseMaterial3D
		if original == null or original.albedo_texture == null: continue
		if original.albedo_texture.resource_path != CLOTHES: continue
		if not ResourceLoader.exists(FLOUR_CANVAS): return
		var woven := load(FLOUR_CANVAS) as Texture2D
		if woven == null: return
		# Preserve the authored roughness, normal and software-renderer settings
		# along with surface ownership. Only this actor's albedo changes.
		var dressed := original.duplicate(false) as BaseMaterial3D
		dressed.albedo_texture = woven
		body.set_surface_override_material(surface, dressed)
		return
