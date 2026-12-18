extends SceneTree

## Retrofit the immutable, published geometry. Its regeneration tools call
## the identical operation before they write out a new native mesh.
func _initialize() -> void:
	var home:=OS.get_environment("AO_STUDIO")+"/"
	for pack in ["opening","campaign"]:
		if not ProjectSettings.load_resource_pack(home+"native/"+pack+".pck",false):
			push_error(pack)
			quit(1)
			return
	var cutter:Script=load(OS.get_environment("AO_PROJECT")+"/tools/cut_road_banks.gd")
	if cutter==null or not cutter.can_instantiate():
		push_error("Cannot load road cutter")
		quit(1)
		return
	var loader:ResourceFormatLoader=load("res://scripts/core/surface_texture_loader.gd").new()
	ResourceLoader.add_resource_format_loader(loader,true)
	var jobs:={"forest/GreyfenFrontier_Authored":["greyfen"],
		"forest/BanditFrontier_Authored":cutter.WILDS,
		"forest/HartLandscape_Authored":["hart_glade"],"forest/HartWoodland_Authored":["hart_glade"],
		"prepared/mill_ridge":["old_mill"]}
	for zone in cutter.WILDS:
		if zone!="old_mill":jobs["forest/Campaign_"+zone+"_Landscape"]=[zone]
	for key:String in jobs:
		var path:="assets_external/environment/"+key+".res"
		var mesh:=load("res://"+path) as ArrayMesh
		if mesh==null:
			push_error(path)
			quit(2)
			return
		var cut:ArrayMesh=cutter.fit(mesh,jobs[key])
		var dest:=home+"patch/"+path
		DirAccess.make_dir_recursive_absolute(dest.get_base_dir())
		var err:=ResourceSaver.save(cut,dest,ResourceSaver.FLAG_COMPRESS)
		if err!=OK or mesh.get_surface_count()!=cut.get_surface_count() or cut.surface_get_array_len(0)<3:
			push_error(path)
			quit(1)
			return
		print(key," ",mesh.surface_get_array_len(0)," -> ",cut.surface_get_array_len(0))
	ResourceLoader.remove_resource_format_loader(loader)
	quit()
