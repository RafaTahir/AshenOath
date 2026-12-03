extends SceneTree
## Native P01 paint and one floor-space transfer taken from the same shoe.
const SOURCE := "res://assets_external/characters_prepared/opening/1fec61ee4b81b380819ea472.scn"
const OUT := "res://assets/characters/kaels_bakery_boot.res"


func _initialize() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	var model: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("boot.json")))
	var person := (load(SOURCE) as PackedScene).instantiate()
	var body := person.find_child("P01_MotionFittedAssembly",true,false) as MeshInstance3D
	var rig := body.get_node(body.skeleton) as Skeleton3D
	var by_name := {}
	for bind in body.skin.get_bind_count():
		var key := body.skin.get_bind_name(bind)
		if key==&"" and body.skin.get_bind_bone(bind)>=0: key=rig.get_bone_name(body.skin.get_bind_bone(bind))
		by_name[String(key)]=bind
	if not by_name.has("foot_r") or not by_name.has("ball_r") or (body.mesh as ArrayMesh).surface_find_by_name("Kael_MI_Peasant")<0:
		push_error("Kael's original right boot skin is required.")
		person.free()
		quit(1)
		return
	var p:=PackedVector3Array()
	var n:=PackedVector3Array()
	var c:=PackedColorArray()
	var slots:=PackedInt32Array()
	var ws:=PackedFloat32Array()
	for i: int in range(model.p.size()/3):
		p.append(_triple(model.p,i))
		n.append(_triple(model.n,i))
		var j:=i*4
		c.append(Color(model.c[j],model.c[j+1],model.c[j+2],model.c[j+3]))
		for k in 4:
			var w:=float(model.w[j+k])
			var name_on_rig:String=model.names[int(model.bind[j+k])]
			if w>0. and not by_name.has(name_on_rig):
				push_error("P01 boot weight absent: "+name_on_rig)
				person.free()
				quit(1)
				return
			slots.append(by_name.get(name_on_rig,by_name["foot_r"]))
			ws.append(w)
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=p
	arrays[Mesh.ARRAY_NORMAL]=n
	arrays[Mesh.ARRAY_COLOR]=c
	arrays[Mesh.ARRAY_BONES]=slots
	arrays[Mesh.ARRAY_WEIGHTS]=ws
	arrays[Mesh.ARRAY_INDEX]=PackedInt32Array(model.i)
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var dirt:=StandardMaterial3D.new()
	dirt.resource_name="Road clay pressed into a leather welt"
	dirt.vertex_color_use_as_albedo=true
	dirt.vertex_color_is_srgb=true
	dirt.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	dirt.roughness=.62
	dirt.metallic_specular=.32
	mesh.surface_set_material(0,dirt)
	mesh.surface_set_name(0,"RightHeelAndWelt")
	mesh.resource_name="Kael's muddy bakery heel"
	var mark:Dictionary=model.mark
	var samples:Array[Dictionary]=[]
	for source:Array in mark.samples:
		samples.append({"bone":StringName(source[0]),"weight":float(source[1]),"point":_triple(source[2],0),"normal":_triple(source[3],0)})
	mesh.set_meta("heel",{"point":_triple(mark.point,0),"normal":_triple(mark.normal,0),"samples":samples})
	var center:=_triple(model.foot,0)
	mesh.set_meta("foot",center)
	mesh.set_meta("foot_inverse",body.skin.get_bind_pose(by_name["foot_r"]))
	var target:=_triple(model.print_mark,0)-center
	target.y=0.
	mesh.set_meta("print_mark",target)
	var x1:=float(model.print_rect[0])-center.x
	var x2:=float(model.print_rect[1])-center.x
	var z1:=float(model.print_rect[2])-center.z
	var z2:=float(model.print_rect[3])-center.z
	var corners:=PackedVector3Array([Vector3(x1,0,z1),Vector3(x2,0,z1),Vector3(x2,0,z2),Vector3(x1,0,z2)])
	mesh.set_meta("print_corners",corners)
	mesh.set_meta("print",_stamp(folder,corners))
	person.free()
	var err:=ResourceSaver.save(mesh,OUT,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if err==OK: print("Cooked native right heel ",mesh.get_meta("heel").point," facing ",mesh.get_meta("heel").normal,". Exposed transfer ",target," from the planted heel.")
	else: push_error(error_string(err))
	quit(err)


func _triple(arr:Array,i:int) -> Vector3:
	return Vector3(arr[3*i],arr[3*i+1],arr[3*i+2])


func _stamp(folder:String,p:PackedVector3Array) -> ArrayMesh:
	var image:=Image.load_from_file(folder.path_join("stamp.png"))
	image.generate_mipmaps()
	var texture:=PortableCompressedTexture2D.new()
	texture.keep_compressed_buffer=true
	texture.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	var color:=StandardMaterial3D.new()
	color.resource_name="A damp broken heel print on the entry ground"
	color.albedo_texture=texture
	color.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	color.roughness=.77
	color.metallic_specular=.20
	color.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var surf:=SurfaceTool.new()
	surf.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		surf.set_normal(Vector3.UP)
		surf.set_uv([Vector2(0,1),Vector2.ONE,Vector2(1,0),Vector2.ZERO][i])
		surf.add_vertex(p[i])
	for i in [0,1,2,0,2,3]: surf.add_index(i)
	surf.set_material(color)
	var piece:=surf.commit()
	piece.resource_name="Impression of the outer P01 heel"
	return piece
