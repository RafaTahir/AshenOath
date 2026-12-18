extends RefCounted

## Shared offline details. The host owns all collision, threshold state and
## story visibility. Material variants retain the world's loaded texture RIDs.
const DIR := "res://assets/grounded/"
const NEUTRAL := { "metal":true, "patina":true, "contact":true, "reed":true, "ember":true, "linen":true }

static func place(parent:Node3D, library:Node, quality:String, id:String, where: Vector3 = Vector3.ZERO, tint: Dictionary = {}, distance: float = 0.0) -> MeshInstance3D:
	var mesh:=load(DIR+id+".res") as ArrayMesh
	if mesh==null:
		push_error("Missing prepared detail "+id)
		return null
	var frame:=MeshInstance3D.new()
	frame.name=id.to_pascal_case()
	frame.position=where
	frame.mesh=mesh
	for i in mesh.get_surface_count():
		var kind:=mesh.surface_get_name(i)
		var base:Color=tint.get(kind,Color.WHITE)
		var key:="framing/"+quality+"/"+kind+"/"+base.to_html()
		if not library.material_cache.has(key):
			library.material_cache[key]=_finish(library,quality,kind,base)
		frame.set_surface_override_material(i,library.material_cache[key])
	frame.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if distance>0.0:
		frame.visibility_range_end=distance
		frame.visibility_range_end_margin=2.5
	parent.add_child(frame)
	return frame

static func _finish(library:Node, quality:String, kind:String, tint:Color) -> StandardMaterial3D:
	var surface:StandardMaterial3D
	if NEUTRAL.has(kind):
		surface=StandardMaterial3D.new()
		surface.roughness=.84
		surface.albedo_color=tint
		match kind:
			"metal":
				surface.metallic=.54
				surface.roughness=.46
			"linen":
				surface.cull_mode=BaseMaterial3D.CULL_DISABLED
				surface.roughness=.94
				surface.metallic_specular=.12
			"reed":
				surface.cull_mode=BaseMaterial3D.CULL_DISABLED
				surface.backlight_enabled=true
				surface.backlight=Color(.09,.105,.057)
			"contact":
				surface.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
				surface.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
				surface.render_priority=-2
				surface.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
			"ember":
				surface.emission_enabled=true
				surface.emission=Color("dd6936")
				surface.emission_energy_multiplier=.5
	else:
		surface=library.get_material(kind,quality,tint,0.,false).duplicate(false)
	surface.resource_name="Weathered "+kind
	surface.vertex_color_use_as_albedo=true
	surface.vertex_color_is_srgb=true
	return surface
