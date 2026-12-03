extends SceneTree
## Freeze one P01 stance and two C03 poses in their prepared skins, preserving
## the actual exposed hand surfaces, clothing UVs and Mira’s healed pot mark.
const BASE := "res://assets/narrative_props/field/willow_"
const SOURCES := {
	"kael": ["player_kael|res://assets_external/design_pack_v1/humans/P01_Kael.glb", "P01_MotionFittedAssembly"],
	"mira": ["mira|res://assets_external/design_pack_v1/humans/C03_Mira_Fen.glb", "C03_MotionFittedAssembly"],
}
const ACCESSORIES := {
	"kael": ["res://assets/characters/kael_hunter_hair.res", "res://assets_external/characters_prepared/opening/kael_hunter_cuff.res",
		"res://assets/characters/kael_travel_cloak.res","res://assets/characters/kael_travel_pack.res","res://assets/characters/kael_mira_dressing.res"],
	"mira": ["res://assets/characters/mira_stillroom_apron.res","res://assets/characters/mira_work_braid.res","res://assets/characters/mira_pot_mark.res"],
}
var textures := {}
var samples_dir := ""

func _initialize() -> void:
	var file_arg := OS.get_cmdline_user_args()[0]
	samples_dir=file_arg.get_base_dir()
	var poses: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file_arg))
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	for id: String in SOURCES:
		var def: Array = SOURCES[id]
		var scene := load(catalog[def[0]].path) as PackedScene
		var actor := scene.instantiate()
		var body := actor.find_child(def[1],true,false) as MeshInstance3D
		var mesh := ArrayMesh.new()
		mesh.resource_name = "Kael at the graves" if id=="kael" else "Mira brushes his hand"
		mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
		if id=="mira": mesh.add_blend_shape("BrushHisHand")
		var frames: Array = []
		for phase: String in (["still"] if id=="kael" else ["beside","brush"]):
			var matrices: Array[Transform3D] = []
			for joint in body.skin.get_bind_count():
				var key := str(body.skin.get_bind_name(joint))
				var raw: Array = poses[id][phase][key]
				var basis := Basis(Vector3(raw[0],raw[3],raw[6]),Vector3(raw[1],raw[4],raw[7]),Vector3(raw[2],raw[5],raw[8]))
				matrices.append(Transform3D(basis,Vector3(raw[9],raw[10],raw[11])))
			frames.append(matrices)
		for i in body.mesh.get_surface_count():
			_surface(mesh,body.mesh,i,body.get_active_material(i),frames)
		for path: String in ACCESSORIES[id]:
			var part := load(path) as ArrayMesh
			if part == null:
				push_error("Missing fitted source piece "+path)
				actor.free()
				quit(ERR_FILE_NOT_FOUND)
				return
			var first := mesh.get_surface_count()
			for i in part.get_surface_count(): _surface(mesh,part,i,part.surface_get_material(i),frames)
			if path.ends_with("kael_mira_dressing.res"): mesh.set_meta("left_dressing_first",first)
			if path.ends_with("kael_travel_pack.res"): mesh.set_meta("pack_surfaces",Vector2i(first,part.get_surface_count()))
		actor.free()
		for key: String in poses.marks:
			var a: Array = poses.marks[key]
			mesh.set_meta(key,Vector3(a[0],a[1],a[2]))
		mesh.custom_aabb=mesh.get_aabb().grow(.088)
		var file := BASE+id+"_at_the_graves.res"
		var error := ResourceSaver.save(mesh,file,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
		print(file," ",error_string(error)," (",mesh.get_surface_count()," native surfaces, ",FileAccess.get_file_as_bytes(file).size()," bytes)")
		if error!=OK:
			quit(error)
			return
	quit(OK)

func _surface(mesh: ArrayMesh, source: ArrayMesh, index: int, mat: Material, frames: Array) -> void:
	var arrays := source.surface_get_arrays(index)
	var p: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var joints: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var t := PackedFloat32Array()
	if arrays[Mesh.ARRAY_TANGENT] != null: t=arrays[Mesh.ARRAY_TANGENT]
	var stride := int(joints.size()/p.size())
	var base := arrays.duplicate()
	base[Mesh.ARRAY_BONES] = null
	base[Mesh.ARRAY_WEIGHTS] = null
	var targets: Array[Array] = []
	for stage in frames.size():
		var vertices := PackedVector3Array()
		var normals := PackedVector3Array()
		var tangents := PackedFloat32Array()
		var matrices: Array = frames[stage]
		for j in p.size():
			var v := Vector3.ZERO
			var normal := Vector3.ZERO
			var tangent := Vector3.ZERO
			var rest_tangent := Vector3.ZERO
			if not t.is_empty(): rest_tangent=Vector3(t[j*4],t[j*4+1],t[j*4+2])
			var total := 0.
			for k in stride:
				var w := weights[j*stride+k]
				if w<.000001: continue
				var tr: Transform3D = matrices[joints[j*stride+k]]
				v += w*(tr*p[j])
				normal += w*(tr.basis*n[j])
				tangent += w*(tr.basis*rest_tangent)
				total += w
			vertices.append(v/maxf(.000001,total))
			normals.append(normal.normalized())
			if not t.is_empty():
				tangent=tangent.normalized()
				tangents.append_array(PackedFloat32Array([tangent.x,tangent.y,tangent.z,t[j*4+3]]))
		var result: Array
		if stage==0: result=base
		else:
			result.resize(Mesh.ARRAY_MAX)
			targets.append(result)
		result[Mesh.ARRAY_VERTEX]=vertices
		result[Mesh.ARRAY_NORMAL]=normals
		if not t.is_empty(): result[Mesh.ARRAY_TANGENT]=tangents
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,base,targets)
	var slot := mesh.get_surface_count()-1
	mesh.surface_set_name(slot,source.surface_get_name(index))
	mesh.surface_set_material(slot,_material(mat))

