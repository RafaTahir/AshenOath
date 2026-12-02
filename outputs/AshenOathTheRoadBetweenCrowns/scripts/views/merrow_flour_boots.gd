extends RefCounted

const FINISH := "res://assets/characters/merrow_flour_boots.res"
const LEATHER_ATLAS := "res://assets_external/design_pack_v1/humans/textures/color_5616406d5216c22fb8ace1331600fcb09a1fbcb0042fd0c7a49f0a612f0904d3.png"
const WORK_CLOTHES := 2


static func attach(owner: Node3D) -> void:
	var body := owner.find_child("C10_MotionFittedAssembly", true, false) as MeshInstance3D
	if body == null or body.mesh == null or body.mesh.get_surface_count() <= WORK_CLOTHES:
		return
	var source := body.get_active_material(WORK_CLOTHES) as BaseMaterial3D
	if source == null or source.detail_enabled or source.albedo_texture == null:
		return
	if source.albedo_texture.resource_path != LEATHER_ATLAS or not ResourceLoader.exists(FINISH):
		return
	var flour := load(FINISH) as StandardMaterial3D
	if flour == null:
		return
	var leather := source.duplicate(false) as BaseMaterial3D
	leather.detail_enabled = true
	leather.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	leather.detail_albedo = flour.detail_albedo
	leather.detail_mask = flour.detail_mask
	body.set_surface_override_material(WORK_CLOTHES, leather)
