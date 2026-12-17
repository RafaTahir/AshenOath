extends SceneTree

func _initialize() -> void:
	var base := OS.get_environment("AO_STUDIO") + "/"
	for file in DirAccess.get_files_at(base+"native"):
		if file.ends_with(".pck") and file != "index.pck":
			if not ProjectSettings.load_resource_pack(base+"native/"+file,false):
				push_error(file)
	var loader:ResourceFormatLoader = load("res://scripts/core/surface_texture_loader.gd").new()
	ResourceLoader.add_resource_format_loader(loader,true)
	DirAccess.make_dir_recursive_absolute(base+"atlases")
	var rigs:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(base+"out/rigs.json"))
	var done:Dictionary={}
	for rig in rigs.values():
		for part in rig.surfaces:
			var p:String=part.get("texture","")
			if p.is_empty() or p in done:continue
			var tex:Texture2D=load(p)
			if tex==null:push_error(p);continue
			var img:Image=tex.get_image()
			if img.is_compressed():img.decompress()
			var path=base+"atlases/"+p.get_file().get_basename()+".png"
			if img.save_png(path)!=OK:push_error(p)
			done[p]=true
	ResourceLoader.remove_resource_format_loader(loader)
	print("Retained prepared albedo atlases ",done.size())
	quit()
