extends SceneTree
var studio:=OS.get_environment("AO_STUDIO")+"/"
func _initialize() -> void:
	for file in DirAccess.get_files_at(studio+"native"):
		if file.ends_with(".pck") and file!="index.pck":
			ProjectSettings.load_resource_pack(studio+"native/"+file,false)
	ProjectSettings.load_resource_pack(studio+"studio.pck",true)
	var meshes:Dictionary={}
	for row in JSON.parse_string(FileAccess.get_file_as_string(studio+"textures.json")):
		if int(row[3]) not in [5,10]: continue
		meshes[row[0]]=1
	var count:=0
	for path:String in meshes:
		var mesh:=load("res://"+path) as ArrayMesh
		if mesh==null:
			push_error(path)
			continue
		var textures:Dictionary={}
		for surface in mesh.get_surface_count():
			var mat:=mesh.surface_get_material(surface) as StandardMaterial3D
			if not mat:continue
			for t in [mat.albedo_texture,mat.normal_texture,mat.roughness_texture]:
				if t is PortableCompressedTexture2D:
					var img:Image=t.get_image()
					if not is_instance_valid(img) or img.is_empty():push_error(path+" "+mat.resource_name)
					textures[t]=img.get_size() if img else Vector2i.ZERO
		print(path," | ",textures.values())
		count+=textures.size()
	print("Restored/checked ",count," material images in ",meshes.size()," meshes")
	quit()
