extends SceneTree

const KEY := "nessa|res://assets_external/design_pack_v1/humans/C11_Nessa.glb"
const OUT := "res://assets/characters/nessa_oven_cuffs.res"

func _initialize() -> void:
	var dir:=OS.get_cmdline_user_args()[0]
	var data: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("cuffs.json")))
	var actors: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var actor: Node=(load(actors[KEY].path) as PackedScene).instantiate()
	var body:=actor.find_child("C11_MotionFittedAssembly",true,false) as MeshInstance3D
	var slots: Dictionary={}
	for i in body.skin.get_bind_count(): slots[String(body.skin.get_bind_name(i))]=i
	var map:=PackedInt32Array()
	for name_: String in data.names: map.append(int(slots.get(name_,-1)))
	actor.free()
	var mesh:=ArrayMesh.new()
	mesh.resource_name="Nessa’s turned bakery linen"
	var cloth:=StandardMaterial3D.new()
	cloth.resource_name="Scoured linen, toasted selvedge"
	cloth.albedo_texture=_texture(dir.path_join("linen.png"))
	cloth.normal_enabled=true
	cloth.normal_texture=_texture(dir.path_join("normal.png"))
	cloth.normal_scale=.53
	cloth.roughness=.94
	cloth.metallic_specular=.18
	cloth.vertex_color_use_as_albedo=true
	cloth.vertex_color_is_srgb=true
	var thread:=StandardMaterial3D.new()
	thread.resource_name="Linen thread and a blue woven mend"
	thread.roughness=.97
	thread.vertex_color_use_as_albedo=true
	thread.vertex_color_is_srgb=true
	if not _surface(mesh,"Turned cuffs",data.cloth,cloth,map) or not _surface(mesh,"Blue darn and scorched threads",data.threads,thread,map):
		quit(1)
		return
	for key: String in data.marks:
		var mark: Array=data.marks[key]
		var binds:=PackedInt32Array()
		var weights:=PackedFloat32Array()
		for i in mark[1].size():
			if float(mark[2][i])>.000001:
				binds.append(map[int(mark[1][i])])
				weights.append(float(mark[2][i]))
		mesh.set_meta(key+"_center",Vector3(mark[0][0],mark[0][1],mark[0][2]))
		mesh.set_meta(key+"_bindings",binds)
		mesh.set_meta(key+"_weights",weights)
	var result:=ResourceSaver.save(mesh,OUT,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Baked ",OUT," at ",mesh.get_meta("scorch_center")," and ",mesh.get_meta("mend_center")," ",error_string(result))
	quit(result)

func _texture(file: String) -> Texture2D:
	var pixels:=Image.load_from_file(file)
	pixels.generate_mipmaps()
	var packed:=PortableCompressedTexture2D.new()
	packed.set_keep_compressed_buffer(true)
	packed.create_from_image(pixels,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	return packed

func _surface(mesh: ArrayMesh,key: String,data: Dictionary,material: Material,map: PackedInt32Array) -> bool:
	var arr: Array=[]
	arr.resize(Mesh.ARRAY_MAX)
	var points:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var tangent:=PackedFloat32Array()
	var shade:=PackedColorArray()
	for i in range(0,data.p.size(),3):
		points.append(Vector3(data.p[i],data.p[i+1],data.p[i+2]))
		var normal:=Vector3(data.n[i],data.n[i+1],data.n[i+2]).normalized()
		normals.append(normal)
		var along:=normal.cross(Vector3.RIGHT).normalized()
		if along.is_zero_approx(): along=Vector3.UP.slide(normal).normalized()
		tangent.append_array(PackedFloat32Array([along.x,along.y,along.z,1. if data.p[i]<0. else -1.]))
		shade.append(Color(data.col[i],data.col[i+1],data.col[i+2]))
	var uv:=PackedVector2Array()
	for i in range(0,data.uv.size(),2): uv.append(Vector2(data.uv[i],data.uv[i+1]))
	var joints:=PackedInt32Array()
	for i in data.j.size():
		var index:=map[int(data.j[i])]
		if index<0 and float(data.w[i])>.000001: return false
		joints.append(maxi(0,index))
	arr[Mesh.ARRAY_VERTEX]=points
	arr[Mesh.ARRAY_NORMAL]=normals
	arr[Mesh.ARRAY_TANGENT]=tangent
	arr[Mesh.ARRAY_COLOR]=shade
	arr[Mesh.ARRAY_TEX_UV]=uv
	arr[Mesh.ARRAY_BONES]=joints
	arr[Mesh.ARRAY_WEIGHTS]=PackedFloat32Array(data.w)
	arr[Mesh.ARRAY_INDEX]=PackedInt32Array(data.i)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	var index:=mesh.get_surface_count()-1
	mesh.surface_set_name(index,key)
	mesh.surface_set_material(index,material)
	return true
