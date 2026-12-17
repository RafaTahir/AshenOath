extends SceneTree
## Bring the existing cloth, ornament and hair shape keys into the Blender file,
## then return the edit with all the same movement controls and socket metadata.
var base := OS.get_environment("AO_STUDIO") + "/"
const SUITS := {
	"P01":["kael_travel_cloak","kael_hunter_hair"]
}
const SLOT := [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_COLOR,Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS,Mesh.ARRAY_INDEX]

func _initialize() -> void:
	for file in DirAccess.get_files_at(base+"native"):
		if file.ends_with(".pck") and file!="index.pck":
			if not ProjectSettings.load_resource_pack(base+"native/"+file,false):push_error(file)
	var loader:ResourceFormatLoader=load("res://scripts/core/surface_texture_loader.gd").new()
	ResourceLoader.add_resource_format_loader(loader,true)
	var opts:=OS.get_cmdline_user_args()
	for j in range(1,opts.size()):
		for item:String in SUITS.get(opts[j],[]):
			var path:="assets/characters/"+item+".res"
			var mesh:ArrayMesh=load("res://"+path)
			if opts[0]=="capture":capture(item,mesh)
			if opts[0]=="return":tailor(item,mesh,path)
	ResourceLoader.remove_resource_format_loader(loader)
	quit()

func capture(item:String,mesh:ArrayMesh) -> void:
	var out:=FileAccess.open(base+"out/"+item+".bin",FileAccess.WRITE)
	var surfaces:Array=[]
	var keys:PackedStringArray=[]
	for i in mesh.get_blend_shape_count():keys.append(mesh.get_blend_shape_name(i))
	for i in mesh.get_surface_count():
		var a:=mesh.surface_get_arrays(i)
		var mat:=mesh.surface_get_material(i) as StandardMaterial3D
		var info:Dictionary={"name":mat.resource_name,"color":mat.albedo_color.to_html(false),"arrays":[],"morphs":[]}
		for k in SLOT:
			var buf:PackedByteArray=a[k].to_byte_array() if a[k]!=null else PackedByteArray()
			out.store_buffer(buf)
			info.arrays.append(buf.size())
		for key in mesh.surface_get_blend_shape_arrays(i):
			var buf:PackedByteArray=key[Mesh.ARRAY_VERTEX].to_byte_array()
			out.store_buffer(buf)
			info.morphs.append(buf.size())
		surfaces.append(info)
	out.close()
	out=FileAccess.open(base+"out/"+item+".json",FileAccess.WRITE)
	out.store_string(JSON.stringify({"keys":Array(keys),"surfaces":surfaces,"relative":mesh.blend_shape_mode==Mesh.BLEND_SHAPE_MODE_RELATIVE}))
	out.close()
	print(item," keys ",keys," bounds ",mesh.get_aabb())

func tailor(item:String,original:ArrayMesh,path:String) -> void:
	if not FileAccess.file_exists(base+"bakes/"+item+".bind"):return
	var src:=FileAccess.open(base+"bakes/"+item+".bind",FileAccess.READ)
	var m:=ArrayMesh.new()
	m.resource_name=original.resource_name
	m.blend_shape_mode=original.blend_shape_mode
	for label in original.get_meta_list():m.set_meta(label,original.get_meta(label))
	for i in original.get_blend_shape_count():m.add_blend_shape(original.get_blend_shape_name(i))
	for i in original.get_surface_count():
		var arrays:=original.surface_get_arrays(i)
		var shapes:=original.surface_get_blend_shape_arrays(i)
		var n:int=arrays[Mesh.ARRAY_VERTEX].size()
		arrays[Mesh.ARRAY_VERTEX]=src.get_buffer(n*12).to_vector3_array()
		arrays[Mesh.ARRAY_NORMAL]=src.get_buffer(n*12).to_vector3_array()
		for shape in shapes:
			shape[Mesh.ARRAY_VERTEX]=src.get_buffer(n*12).to_vector3_array()
			shape[Mesh.ARRAY_NORMAL]=src.get_buffer(n*12).to_vector3_array()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,shapes)
		m.surface_set_name(i,original.surface_get_name(i))
		var mat:StandardMaterial3D=original.surface_get_material(i).duplicate()
		if item=="kael_travel_cloak":
			mat.albedo_color=mat.albedo_color*Color(.87,.92,.88)
			mat.roughness=.89
		m.surface_set_material(i,mat)
	assert(src.get_position()==src.get_length())
	src.close()
	var dest:=base+"patch/"+path
	DirAccess.make_dir_recursive_absolute(dest.get_base_dir())
	if ResourceSaver.save(m,dest,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)!=OK:push_error(path)
	print(item," keys ",m.get_blend_shape_count()," bounds ",m.get_aabb())
