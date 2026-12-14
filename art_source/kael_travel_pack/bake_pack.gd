extends SceneTree

const KEY := "player_kael|res://assets_external/design_pack_v1/humans/P01_Kael.glb"
const BODY := "P01_MotionFittedAssembly"
const BASE := "res://assets/characters/kael_travel_pack"
const TINT := {"waxed canvas":"#8b8164","oil rubbed hide":"#65503f","edge binding":"#655b45","linen stitch":"#b1a78c","old buckle":"#877358"}

func _initialize() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	var actors: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var actor: Node=load(str(actors[KEY].path)).instantiate()
	var human:=actor.find_child(BODY,true,false) as MeshInstance3D
	var bindings: Dictionary={}
	for i in human.skin.get_bind_count(): bindings[str(human.skin.get_bind_name(i))]=i
	actor.free()
	var mats := _materials(folder)
	for pose: String in ["carried","ground"]:
		var data: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(folder.path_join(pose+".json")))
		var worn:=pose=="carried"
		var mesh:=ArrayMesh.new()
		mesh.resource_name="Kael’s travelling pack • "+pose
		if worn:
			mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_RELATIVE
			mesh.add_blend_shape("LoadSettles")
			mesh.add_blend_shape("LoadSwings")
		var table: Array=[]
		for bone: String in data.bones: table.append(int(bindings.get(bone,-1)))
		for key: String in data.parts:
			var part: Dictionary=data.parts[key]
			var a: Array=[]
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = _vectors(part.p,0. if worn else -.006)
			a[Mesh.ARRAY_NORMAL] = _vectors(part.n,0.)
			var uv:=PackedVector2Array()
			for i in range(0,part.uv.size(),2): uv.append(Vector2(part.uv[i],part.uv[i+1]))
			a[Mesh.ARRAY_TEX_UV]=uv
			var cols:=PackedColorArray()
			for shade: float in part.c: cols.append(Color(shade,shade,shade))
			a[Mesh.ARRAY_COLOR]=cols
			a[Mesh.ARRAY_INDEX]=PackedInt32Array(part.i)
			if worn:
				var binds:=PackedInt32Array()
				for i in part.j.size():
					var bi: int=table[int(part.j[i])]
					if bi<0 and part.w[i]>.00001:
						push_error("Missing retained Kael skin binding "+str(data.bones[int(part.j[i])]))
						quit(1)
						return
					binds.append(maxi(0,bi))
				a[Mesh.ARRAY_BONES]=binds
				a[Mesh.ARRAY_WEIGHTS]=PackedFloat32Array(part.w)
			var shapes: Array = []
			if worn:
				for target: String in ["settle","swing"]:
					var shape: Array = []
					shape.resize(Mesh.ARRAY_MAX)
					shape[Mesh.ARRAY_VERTEX]=_vectors(part[target],0.)
					shape[Mesh.ARRAY_NORMAL]=_vectors(part["n"+target],0.)
					shapes.append(shape)
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,shapes)
			var at:=mesh.get_surface_count()-1
			mesh.surface_set_name(at,key)
			mesh.surface_set_material(at,mats[key])
		mesh.set_meta("pack_body_origin",Vector3(data.base[0],data.base[1],data.base[2]) if worn else Vector3.ZERO)
		mesh.set_meta("outer_face",Vector3(.63,0,-.78).normalized() if worn else Vector3.BACK)
		var output:=BASE+(".res" if worn else "_ground.res")
		var result:=ResourceSaver.save(mesh,output,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
		print("Baked ",output," origin=",mesh.get_meta("pack_body_origin")," bounds=",mesh.get_aabb()," ",error_string(result))
		if result!=OK:
			quit(result)
			return
	quit()

func _vectors(values: Array,raise: float) -> PackedVector3Array:
	var points:=PackedVector3Array()
	for i in range(0,values.size(),3): points.append(Vector3(values[i],values[i+1]+raise,values[i+2]))
	return points

func _materials(folder: String) -> Dictionary:
	var texs: Dictionary={}
	for key: String in ["weave","hide"]:
		var im:=Image.load_from_file(folder.path_join(key+".png"))
		im.generate_mipmaps()
		var tex:=PortableCompressedTexture2D.new()
		tex.set_keep_compressed_buffer(true)
		tex.create_from_image(im,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
		texs[key]=tex
	var mats: Dictionary={}
	for key: String in TINT:
		var m:=StandardMaterial3D.new()
		m.resource_name="Road pack — "+key
		m.albedo_color=Color(TINT[key])
		m.vertex_color_use_as_albedo=true
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
		m.roughness=.86 if key=="oil rubbed hide" else .93
		if key=="waxed canvas" or key=="oil rubbed hide":
			m.albedo_texture=texs["weave" if key=="waxed canvas" else "hide"]
		if key=="old buckle":
			m.roughness=.73
			m.metallic=.52
		mats[key]=m
	return mats
