extends SceneTree

const SOURCE := "bog_wretch_creature|res://assets_external/design_pack_v1/creatures/M03_Bog_Wretch.glb"
const FOLDER := "res://assets/characters/bog_wretch/"
const FACES := [&"PackedSilt", &"WetRibbonWeed"]

func _initialize() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=1:
		push_error("Use fit_marsh_arm.py to transfer the original right forearm and cut the fallen fork.")
		quit(1)
		return
	var cut: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var actors: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var native: Node=(load(actors[SOURCE].path) as PackedScene).instantiate()
	var body: MeshInstance3D
	for part: MeshInstance3D in native.find_children("*","MeshInstance3D",true,false):
		if part.mesh is ArrayMesh and (part.mesh as ArrayMesh).surface_find_by_name("M03_WaterloggedOliveHide")>=0:
			body=part
			break
	if body==null or body.skin==null:
		push_error("Missing registered M03 forearm skin")
		native.free()
		quit(1)
		return
	var rig:=body.get_node_or_null(body.skeleton) as Skeleton3D
	var slots:={}
	for i in body.skin.get_bind_count():
		var b:=body.skin.get_bind_name(i)
		if b==&"" and body.skin.get_bind_bone(i)>=0:b=rig.get_bone_name(body.skin.get_bind_bone(i))
		slots[str(b)]=i
	var names: Array=cut.bones
	var joints:=PackedInt32Array()
	for name_of_bone: String in names: joints.append(slots.get(name_of_bone,-1))
	var body_name:=body.name
	native.free()
	var swatches:=[_swatch(false),_swatch(true)]
	for fitted: bool in [true,false]:
		var series: Array=cut.fitted if fitted else cut.shed
		var mesh:=ArrayMesh.new()
		mesh.resource_name="Wretch's weed and silt forearm" if fitted else "A fallen fork of marsh weed"
		for i in 2:
			var raw: Dictionary=series[i]
			var a:=[]
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX]=_v3(raw.p)
			a[Mesh.ARRAY_NORMAL]=_v3(raw.n)
			a[Mesh.ARRAY_TANGENT]=PackedFloat32Array(raw.t)
			a[Mesh.ARRAY_COLOR]=_colors(raw.c)
			var uv:=PackedVector2Array()
			for k in range(0,raw.uv.size(),2):uv.append(Vector2(raw.uv[k],raw.uv[k+1]))
			a[Mesh.ARRAY_TEX_UV]=uv
			a[Mesh.ARRAY_INDEX]=PackedInt32Array(raw.i)
			if fitted:
				var binds:=PackedInt32Array()
				for k in raw.j.size():
					var slot:=joints[int(raw.j[k])]
					if slot<0 and float(raw.w[k])>.000001:
						push_error("Missing a used right-arm joint")
						quit(1)
						return
					binds.append(maxi(0,slot))
				a[Mesh.ARRAY_BONES]=binds
				a[Mesh.ARRAY_WEIGHTS]=PackedFloat32Array(raw.w)
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
			mesh.surface_set_name(i,FACES[i])
			mesh.surface_set_material(i,swatches[i])
		var pin: Dictionary=cut.arm_pin if fitted else cut.fallen_pin
		mesh.set_meta(&"fork",{"point":_v3(pin.point)[0],"normal":_v3(pin.normal)[0],"bind":int(slots["lowerarm_r"]) if fitted else -1})
		if fitted:mesh.set_meta(&"source_mesh",body_name)
		var path:=FOLDER+("bog_wretch_marsh_arm.res" if fitted else "shed_marsh_weed.res")
		var err:=ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
		if err!=OK:
			push_error(error_string(err))
			quit(err)
			return
		print(path," on ",body_name,"; AABB ",mesh.get_aabb(),"; fork ",mesh.get_meta(&"fork"))
		if not fitted:
			var reach:=0.
			for i in mesh.get_surface_count():
				var points: PackedVector3Array=mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
				for point in points:reach=maxf(reach,Vector2(point.x,point.z).length())
			print("Fallen fork ground radius ",reach)
	quit(0)

func _v3(values: Array) -> PackedVector3Array:
	var result:=PackedVector3Array()
	for i in range(0,values.size(),3):result.append(Vector3(values[i],values[i+1],values[i+2]))
	return result

func _colors(values: Array) -> PackedColorArray:
	var colors:=PackedColorArray()
	for i in range(0,values.size(),3):colors.append(Color(values[i],values[i+1],values[i+2]))
	return colors

func _swatch(blade: bool) -> StandardMaterial3D:
	var mat:=StandardMaterial3D.new()
	mat.resource_name="Water-worn, split weed" if blade else "Packed olive-black silt"
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.roughness=1.
	mat.metallic_specular=.42 if blade else .32
	if blade:mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	var height:=Image.create_empty(144,144,false,Image.FORMAT_RGB8)
	var rough:=Image.create_empty(144,144,false,Image.FORMAT_RGB8)
	var noise:=FastNoiseLite.new()
	noise.seed=2008
	noise.frequency=1.
	for y in 144:
		for x in 144:
			var u:=(x+.5)/144.
			var v:=(y+.5)/144.
			var a:=TAU*u
			var b:=TAU*v
			var code:=Vector3(cos(a)*(3.4+.7*cos(b)),sin(a)*(3.4+.7*cos(b)),1.7*sin(b))
			var wet:=noise.get_noise_3dv(code)
			var fleck:=noise.get_noise_3dv(code*5.)
			var relief:=.44+.245*wet+.155*fleck+.044*noise.get_noise_3dv(code*15.)
			var dry:=.52+.15*wet+.13*fleck
			if blade:
				var cross_rib:=absf(2.*u-1.)
				var veins:=.5+.5*cos(TAU*(14.*u+.11*sin(5.*b)+.23*cross_rib))
				var midrib:=exp(-pow(cross_rib/.073,2.))
				relief=.33+.37*midrib+.09*veins+.059*wet+.02*fleck
				dry=.32+.071*wet+.038*veins+.043*cross_rib
			height.set_pixel(x,y,Color(relief,relief,relief))
			rough.set_pixel(x,y,Color(dry,dry,dry))
	height.bump_map_to_normal_map(1.5 if blade else 2.6)
	mat.normal_enabled=true
	mat.normal_texture=_texture(height)
	mat.normal_scale=.74
	mat.roughness_texture=_texture(rough)
	mat.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
	return mat

func _texture(image: Image) -> PortableCompressedTexture2D:
	image.generate_mipmaps()
	var texture:=PortableCompressedTexture2D.new()
	texture.set_keep_compressed_buffer(true)
	texture.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	return texture
