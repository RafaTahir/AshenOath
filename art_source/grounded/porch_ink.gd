extends SceneTree
## Sella's closeup uses the exact same fabric as the porch scene.
var base:=OS.get_environment("AO_STUDIO")+"/"
func _initialize() -> void:
	for pack in DirAccess.get_files_at(base+"native"):
		if pack.ends_with(".pck") and pack!="index.pck":
			ProjectSettings.load_resource_pack(base+"native/"+pack,false)
	var mesh:=load("res://assets/narrative_props/prologue/sella_at_the_porch.res") as ArrayMesh
	var used:={}
	for i in mesh.get_surface_count():
		var m:=mesh.surface_get_material(i) as StandardMaterial3D
		if not m or m.albedo_texture==null or used.has(m.albedo_texture): continue
		var source:=m.albedo_texture.get_image()
		var suffix:=str(source.get_width())+"x"+str(source.get_height())
		print(m.resource_name," ",suffix)
		var tex:=PortableCompressedTexture2D.new()
		tex.set_keep_compressed_buffer(true)
		tex.create_from_image(source,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
		if ResourceSaver.save(tex,base+"restore/porch_"+suffix+".res",ResourceSaver.FLAG_COMPRESS)!=OK: push_error(suffix)
		used[m.albedo_texture]=true
	quit()
