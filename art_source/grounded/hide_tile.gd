extends SceneTree

func _initialize() -> void:
	var path:=OS.get_environment("AO_STUDIO")
	var raw:=FileAccess.get_file_as_bytes(path+"/bakes/dermis.rgba")
	if raw.size()!=192*192*4:quit(1);return
	var tile:=Image.create_from_data(192,192,false,Image.FORMAT_RGBA8,raw)
	if tile.generate_mipmaps()!=OK:quit(2);return
	var tex:=ImageTexture.create_from_image(tile)
	tex.resource_name="Ashen Oath / flake and silt"
	var dest:=path+"/patch/assets/grounded/dermis.res"
	DirAccess.make_dir_recursive_absolute(dest.get_base_dir())
	var result:=ResourceSaver.save(tex,dest,ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print(dest," ",result," ",tex.get_size()," ",tile.get_mipmap_count())
	quit(result)
