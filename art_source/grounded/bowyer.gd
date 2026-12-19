extends SceneTree
## Recover the thirteen pieces of the retained Ranger FBX in the exact local
## coordinates used by BowPresentation. Bake a small shared material pass.
const SOURCE := "res://assets_external/characters/Ranger_Bow.fbx"
var base:=OS.get_environment("AO_STUDIO")+"/"
var twig:Node3D

func _initialize() -> void:
	for file in DirAccess.get_files_at(base+"native"):
		if file.ends_with(".pck") and file!="index.pck":
			if not ProjectSettings.load_resource_pack(base+"native/"+file,false):
				push_error(file)
				quit(1)
				return
	var source:=load(SOURCE) as PackedScene
	twig=source.instantiate()
	root.add_child(twig)
	twig.rotation=Vector3(0,-PI*.5,0)
	twig.scale=Vector3.ONE*.44
	twig.position=Vector3(0,0,.094)
	call_deferred("craft")

func craft() -> void:
	var limb:=twig.find_child("Ranger_Bow",true,false) as MeshInstance3D
	if not limb or not limb.mesh or limb.mesh.get_surface_count()!=1:
		push_error("Unknown Ranger bow")
		quit(2)
		return
	var source:=limb.mesh
	var layers:=source.surface_get_arrays(0)
	var pts:PackedVector3Array=limb.global_transform*layers[Mesh.ARRAY_VERTEX]
	var idx:PackedInt32Array=layers[Mesh.ARRAY_INDEX]
	if "extract" in OS.get_cmdline_user_args():
		var file:=FileAccess.open(base+"out/limb.bin",FileAccess.WRITE)
		file.store_buffer(pts.to_byte_array())
		file.close()
		file=FileAccess.open(base+"out/limb.faces",FileAccess.WRITE)
		file.store_buffer(idx.to_byte_array())
		file.close()
		print("Carved bow",limb.global_transform,pts.size()," points, ",idx.size()/3," faces")
	else:
		finish(layers,pts,idx)
	twig.free()
	quit()

func finish(layers:Array,pts:PackedVector3Array,idx:PackedInt32Array) -> void:
	if FileAccess.get_file_as_bytes(base+"out/limb.bin")!=pts.to_byte_array() or FileAccess.get_file_as_bytes(base+"out/limb.faces")!=idx.to_byte_array():
		push_error("Re-extract the original bow. Its vertex or triangle order has changed.")
		return
	var file:=FileAccess.open(base+"out/limb.dye",FileAccess.READ)
	var dye:=file.get_buffer(pts.size()*3)
	var coords:=file.get_buffer(pts.size()*8).to_float32_array()
	var shades:=PackedColorArray()
	var uv:=PackedVector2Array()
	for i in pts.size():
		shades.append(Color8(dye[i*3],dye[i*3+1],dye[i*3+2]))
		uv.append(Vector2(coords[i*2],coords[i*2+1]))
	layers[Mesh.ARRAY_COLOR]=shades
	layers[Mesh.ARRAY_TEX_UV]=uv
	var retouched:=ArrayMesh.new()
	retouched.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,layers)
	var mat:=brushed("Yew, horn, oxhide and bronze",.76,0.)
	mat.albedo_texture=paint("tint",Image.FORMAT_L8)
	var response:=paint("alloy",Image.FORMAT_RGB8)
	mat.roughness_texture=response
	mat.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	mat.roughness=1.
	mat.metallic_texture=response
	mat.metallic_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.metallic=1.
	retouched.surface_set_material(0,mat)
	var sewn:=load(base+"out/keepers.res") as ArrayMesh
	var mount:=ArrayMesh.new()
	for k in sewn.get_surface_count():
		var brass:=sewn.surface_get_name(k)=="brass"
		mount.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,sewn.surface_get_arrays(k),[],{},Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		var surface:=brushed("Domed rivets",.51,.64) if brass else brushed("Spliced and stitched hide",.86,0.)
		surface.cull_mode=BaseMaterial3D.CULL_DISABLED
		mount.surface_set_material(k,surface)
	var library:=MeshLibrary.new()
	library.create_item(0)
	library.set_item_name(0,"Ranger_Bow")
	library.set_item_mesh(0,retouched)
	library.create_item(1)
	library.set_item_name(1,"Harness")
	library.set_item_mesh(1,mount)
	var knot:=load(base+"out/oath_knot.res") as ArrayMesh
	var oath:=ArrayMesh.new()
	oath.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,knot.surface_get_arrays(0),[],{},Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	library.create_item(2)
	library.set_item_name(2,"BrokenOath")
	library.set_item_mesh(2,oath)
	var dst:=base+"patch/assets/characters/kaels_bow_and_baldric.res"
	DirAccess.make_dir_recursive_absolute(dst.get_base_dir())
	if ResourceSaver.save(library,dst,ResourceSaver.FLAG_COMPRESS)!=OK:
		push_error("Could not bake the ranger kit")
	else:
		print(FileAccess.get_file_as_bytes(dst).size()," bytes for horn nocks, serving, bow and harness")

func brushed(label:String,grain:float,metal:float)->StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.resource_name=label
	m.vertex_color_use_as_albedo=true
	m.vertex_color_is_srgb=true
	m.roughness=grain
	m.metallic=metal
	return m

func paint(name:String,format:Image.Format)->PortableCompressedTexture2D:
	var source:=Image.create_from_data(128,96,false,format,FileAccess.get_file_as_bytes(base+"out/bow_"+name+".tex"))
	source.generate_mipmaps()
	var map:=PortableCompressedTexture2D.new()
	map.keep_compressed_buffer=true
	map.create_from_image(source,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	return map