func _material(source: Material) -> Material:
	if source is ShaderMaterial: return source.duplicate(true)
	if not source is BaseMaterial3D: return source
	var original := source as BaseMaterial3D
	var result := source.duplicate() as BaseMaterial3D
	if original.resource_name in ["Road pack — waxed canvas","Road pack — oil rubbed hide"]:
		var sample_name := "weave" if original.resource_name.ends_with("waxed canvas") else "hide"
		var cloth := Image.load_from_file(samples_dir.path_join(sample_name+".png"))
		cloth.generate_mipmaps()
		var tex := PortableCompressedTexture2D.new()
		tex.set_keep_compressed_buffer(true)
		tex.create_from_image(cloth,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
		result.albedo_texture=tex
	else:
		result.albedo_texture=_embed(original.albedo_texture,768,false)
	result.normal_texture=_embed(original.normal_texture,384,true)
	if original is ORMMaterial3D:
		result.orm_texture=_embed(original.orm_texture,384,false)
	elif original is StandardMaterial3D:
		result.roughness_texture=_embed(original.roughness_texture,320,false)
		result.metallic_texture=_embed(original.metallic_texture,256,false)
	return result

func _embed(texture: Texture2D,size: int,normal: bool) -> Texture2D:
	if texture==null: return null
	var key := "%d:%d" % [texture.get_instance_id(),size]
	if textures.has(key): return textures[key]
	var img := texture.get_image()
	if img==null or img.is_empty():
		print("Using original source texture: ",texture.resource_path," ",texture.resource_name)
		return texture
	if img.is_compressed(): img.decompress()
	var scale := minf(1.,float(size)/maxi(img.get_width(),img.get_height()))
	img.resize(maxi(1,roundi(img.get_width()*scale)),maxi(1,roundi(img.get_height()*scale)),Image.INTERPOLATE_LANCZOS)
	img.convert(Image.FORMAT_RGBA8 if img.detect_alpha()!=Image.ALPHA_NONE else Image.FORMAT_RGB8)
	img.generate_mipmaps(normal)
	var native := PortableCompressedTexture2D.new()
	native.set_keep_compressed_buffer(true)
	native.create_from_image(img,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY,normal,.91)
	textures[key]=native
	return native
