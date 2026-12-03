extends SceneTree
## Bake one garment-space repair, using the same Skin bind slots as the native C05.
const MODEL := "widow_elna|res://assets_external/design_pack_v1/humans/C05_Widow_Elna.glb"
const OUT := "res://assets/characters/elna_elbow_patch.res"

func _initialize() -> void:
	var dir := OS.get_cmdline_user_args()[0]
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("patch.json")))
	var actors: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var actor := (load(actors[MODEL].path) as PackedScene).instantiate()
	var body := actor.find_child("C05_MotionFittedAssembly",true,false) as MeshInstance3D
	var slots := {}
	for i in body.skin.get_bind_count(): slots[str(body.skin.get_bind_name(i))]=i
	var binds := PackedInt32Array()
	for key: String in d.names: binds.append(int(slots.get(key,-1)))
	actor.free()
	var wool := StandardMaterial3D.new()
	wool.resource_name = "Sun-faded plum and brown wool"
	wool.albedo_texture = _texture(dir.path_join("wool.png"))
	wool.normal_enabled = true
	wool.normal_texture = _texture(dir.path_join("nap.png"))
	wool.normal_scale = .55
	wool.roughness = .96
	wool.metallic_specular = .24
	wool.vertex_color_use_as_albedo = true
	var thread := StandardMaterial3D.new()
	thread.resource_name = "Faded overcast and four later stitches"
	thread.vertex_color_use_as_albedo = true
	thread.vertex_color_is_srgb = true
	thread.roughness = .95
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Elna’s darned left dress sleeve"
	if not _surface(mesh,"Reused twill",d.patch,binds,wool) or not _surface(mesh,"Hemming and loose fibres",d.thread,binds,thread):
		push_error("Missing a native C05 sleeve binding")
		quit(1)
		return
	var center := Vector3(d.center[0],d.center[1],d.center[2])
	var center_binds := PackedInt32Array()
	var center_weights := PackedFloat32Array()
	var labels: Array[String] = []
	for i in d.binds.size():
		if float(d.weights[i])<.000001: continue
		var b: int=d.binds[i]
		center_binds.append(binds[b])
		center_weights.append(d.weights[i])
		labels.append(d.names[b])
	mesh.set_meta("mend_center",center)
	mesh.set_meta("mend_bindings",center_binds)
	mesh.set_meta("mend_weights",center_weights)
	var status := ResourceSaver.save(mesh,OUT,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if status==OK: print("Baked ",OUT," center ",center," weights ",labels," ",center_weights)
	else: push_error(error_string(status))
	quit(status)

func _texture(path: String) -> PortableCompressedTexture2D:
	var image := Image.load_from_file(path)
	image.generate_mipmaps()
	var tex := PortableCompressedTexture2D.new()
	tex.set_keep_compressed_buffer(true)
	tex.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	return tex

func _surface(mesh: ArrayMesh, title: String, data: Dictionary, map: PackedInt32Array, material: Material) -> bool:
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	var p := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var colour := PackedColorArray()
	var tangent := PackedFloat32Array()
	for i in range(0,data.p.size(),3):
		p.append(Vector3(data.p[i],data.p[i+1],data.p[i+2]))
		var normal := Vector3(data.n[i],data.n[i+1],data.n[i+2]).normalized()
		n.append(normal)
		var along := Vector3(1.,-.14,0).slide(normal).normalized()
		if along.is_zero_approx(): along=Vector3.UP.slide(normal).normalized()
		tangent.append_array(PackedFloat32Array([along.x,along.y,along.z,-1.]))
		colour.append(Color(data.col[i],data.col[i+1],data.col[i+2]))
	for i in range(0,data.uv.size(),2): uv.append(Vector2(data.uv[i],data.uv[i+1]))
	var bones := PackedInt32Array()
	for i in data.j.size():
		var idx := map[int(data.j[i])]
		if idx<0 and float(data.w[i])>.000001: return false
		bones.append(maxi(0,idx))
	arr[Mesh.ARRAY_VERTEX]=p; arr[Mesh.ARRAY_NORMAL]=n;arr[Mesh.ARRAY_TANGENT]=tangent
	arr[Mesh.ARRAY_COLOR]=colour;arr[Mesh.ARRAY_TEX_UV]=uv
	arr[Mesh.ARRAY_BONES]=bones;arr[Mesh.ARRAY_WEIGHTS]=PackedFloat32Array(data.w)
	arr[Mesh.ARRAY_INDEX]=PackedInt32Array(data.i)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	var slot:=mesh.get_surface_count()-1
	mesh.surface_set_name(slot,title)
	mesh.surface_set_material(slot,material)
	return true
