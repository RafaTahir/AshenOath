extends SceneTree

const ACTOR := "anwen|res://assets_external/design_pack_v1/humans/C01_Anwen.glb"
const OUT := "res://assets/characters/anwens_freight_bill.res"
const NX := 22
const NY := 14
const GRIP := Vector3(.087,.037,0.)

func _shape(u: float, v: float, angle: float) -> Vector3:
	var x := .194 * (u-.5)
	var y := .135 * (.5-v)
	x += .00038*sin(35.*v+.6)*pow(absf(2.*u-1.),14.)
	y += .00029*sin(41.*u)*pow(absf(2.*v-1.),16.)
	var fold := -.003+.00075*sin(PI*u)
	var hanging := maxf(0.,fold-y)
	var bow := .0027*sin(PI*u)*cos(PI*(v-.22))
	return Vector3(x, y+hanging*(1.-cos(angle)), bow+hanging*sin(angle))

func _arrays(angle: float, with_uv: bool) -> Array:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var coords := PackedVector2Array()
	var faces := PackedInt32Array()
	for face in 2:
		var facing := 1. if face==0 else -1.
		var first := points.size()
		for row in NY+1:
			for col in NX+1:
				var u := float(col)/NX
				var v := float(row)/NY
				var normal := (_shape(u+.0001,v,angle)-_shape(u-.0001,v,angle)).cross(_shape(u,v-.0001,angle)-_shape(u,v+.0001,angle)).normalized()
				points.append(_shape(u,v,angle) + normal*.00013*facing)
				normals.append(normal*facing)
				if not with_uv: continue
				coords.append(Vector2((face+lerpf(.001,.999,u))*.5,lerpf(.001,.999,v)))
				if row==0 or col==0: continue
				var d := first+row*(NX+1)+col
				var a := d-NX-2
				var b := a+1
				var c := d-1
				if face==0: faces.append_array([a,b,d,a,d,c])
				else: faces.append_array([a,d,b,a,c,d])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_NORMAL]=normals
	if with_uv:
		arrays[Mesh.ARRAY_TEX_UV]=coords
		arrays[Mesh.ARRAY_INDEX]=faces
	return arrays

func _pad(body: MeshInstance3D, digit: String, other: String) -> Variant:
	var skin := body.skin
	var bones := {}
	for i in skin.get_bind_count(): bones[String(skin.get_bind_name(i))] = i
	var joint := digit+"_03_l"
	if not bones.has(joint) or not bones.has(digit+"_02_l") or not bones.has(other+"_03_l"): return null
	var bind: Transform3D = skin.get_bind_pose(bones[joint])
	var pivot := bind.affine_inverse().origin
	var previous := skin.get_bind_pose(bones[digit+"_02_l"]).affine_inverse().origin
	var lengthwise := previous.direction_to(pivot)
	var soft_side := pivot.direction_to(skin.get_bind_pose(bones[other+"_03_l"]).affine_inverse().origin).slide(lengthwise).normalized()
	var top := -INF
	var best := Vector3.ZERO
	for surface in body.mesh.get_surface_count():
		var a := body.mesh.surface_get_arrays(surface)
		if a[Mesh.ARRAY_BONES]==null or a[Mesh.ARRAY_WEIGHTS]==null: continue
		var vertices: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var slots: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var stride := slots.size()/vertices.size()
		for k in vertices.size():
			var part := 0.
			for j in stride:
				if slots[k*stride+j]==int(bones[joint]): part += weights[k*stride+j]
			if part < .48: continue
			var delta := vertices[k]-pivot
			var score := delta.dot(lengthwise)*.64 + delta.dot(soft_side)*.77
			if score>top:
				top = score
				best = vertices[k]
	return bind*best if is_finite(top) else null

func _initialize() -> void:
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Bram’s freight bill in Anwen’s hand"
	mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_blend_shape("OpenFold")
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,_arrays(.95,true),[_arrays(.13,false)])
	mesh.surface_set_name(0,"RectoAndVerso")
	var image := Image.load_from_file(OS.get_cmdline_user_args()[0])
	if image==null or image.is_empty():
		quit(ERR_FILE_CANT_READ)
		return
	image.generate_mipmaps()
	var ink := PortableCompressedTexture2D.new()
	ink.set_keep_compressed_buffer(true)
	ink.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY)
	var stock := StandardMaterial3D.new()
	stock.resource_name="Two hands on rag paper"
	stock.albedo_texture=ink
	stock.texture_repeat=false
	stock.roughness=.94
	stock.metallic_specular=.16
	mesh.surface_set_material(0,stock)
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var keeper := (load(str(manifest[ACTOR].path)) as PackedScene).instantiate()
	var body := keeper.find_child("C01_MotionFittedAssembly",true,false) as MeshInstance3D
	if body==null: body=keeper.find_child("Anwen_Review_body",true,false) as MeshInstance3D
	var thumb: Variant = _pad(body,"thumb","index") if body!=null else null
	var index: Variant = _pad(body,"index","thumb") if body!=null else null
	keeper.free()
	if not thumb is Vector3 or not index is Vector3:
		push_error("No distal skin for the C01 paper grip.")
		quit(ERR_INVALID_DATA)
		return
	mesh.set_meta("thumb_pad",thumb)
	mesh.set_meta("index_pad",index)
	mesh.set_meta("paper_grip",_shape(GRIP.x/.194+.5,.5-GRIP.y/.135,.95))
	var result := ResourceSaver.save(mesh,OUT,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if result==OK: print("Cooked Bram’s freight bill with Anwen’s two pad contacts.")
	quit(result)
