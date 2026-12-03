extends SceneTree
const ID := "nessa|res://assets_external/design_pack_v1/humans/C11_Nessa.glb"
const OUT := "res://assets/characters/nessas_baking_kerchief.res"

func _initialize() -> void:
	var folder:=OS.get_cmdline_user_args()[0]
	var book: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var actor: Node=load(str(book[ID].path)).instantiate()
	var body:=actor.find_child("C11_MotionFittedAssembly",true,false) as MeshInstance3D
	var head: int=-1
	for i in body.skin.get_bind_count():
		if body.skin.get_bind_name(i)==&"Head": head=i
	if head<0:
		actor.free()
		quit(1)
		return
	var cut: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("cut.json")))
	var p:=PackedVector3Array()
	var n:=PackedVector3Array()
	var u:=PackedVector2Array()
	var c:=PackedColorArray()
	var bones:=PackedInt32Array()
	var weights:=PackedFloat32Array()
	var index:=PackedInt32Array()
	for i: int in cut.p.size():
		p.append(_v(cut.p[i]))
		n.append(_v(cut.n[i]))
		u.append(Vector2(cut.uv[i][0],cut.uv[i][1]))
		c.append(Color(cut.color[i][0],cut.color[i][1],cut.color[i][2]))
		bones.append_array(PackedInt32Array([head,0,0,0]))
		weights.append_array(PackedFloat32Array([1.,0.,0.,0.]))
	for f: Array in cut.tri: index.append_array(PackedInt32Array([int(f[0]),int(f[2]),int(f[1])]))
	var arrays: Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=p
	arrays[Mesh.ARRAY_NORMAL]=n
	arrays[Mesh.ARRAY_TEX_UV]=u
	arrays[Mesh.ARRAY_COLOR]=c
	arrays[Mesh.ARRAY_BONES]=bones
	arrays[Mesh.ARRAY_WEIGHTS]=weights
	arrays[Mesh.ARRAY_INDEX]=index
	var linen:=Image.load_from_file(folder.path_join("linen.png"))
	linen.generate_mipmaps()
	var mat:=StandardMaterial3D.new()
	mat.resource_name="Washed flax, folded on the bias"
	mat.albedo_texture=ImageTexture.create_from_image(linen)
	mat.vertex_color_use_as_albedo=true
	mat.roughness=.94
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	var item:=ArrayMesh.new()
	item.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	item.surface_set_name(0,"NessasTiedLinen")
	item.surface_set_material(0,mat)
	actor.free()
	var result:=ResourceSaver.save(item,OUT,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if result==OK: print("Nessa's folded baker's linen ",item.get_aabb())
	quit(result)

func _v(a:Array)->Vector3:
	return Vector3(a[0],a[1],a[2])
