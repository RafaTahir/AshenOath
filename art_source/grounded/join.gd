extends SceneTree
## Directional lighting and world textures are applied by the real zone builder.
## The craft file only contains compact static buffers, grouped by finish.
var home:=OS.get_environment("AO_STUDIO")+"/"
func _initialize()->void:
	for tag in OS.get_cmdline_user_args():
		build(tag)
	quit()

func build(tag:String) -> void:
	var outlines:Array=JSON.parse_string(FileAccess.get_file_as_string(home+"join/"+tag+".json"))
	var stream:=FileAccess.open(home+"join/"+tag+".bin",FileAccess.READ)
	var mesh:=ArrayMesh.new()
	mesh.resource_name=tag
	for surface:Dictionary in outlines:
		var a:=[]
		a.resize(Mesh.ARRAY_MAX)
		var n:=int(surface.count)
		for attr in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL]:
			var values:=stream.get_buffer(12*n).to_float32_array()
			var vectors:=PackedVector3Array()
			vectors.resize(n)
			for i in n: vectors[i]=Vector3(values[i*3],values[i*3+1],values[i*3+2])
			a[attr]=vectors
		var t:=stream.get_buffer(8*n).to_float32_array()
		var uv:=PackedVector2Array()
		var shades:=PackedColorArray()
		uv.resize(n)
		shades.resize(n)
		var colors:=stream.get_buffer(4*n)
		for i in n:
			uv[i]=Vector2(t[2*i],t[2*i+1])
			shades[i]=Color8(colors[i*4],colors[i*4+1],colors[i*4+2],colors[i*4+3])
		a[Mesh.ARRAY_TEX_UV]=uv
		a[Mesh.ARRAY_COLOR]=shades
		a[Mesh.ARRAY_INDEX]=stream.get_buffer(4*int(surface.indices)).to_int32_array()
		# Tangents for the original truss, tile, stone and earth normal maps.
		var st:=SurfaceTool.new()
		st.create_from_arrays(a,Mesh.PRIMITIVE_TRIANGLES)
		st.generate_tangents()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,st.commit_to_arrays(),[],{},Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		mesh.surface_set_name(mesh.get_surface_count()-1,str(surface.surface))
	assert(stream.get_position()==stream.get_length())
	var path:=home+("out/" if tag in ["keepers","oath_knot"] else "patch/assets/grounded/")+tag+".res"
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS)!=OK:push_error(path)
	print(tag," ",mesh.get_surface_count()," ",mesh.get_aabb()," ",FileAccess.open(path,FileAccess.READ).get_length())
