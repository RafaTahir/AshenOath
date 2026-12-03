extends SceneTree

const DEST := "res://assets/narrative_props/greyfen/rook_loaf_handoff.scn"
var folder: String

func _initialize() -> void:
	folder = OS.get_cmdline_user_args()[0]
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("loaf.json")))
	var root:=Node3D.new()
	root.name="TheWarmLoaf"
	for id in ["rook","kael"]:
		var row: Dictionary=data[id]
		var hand:=MeshInstance3D.new()
		hand.name="RooksHand" if id=="rook" else "KaelsHand"
		hand.mesh=_arm(row)
		root.add_child(hand)
		hand.owner=root
		var contact:=Marker3D.new()
		contact.name="SupportingSkin"
		contact.position=Vector3(row.support[0],row.support[1],row.support[2])
		hand.add_child(contact)
		contact.owner=root
	var bread:=MeshInstance3D.new()
	bread.name="NessasLoaf"
	bread.mesh=_bread(data.loaf)
	root.add_child(bread)
	bread.owner=root
	var pack:=PackedScene.new()
	var err:=pack.pack(root)
	if err==OK: err=ResourceSaver.save(pack,DEST,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Road loaf ",error_string(err)," • Rook support ",data.rook.support," • Kael support ",data.kael.support)
	root.free()
	quit(err)

func _arm(row: Dictionary) -> ArrayMesh:
	var art:=ArrayMesh.new()
	art.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
	art.add_blend_shape("RelaxFingers")
	var bounds:=AABB()
	var init:=false
	for part: Dictionary in row.surfaces:
		var base: Array=[]
		base.resize(Mesh.ARRAY_MAX)
		base[Mesh.ARRAY_VERTEX]=_v3(part.p0)
		base[Mesh.ARRAY_NORMAL]=_v3(part.n0)
		base[Mesh.ARRAY_TANGENT]=PackedFloat32Array(part.t0)
		base[Mesh.ARRAY_TEX_UV]=_v2(part.uv)
		base[Mesh.ARRAY_INDEX]=PackedInt32Array(part.tri)
		var shape: Array=[]
		shape.resize(Mesh.ARRAY_MAX)
		shape[Mesh.ARRAY_VERTEX]=_v3(part.p1)
		shape[Mesh.ARRAY_NORMAL]=_v3(part.n1)
		shape[Mesh.ARRAY_TANGENT]=PackedFloat32Array(part.t1)
		var shapes: Array[Array]=[shape]
		art.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,base,shapes)
		for phase: Array in [base,shape]:
			for p: Vector3 in phase[Mesh.ARRAY_VERTEX]:
				bounds=bounds.expand(p) if init else AABB(p,Vector3.ZERO)
				init=true
		var mat:=StandardMaterial3D.new()
		mat.albedo_texture=_texture(part.baseColorTexture,false)
		mat.normal_texture=_texture(part.normalTexture,true)
		mat.normal_enabled=mat.normal_texture!=null
		mat.normal_scale=.82
		mat.roughness=.88
		mat.roughness_texture=_texture(part.metallicRoughnessTexture,false)
		mat.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		mat.resource_name=part.name
		var index:=art.get_surface_count()-1
		art.surface_set_material(index,mat)
		art.surface_set_name(index,part.name)
	art.custom_aabb=bounds.grow(.002)
	return art

func _bread(row: Dictionary) -> ArrayMesh:
	var base: Array=[]
	base.resize(Mesh.ARRAY_MAX)
	base[Mesh.ARRAY_VERTEX]=_v3(row.p)
	base[Mesh.ARRAY_NORMAL]=_v3(row.n)
	base[Mesh.ARRAY_INDEX]=PackedInt32Array(row.tri)
	var color:=PackedColorArray()
	for i in range(0,row.color.size(),3): color.append(Color(row.color[i],row.color[i+1],row.color[i+2]))
	base[Mesh.ARRAY_COLOR]=color
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,base)
	var crust:=StandardMaterial3D.new()
	crust.vertex_color_use_as_albedo=true
	crust.vertex_color_is_srgb=true
	crust.roughness=.91
	mesh.surface_set_name(0,"Browned hearth crust and two flour splits")
	mesh.surface_set_material(0,crust)
	return mesh

func _texture(path: String, normal: bool) -> Texture2D:
	if path.is_empty(): return null
	var image:=Image.load_from_file(folder.path_join(path))
	if image==null or image.is_empty(): return null
	image.generate_mipmaps(normal)
	var tex:=PortableCompressedTexture2D.new()
	tex.set_keep_compressed_buffer(true)
	tex.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY,normal,.94)
	return tex

func _v3(raw: Array) -> PackedVector3Array:
	var v:=PackedVector3Array()
	for i in range(0,raw.size(),3): v.append(Vector3(raw[i],raw[i+1],raw[i+2]))
	return v

func _v2(raw: Array) -> PackedVector2Array:
	var v:=PackedVector2Array()
	for i in range(0,raw.size(),2): v.append(Vector2(raw[i],raw[i+1]))
	return v
