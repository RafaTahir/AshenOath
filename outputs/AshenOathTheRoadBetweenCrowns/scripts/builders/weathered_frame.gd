extends RefCounted

## Shared offline details. The host owns all collision, threshold state and
## story visibility. Material variants retain the world's loaded texture RIDs.
const DIR := "res://assets/grounded/"
const NEUTRAL := { "metal":true, "patina":true, "contact":true, "reed":true, "ember":true, "candle":true, "linen":true }

## Activity and story projections outlive their construction facade.
## Select finishes through their current owner after a reload as well.
static func fixture(owner:Node,parent:Node3D,id:String,point:Vector3=Vector3.ZERO,limit:float=29.) -> MeshInstance3D:
	return place(parent,owner.world_materials,str(owner.settings.settings.get("quality_preset","balanced")),id,point,{},limit)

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
		frame.set_surface_override_material(i,_material(library,quality,kind,tint))
	frame.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if distance>0.0:
		frame.visibility_range_end=distance
		frame.visibility_range_end_margin=2.5
	parent.add_child(frame)
	return frame

static func batch(parent: Node3D, library: Node, quality: String, id: String, transforms: Array[Transform3D], tint: Dictionary = {}, limit: float = 0.0) -> void:
	if transforms.is_empty():return
	# Different worlds can hold different seasonal finishes at the same time.
	# Read a private mesh directly from the mounted pack. Duplicating an
	# uploaded ArrayMesh synchronously reads every surface back from WebGL.
	# External textures still share the loader's dependency cache.
	var mesh := ResourceLoader.load(DIR + id + ".res", "ArrayMesh", ResourceLoader.CACHE_MODE_IGNORE) as ArrayMesh
	if mesh == null:
		push_error("Missing prepared stand " + id)
		return
	for i in mesh.get_surface_count():
		mesh.surface_set_material(i,_material(library,quality,mesh.surface_get_name(i),tint))
	var stand:=MultiMesh.new()
	stand.transform_format=MultiMesh.TRANSFORM_3D
	stand.mesh=mesh
	stand.instance_count=transforms.size()
	for i in transforms.size():stand.set_instance_transform(i,transforms[i])
	var node:=MultiMeshInstance3D.new()
	node.name=id.to_pascal_case()
	node.multimesh=stand
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end=limit
	parent.add_child(node)

static func _material(library: Node, quality: String, kind: String, tint: Dictionary) -> Material:
	var base:Color=tint.get(kind,Color.WHITE)
	var key:="framing/"+quality+"/"+kind+"/"+base.to_html()
	if not library.material_cache.has(key):
		if kind=="standard":
			library.material_cache[key]=preload("res://scripts/views/cloth_standard.gd").make(base)
		elif kind=="spray":
			library.material_cache[key]=preload("res://scripts/views/hedgerow.gd").leaves(base)
		else:
			library.material_cache[key]=_finish(library,quality,kind,base)
	return library.material_cache[key]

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
			"candle":
				surface.emission_enabled=true
				surface.emission=Color("ffcb7a")
				surface.emission_energy_multiplier=1.1
			"ember":
				surface.emission_enabled=true
				surface.emission=Color("dd6936")
				surface.emission_energy_multiplier=.5
	else:
		surface=library.get_material(kind,quality,tint,0.,false).duplicate(false)
		surface.metallic_specular=.14 if kind in ["timber","plaster","forest_ground"] else .29
	surface.resource_name="Weathered "+kind
	surface.vertex_color_use_as_albedo=true
	surface.vertex_color_is_srgb=true
	return surface
