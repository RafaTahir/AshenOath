extends SceneTree
const OUT := "res://assets/characters/wychwood_raider_freight_boards.res"
const ID := "wychwood_raider_creature|res://assets_external/design_pack_v1/creatures/M19_Wychwood_Raider.glb"

func _initialize() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	var book: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var actor: Node=load(str(book[ID].path)).instantiate()
	var body:=actor.find_child("M19_Connected_Anatomy_SkinnedAssembly",true,false) as MeshInstance3D
	var binding: Dictionary={}
	for i in body.skin.get_bind_count(): binding[str(body.skin.get_bind_name(i))]=i
	var data: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("cut.json")))
	var timber:=Image.load_from_file(folder.path_join("freight.png"))
	timber.generate_mipmaps()
	var tex:=ImageTexture.create_from_image(timber)
	tex.resource_name="Split timber with old freight marks"
	var result:=ArrayMesh.new()
	for key: String in data.parts:
		var part: Dictionary=data.parts[key]
		var surface:=SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i: int in part.p.size():
			var k: int=i+(1 if i%3==1 else (-1 if i%3==2 else 0))
			surface.set_bones(PackedInt32Array([int(binding[part.bone[k]]),0,0,0]))
			surface.set_weights(PackedFloat32Array([1.,0.,0.,0.]))
			surface.set_uv(Vector2(part.uv[k][0],part.uv[k][1]))
			surface.set_normal(_v(part.n[k]))
			surface.set_color(Color(part.c[k][0],part.c[k][1],part.c[k][2]))
			surface.add_vertex(_v(part.p[k]))
		surface.index()
		surface.commit(result)
		var mat:=StandardMaterial3D.new()
		mat.resource_name=key
		mat.vertex_color_use_as_albedo=true
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		mat.roughness=.92 if key=="Split freight timber" else .72
		if key=="Split freight timber": mat.albedo_texture=tex
		var index:=result.get_surface_count()-1
		result.surface_set_name(index,key)
		result.surface_set_material(index,mat)
	result.set_meta("face",_v(data.marks.face))
	result.set_meta("freight",_v(data.marks.freight))
	actor.free()
	var saved:=ResourceSaver.save(result,OUT,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if saved==OK: print("Cart Raider face wood ",result.get_meta("face")," and front freight mark ",result.get_meta("freight"))
	quit(saved)

func _v(a:Array)->Vector3:
	return Vector3(a[0],a[1],a[2])
