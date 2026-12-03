extends SceneTree

const PALETTE := {
	"thrown_clay":["#aa7257","slip",.88], "rim":["#b67d62","slip",.69], "inside":["#8e644e","slip",.90],
	"wheel_line":["#9b6d55","slip",.86], "soil":["#584737","stone",.98], "earth_grit":["#776b53","stone",.97],
	"stick":["#9a8061","",.89], "stick_end":["#a99272","",.96], "stalk":["#786749","",.92],
	"leaf_top":["#90794f","",.94], "leaf_reverse":["#ad9770","",.92], "midrib":["#77634b","",.95],
	"hemp":["#a5997b","",.96], "stone":["#a59985","stone",.93]
}
var maps := {}

func _initialize() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	for id: String in ["evins_dead_plant","evins_doorstep"]:
		var mesh := ArrayMesh.new()
		mesh.resource_name = "Evin’s supported dead plant" if id=="evins_dead_plant" else "The worn step by the shrine"
		var parts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://"+id+".json"))
		for label: String in parts:
			var cut: Dictionary = parts[label]
			var arrays: Array = []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX]=_xyz(cut.p)
			arrays[Mesh.ARRAY_NORMAL]=_xyz(cut.n)
			arrays[Mesh.ARRAY_INDEX]=PackedInt32Array(cut.i)
			var uv := PackedVector2Array()
			for j in range(0,cut.uv.size(),2):uv.append(Vector2(cut.uv[j], cut.uv[j+1]))
			arrays[Mesh.ARRAY_TEX_UV]=uv
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var i:=mesh.get_surface_count()-1
			mesh.surface_set_name(i,label)
			mesh.surface_set_material(i,_finish(label))
		if id=="evins_dead_plant":
			mesh.set_meta("tie",Vector3(-.021,.247,-.017))
			mesh.set_meta("rim",Vector3(0,.141,.090))
			mesh.set_meta("foot",Vector3.ZERO)
		else:
			mesh.set_meta("top",Vector3(0,.200,0))
		var error:=ResourceSaver.save(mesh,folder.path_join(id+".res"),ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
		print(id,": ",error_string(error)," ",mesh.get_surface_count()," surfaces")
		if error!=OK:
			quit(error)
			return
	quit()

func _xyz(a: Array) -> PackedVector3Array:
	var out:=PackedVector3Array()
	out.resize(a.size()/3)
	for j in out.size():out[j]=Vector3(a[3*j],a[3*j+1],a[3*j+2])
	return out

func _finish(label: String) -> StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	var row: Array=PALETTE[label]
	m.resource_name=label
	m.albedo_color=Color(row[0])
	m.roughness=row[2]
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	var tex: String=row[1]
	if not tex.is_empty():
		if not maps.has(tex):
			var image:=Image.load_from_file("res://"+tex+".png")
			image.generate_mipmaps()
			var portable:=PortableCompressedTexture2D.new()
			portable.set_keep_compressed_buffer(true)
			portable.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY,false,.89)
			maps[tex]=portable
		m.albedo_texture=maps[tex]
	return m
