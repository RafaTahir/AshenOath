extends SceneTree

## Offline pack asset, one texture for all of a district's ground receivers.
## R8 is linear in both renderers. A 1/4 metre texel needs no HDR light atlas.
func _initialize() -> void:
	var home:=OS.get_environment("AO_STUDIO")
	var output:=home+"/patch/assets/grounded"
	DirAccess.make_dir_recursive_absolute(output)
	for file:String in DirAccess.get_files_at(home+"/light"):
		if not file.ends_with(".sky"):continue
		var pixels:=FileAccess.get_file_as_bytes(home+"/light/"+file)
		if pixels.size()!=224*224:
			push_error("Invalid field "+file)
			continue
		var map:=Image.create_from_data(224,224,false,Image.FORMAT_R8,pixels)
		map.generate_mipmaps()
		var texture:=ImageTexture.create_from_image(map)
		texture.resource_name="Eaves_"+file.get_basename()
		var path:=output+"/shade_"+file.get_basename()+".res"
		if ResourceSaver.save(texture,path,ResourceSaver.FLAG_COMPRESS)!=OK:
			push_error("Could not write "+path)
			continue
		var back:=load(path) as Texture2D
		if back==null or back.get_image().get_data()!=map.get_data():
			push_error("Visibility import mismatch for "+file)
		print(file," ",pixels.size()," + ",map.get_mipmap_count()," mip levels")
	quit()
