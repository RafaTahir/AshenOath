extends SceneTree
func _initialize() -> void:
	var folder:=OS.get_environment("AO_STUDIO")
	var data:=FileAccess.get_file_as_bytes(folder+"/bakes/rest_lines.rg")
	if data.size()!=1024*512*2:quit(1);return
	var skin:=Image.create_from_data(1024,512,false,Image.FORMAT_RG8,data)
	if skin.generate_mipmaps()!=OK:quit(2);return
	var tile:=ImageTexture.create_from_image(skin)
	tile.resource_name="Resting expression / cheek and forehead"
	var path:=folder+"/patch/assets/grounded/rest_lines.res"
	var error:=ResourceSaver.save(tile,path,ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print(error," ",tile.get_size()," ",skin.get_data_size())
	quit(error)
