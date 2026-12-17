extends SceneTree
## Convert Blender's fitted additions back into static, skinned Godot meshes.
## This script never runs in the game and never changes a scene's bind order.
var base := OS.get_environment("AO_STUDIO") + "/"
const OPEN := "assets_external/characters_prepared/opening/"
const FITS := {
	"C01":{"groom":OPEN+"anwen_keeper_groom.res","torso":OPEN+"anwen_shawl_mend.res"},
	"P01":{"groom":"assets/characters/kael_hunter_hair.res"}
}
const SURFACE := {
	"cloth":[0.89,0.,.21], "linen":[0.87,0.,.16], "metal":[.49,.69,.56],
	"leather":[.67,0.,.32], "horn":[.59,0.,.33], "hair":[.63,0.,.24],
	"eye":[.29,0.,.55], "skin":[.76,0.,.24], "hide":[.70,0.,.29],
	"wet":[.39,0.,.48], "bone":[.68,0.,.29], "bark":[.87,0.,.2]
}
func _initialize() -> void:
	for id in OS.get_cmdline_user_args():make(id)
	quit()

func make(id:String) -> void:
	var groups:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(base+"bakes/"+id+".json"))
	var file:=FileAccess.open(base+"bakes/"+id+".bind",FileAccess.READ)
	for group:String in groups:
		var path:String=FITS.get(id,{}).get(group,"assets/grounded/"+id.to_lower()+"_"+group+".res")
		var mesh:=ArrayMesh.new()
		mesh.resource_name="Fit "+id+" "+group
		for desc in groups[group]:
			var kind:String=desc[0]
			var payload: Array[PackedByteArray]=[]
			for size in desc[1]:payload.append(file.get_buffer(int(size)))
			var arrays: Array=[]
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX]=payload[0].to_vector3_array()
			arrays[Mesh.ARRAY_NORMAL]=payload[1].to_vector3_array()
			arrays[Mesh.ARRAY_TEX_UV]=payload[2].to_vector2_array()
			arrays[Mesh.ARRAY_COLOR]=payload[3].to_color_array()
			arrays[Mesh.ARRAY_BONES]=payload[4].to_int32_array()
			arrays[Mesh.ARRAY_WEIGHTS]=payload[5].to_float32_array()
			arrays[Mesh.ARRAY_INDEX]=payload[6].to_int32_array()
			var slot:=mesh.get_surface_count()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			mesh.surface_set_name(slot,kind)
			mesh.surface_set_material(slot,finish(kind))
		var dest=base+"patch/"+path
		DirAccess.make_dir_recursive_absolute(dest.get_base_dir())
		var result=ResourceSaver.save(mesh,dest,ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
		if result!=OK:push_error("Cannot save "+path)
		print(path," ",mesh.get_surface_count()," ",mesh.get_aabb())
	assert(file.get_position()==file.get_length())
	file.close()

func finish(kind:String) -> StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.resource_name="Ashen Oath / "+kind
	m.vertex_color_use_as_albedo=true
	m.vertex_color_is_srgb=true
	m.roughness=SURFACE[kind][0]
	m.metallic=SURFACE[kind][1]
	m.metallic_specular=SURFACE[kind][2]
	if kind in ["linen","cloth","leather","bark","hair","hide"]:
		var img:=Image.create(48,48,false,Image.FORMAT_L8)
		# Periodic warp and weft, or aligned grooves for swept strands. No
		# directional lighting is stored in the material.
		for row in 48:
			for col in 48:
				var u:=TAU*col/48.0
				var v:=TAU*row/48.0
				var nap:=.935+.021*cos(16*u+v)*sin(16*v)+.037*cos(23*v+11*u)+.024*sin(12*u-4*v)
				if kind=="hair":
					nap=.88+.066*sin(u*11+sin(v))+.05*cos(u*17+1.2*sin(v*2))+.07*cos(u*4+.9*sin(v))
				elif kind in ["hide","leather","bark"]:
					nap=.94+.036*cos(5*u+3*v)*sin(9*v+cos(3*u))+.022*sin(11*u-15*v)
				img.set_pixel(col,row,Color(nap,nap,nap))
		img.generate_mipmaps()
		m.albedo_texture=ImageTexture.create_from_image(img)
		m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if kind in ["cloth","hair","linen","leather","hide"]:
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
	return m
