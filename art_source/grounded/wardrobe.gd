extends SceneTree
## Bring the existing cloth, ornament and hair shape keys into the Blender file,
## then return the edit with all the same movement controls and socket metadata.
var base := OS.get_environment("AO_STUDIO") + "/"
const SUITS := {
	"C08":["edric_court_coat"],
	"C09":["vale_silver_coils","vale_torn_cuff","vales_reading_brow","vales_three_pens"],
	"C10":["merrows_office_coat","merrows_worn_key","merrow_counting_cuffs"],
	"C12":["nera_crossing_scarf","nera_blue_belt_strip","nera_lower_lip_scar","nera_drawn_back_hair"],
	"C07":["senn_shaving_nick","senn_mail_under_coat"],
	"P01":["kael_travel_cloak","kael_hunter_hair"],
	"C04":["tor_forge_hair","tor_silver_beard","tors_healed_cheek"],
	"C06":["toma_field_forelock"],
	"C03":["mira_stillroom_apron","mira_work_braid","mira_pot_mark","mira_collar_flour"],
	"C05":["elna_dress_pockets","elna_iron_grey_coil","elna_elbow_patch"],
	"C11":["nessa_oven_cuffs","nessas_baking_kerchief"]
}
const SLOT := [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_COLOR,Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS,Mesh.ARRAY_INDEX]

func _initialize() -> void:
	# This offline converter re-saves every shader input, including normal,
	# height and roughness maps. Keep their encoded buffers while loading.
	PortableCompressedTexture2D.set_keep_all_compressed_buffers(true)
	for file in DirAccess.get_files_at(base+"native"):
		if file.ends_with(".pck") and file!="index.pck":
			if not ProjectSettings.load_resource_pack(base+"native/"+file,false):push_error(file)
	var loader:ResourceFormatLoader=load("res://scripts/core/surface_texture_loader.gd").new()
	ResourceLoader.add_resource_format_loader(loader,true)
	var opts:=OS.get_cmdline_user_args()
	for j in range(1,opts.size()):
		for item:String in SUITS.get(opts[j],[]):
			var path:="assets/characters/"+item+".res"
			if not ResourceLoader.exists("res://"+path):push_error(path);continue
			var mesh:=load("res://"+path) as ArrayMesh
			if mesh==null:
				push_error("Fitting requires an ArrayMesh "+path)
				continue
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
		var mat:=mesh.surface_get_material(i)
		var info:Dictionary={"name":mat.resource_name,"color":mat.albedo_color.to_html(false) if mat is StandardMaterial3D else "ffffff","arrays":[],"morphs":[]}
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
	var embedded:Dictionary={}
	for i in original.get_surface_count():
		var arrays:=original.surface_get_arrays(i)
		var shapes:=original.surface_get_blend_shape_arrays(i)
		var n:int=arrays[Mesh.ARRAY_VERTEX].size()
		arrays[Mesh.ARRAY_VERTEX]=src.get_buffer(n*12).to_vector3_array()
		arrays[Mesh.ARRAY_NORMAL]=src.get_buffer(n*12).to_vector3_array()
		arrays[Mesh.ARRAY_BONES]=src.get_buffer(n*16).to_int32_array()
		arrays[Mesh.ARRAY_WEIGHTS]=src.get_buffer(n*16).to_float32_array()
		for shape in shapes:
			shape[Mesh.ARRAY_VERTEX]=src.get_buffer(n*12).to_vector3_array()
			shape[Mesh.ARRAY_NORMAL]=src.get_buffer(n*12).to_vector3_array()
		var wool:=item=="kael_travel_cloak" and i==0
		if wool:
			var tint:=PackedColorArray()
			var texels:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
			for uv:Vector2 in texels:
				var a:=uv.x/4.7
				var t:=uv.y/4.3
				var ridge:=sin(11*a+.64*cos(6*a+3*t)+1.4*t)
				var shadow:=.80+.13*ridge+.06*cos(4*a-2.3*t)
				shadow*=smoothstep(-.15,.18,t)
				var earth:=smoothstep(.73,1.,t)*(.08+.04*cos(8*a))
				tint.append(Color(shadow+earth,shadow,shadow+.035-earth))
			arrays[Mesh.ARRAY_COLOR]=tint
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,shapes)
		m.surface_set_name(i,original.surface_get_name(i))
		var mat:=original.surface_get_material(i).duplicate() as StandardMaterial3D
		if mat==null:
			m.surface_set_material(i,original.surface_get_material(i))
			continue
		if mat.albedo_texture!=null:
			var key=mat.albedo_texture
			if not embedded.has(key):
				var image:=mat.albedo_texture.get_image()
				assert(image!=null and not image.is_empty())
				embedded[key]=ImageTexture.create_from_image(image)
			mat.albedo_texture=embedded[key]
		if item=="nera_crossing_scarf":
			mat.albedo_color=mat.albedo_color*Color(.79,.57,.44)
		if item=="kael_travel_cloak":
			mat.albedo_color=mat.albedo_color*Color(.87,.92,.88)
			mat.roughness=.89
			if wool:mat.vertex_color_use_as_albedo=true
		m.surface_set_material(i,mat)
	assert(src.get_position()==src.get_length())
	src.close()
	var dest:=base+"patch/"+path
	DirAccess.make_dir_recursive_absolute(dest.get_base_dir())
	if ResourceSaver.save(m,dest,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)!=OK:push_error(path)
	print(item," keys ",m.get_blend_shape_count()," bounds ",m.get_aabb())
