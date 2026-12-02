extends RefCounted

const FINISH := "res://assets/companions/bracken_warmstone_scales.res"
const SOURCE_ATLAS := "res://assets_external/design_pack_v1/creatures/textures/color_2351fb05d815755187e1a70726f00e6e7acbee0bf59aa636016bb11b4b7cf453.png"


static func attach(visual: Node3D) -> void:
	var body := visual.find_child("M13_CompiledPrivateBody", true, false) as MeshInstance3D
	if body == null or body.mesh == null or body.skin == null:
		return
	for index in body.mesh.get_surface_count():
		var source := body.get_active_material(index) as BaseMaterial3D
		if source == null or source.albedo_texture == null or source.albedo_texture.resource_path != SOURCE_ATLAS:
			continue
		if not ResourceLoader.exists(FINISH):
			return
		var swatch := load(FINISH) as StandardMaterial3D
		if swatch == null or swatch.albedo_texture == null:
			return
		var local := source.duplicate(false) as BaseMaterial3D
		local.albedo_texture = swatch.albedo_texture
		if local.roughness_texture == null:
			local.roughness_texture = swatch.roughness_texture
			local.roughness_texture_channel = swatch.roughness_texture_channel
		body.set_surface_override_material(index, local)
		return
