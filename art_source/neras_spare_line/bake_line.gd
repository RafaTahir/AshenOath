extends SceneTree

const ACTOR := "nera|res://assets_external/design_pack_v1/humans/C12_Nera.glb"
const RESOURCE := "res://assets/characters/neras_spare_line.res"

func _initialize() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=1:
		push_error("lay_line.py supplies the shoulder fit.")
		quit(1)
		return
	var cut: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var actors: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var actor: Node=(load(actors[ACTOR].path) as PackedScene).instantiate()
	var body:=actor.find_child("C12_MotionFittedAssembly",true,false) as MeshInstance3D
	if body==null or body.skin==null:
		push_error("Missing canonical Nera coat")
		actor.free()
		quit(1)
		return
	var rig:=body.get_node_or_null(body.skeleton) as Skeleton3D
	var slots:={}
	for i in body.skin.get_bind_count():
		var joint:=body.skin.get_bind_name(i)
		if joint==&"" and body.skin.get_bind_bone(i)>=0:joint=rig.get_bone_name(body.skin.get_bind_bone(i))
		slots[str(joint)]=i
	actor.free()
	var transfer:=PackedInt32Array()
	for bone_name: String in cut.names:transfer.append(slots.get(bone_name,-1))
	var a:=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=_v3(cut.p)
	a[Mesh.ARRAY_NORMAL]=_v3(cut.n)
	var colors:=PackedColorArray()
	for k in range(0,cut.c.size(),3):colors.append(Color(cut.c[k],cut.c[k+1],cut.c[k+2]))
	a[Mesh.ARRAY_COLOR]=colors
	var uv:=PackedVector2Array()
	for k in range(0,cut.uv.size(),2):uv.append(Vector2(cut.uv[k],cut.uv[k+1]))
	a[Mesh.ARRAY_TEX_UV]=uv
	var slots_out:=PackedInt32Array()
	for i in cut.j.size():
		var slot:=transfer[int(cut.j[i])]
		if slot<0 and float(cut.w[i])>.000001:
			push_error("Missing native C12 coat skin bind: "+str(cut.names[int(cut.j[i])]))
			quit(1)
			return
		slots_out.append(maxi(0,slot))
	a[Mesh.ARRAY_BONES]=slots_out
	a[Mesh.ARRAY_WEIGHTS]=PackedFloat32Array(cut.w)
	a[Mesh.ARRAY_INDEX]=PackedInt32Array(cut.ix)
	var mesh:=ArrayMesh.new()
	mesh.resource_name="Nera’s shoulder-carried spare line"
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],{.014:PackedInt32Array(cut.far)})
	mesh.surface_set_name(0,"One continuous length of three-laid hemp")
	mesh.surface_set_material(0,_hemp())
	for key: String in cut.pins:
		var pin: Dictionary=cut.pins[key]
		var slots_at_contact:=PackedInt32Array()
		for i in pin.j:slots_at_contact.append(maxi(0,transfer[int(i)]))
		var sample:={"point":_v3(pin.point)[0],"normal":_v3(pin.normal)[0],"along":_v3(pin.along)[0],"slots":slots_at_contact,"weights":PackedFloat32Array(pin.w)}
		mesh.set_meta(key,sample)
		print(key," ",sample)
	var err:=ResourceSaver.save(mesh,RESOURCE,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Native C12 spare line ",mesh.get_aabb(),". ",error_string(err))
	quit(err)

func _v3(raw: Array) -> PackedVector3Array:
	var v:=PackedVector3Array()
	for i in range(0,raw.size(),3):v.append(Vector3(raw[i],raw[i+1],raw[i+2]))
	return v

func _hemp() -> StandardMaterial3D:
	var img:=Image.create_empty(192,160,false,Image.FORMAT_RGB8)
	for y in 160:
		for x in 192:
			var u:=(float(x)+.5)/192.
			var v:=(float(y)+.5)/160.
			var lay:=TAU*(3.*u-v)
			var course:=.5+.5*cos(lay)
			var hollow:=pow(1.-course,4.)
			var crown:=pow(course,1.35)
			var tow:=sin(TAU*(27.*u-8.*v)+.78*sin(lay))
			var light:=.868+.081*crown-.23*hollow+.037*tow*course+.019*sin(TAU*(51.*u-16.*v))
			var warp:=.025*cos(TAU*u+.41*sin(TAU*v))
			img.set_pixel(x,y,Color(minf(1.,light+.038+warp),minf(1.,light+.016),minf(1.,light-.012-warp)))
	img.generate_mipmaps()
	var fibre:=PortableCompressedTexture2D.new()
	fibre.set_keep_compressed_buffer(true)
	fibre.create_from_image(img,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	var mat:=StandardMaterial3D.new()
	mat.resource_name="Good working hemp with worn crowns and dark flax whipping"
	mat.albedo_texture=fibre
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.roughness=.89
	mat.metallic_specular=.19
	return mat
