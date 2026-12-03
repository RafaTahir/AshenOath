extends SceneTree

const TOR := "blacksmith_tor|res://assets_external/design_pack_v1/humans/C04_Blacksmith_Tor.glb"
const OUT := "res://assets/characters/tor_forge_hair.res"

func _initialize() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("hair.json")))
	var actors: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var actor: Node=load(str(actors[TOR].path)).instantiate()
	var body:=actor.find_child("C04_MotionFittedAssembly",true,false) as MeshInstance3D
	var slots: Dictionary={}
	for i in body.skin.get_bind_count(): slots[str(body.skin.get_bind_name(i))]=i
	var remap:=PackedInt32Array()
	for key: String in d.names: remap.append(int(slots.get(key,-1)))
	actor.free()
	var image:=Image.load_from_file(folder.path_join("roots.png"))
	image.generate_mipmaps()
	var texture:=PortableCompressedTexture2D.new()
	texture.set_keep_compressed_buffer(true)
	texture.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	var roots:=StandardMaterial3D.new()
	roots.resource_name="Close salt and pepper stubble"
	roots.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	roots.albedo_texture=texture
	roots.texture_repeat=false
	roots.roughness=.94
	roots.metallic_specular=.22
	var stems:=StandardMaterial3D.new()
	stems.resource_name="Scissor-cut charcoal and silver fibres"
	stems.vertex_color_use_as_albedo=true
	stems.vertex_color_is_srgb=true
	stems.roughness=.87
	stems.metallic_specular=.24
	var iron:=StandardMaterial3D.new()
	iron.resource_name="Dull fractured iron"
	iron.vertex_color_use_as_albedo=true
	iron.vertex_color_is_srgb=true
	iron.metallic=.78
	iron.roughness=.46
	iron.cull_mode=BaseMaterial3D.CULL_DISABLED
	var mesh:=ArrayMesh.new()
	mesh.resource_name="Tor's work-cropped temples and nape"
	if not _part(mesh,d.roots,remap,roots,"ClippedStubble") or not _part(mesh,d.hair,remap,stems,"LooseEnds") or not _part(mesh,d.iron,remap,iron,"ForgeFilings"):
		push_error("A C04 skin binding could not be mapped.")
		quit(1)
		return
	var binds:=PackedInt32Array()
	var weights:=PackedFloat32Array()
	var labels:=PackedStringArray()
	for i in d.mark_j.size():
		if float(d.mark_w[i])<.000001: continue
		var j: int=d.mark_j[i]
		binds.append(remap[j])
		weights.append(d.mark_w[i])
		labels.append(d.names[j])
	var centre:=Vector3(d.point[0],d.point[1],d.point[2])
	mesh.set_meta("temple_point",centre)
	mesh.set_meta("temple_binds",binds)
	mesh.set_meta("temple_weights",weights)
	var error:=ResourceSaver.save(mesh,OUT,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if error==OK: print("Baked ",OUT,". Temple ",centre," weights ",labels," ",weights)
	else: push_error(error_string(error))
	quit(error)

func _part(mesh: ArrayMesh, values: Dictionary, map: PackedInt32Array, material: Material, label: String) -> bool:
	var a: Array=[]
	a.resize(Mesh.ARRAY_MAX)
	var pts:=PackedVector3Array()
	var ns:=PackedVector3Array()
	var colors:=PackedColorArray()
	for i in range(0,values.p.size(),3):
		pts.append(Vector3(values.p[i],values.p[i+1],values.p[i+2]))
		ns.append(Vector3(values.n[i],values.n[i+1],values.n[i+2]))
		colors.append(Color(values.color[i],values.color[i+1],values.color[i+2]))
	var uv:=PackedVector2Array()
	for i in range(0,values.uv.size(),2): uv.append(Vector2(values.uv[i],values.uv[i+1]))
	var bones:=PackedInt32Array()
	for i in values.j.size():
		var k:=map[int(values.j[i])]
		if k<0 and float(values.w[i])>.000001: return false
		bones.append(maxi(k,0))
	a[Mesh.ARRAY_VERTEX]=pts
	a[Mesh.ARRAY_NORMAL]=ns
	a[Mesh.ARRAY_TEX_UV]=uv
	a[Mesh.ARRAY_COLOR]=colors
	a[Mesh.ARRAY_BONES]=bones
	a[Mesh.ARRAY_WEIGHTS]=PackedFloat32Array(values.w)
	a[Mesh.ARRAY_INDEX]=PackedInt32Array(values.i)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	var i:=mesh.get_surface_count()-1
	mesh.surface_set_name(i,label)
	mesh.surface_set_material(i,material)
	return true
